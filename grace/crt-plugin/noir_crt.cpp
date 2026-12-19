#include "src/plugins/PluginAPI.hpp"
#include "src/Compositor.hpp"
#include "src/config/ConfigValue.hpp"
#include "src/desktop/state/FocusState.hpp"
#include "src/event/EventBus.hpp"
#include "src/managers/eventLoop/EventLoopManager.hpp"
#include "src/output/Monitor.hpp"
#include "src/pointer/PointerManager.hpp"
#include "src/render/OpenGL.hpp"
#include "src/render/Renderer.hpp"
#include "src/state/MonitorState.hpp"

#include <dlfcn.h>
#include <wayland-server-core.h>
#include <chrono>

#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <filesystem>
#include <format>
#include <fstream>
#include <stdexcept>
#include <string>
#include <string_view>

namespace {
    inline HANDLE                      PHANDLE = nullptr;

    constexpr double                   KX = 0.025;
    constexpr double                   KY = 0.032;

    using FnOpenGLEndT                 = void (*)(Render::GL::CHyprOpenGLImpl*, Render::CRenderContext&);
    using FnGetCursorPosForMonT        = Vector2D (*)(Pointer::CPointerManager*, PHLMONITOR);

    inline CFunctionHook*              g_endHook            = nullptr;
    inline CFunctionHook*              g_cursorPosHook      = nullptr;
    inline SP<IPC::Socket1::SCommand>  g_ipcCmd             = nullptr;

    inline CHyprSignalListener         g_renderStageListener;
    inline CHyprSignalListener         g_monAddListener;
    inline CHyprSignalListener         g_monRemListener;
    inline CHyprSignalListener         g_cfgReloadListener;

    inline bool                        g_enabled            = false;
    inline bool                        g_cursorCompEnabled  = true;
    inline bool                        g_pendingEndActive   = false;
    inline Monitor::CMonitor*          g_pendingMonitor     = nullptr;
    inline CRegion                     g_pendingOutDamage;
    inline double                      g_lastMarginPx       = 0.0;
    inline uint64_t                    g_expandedFrames     = 0;
    inline std::string                 g_appliedShader;

    std::string homeDir() {
        const char* h = std::getenv("HOME");
        return h ? std::string{h} : std::string{};
    }

    std::string defaultShaderPath() {
        if (const char* env = std::getenv("NOIR_CRT_SHADER"); env && *env)
            return env;
        return homeDir() + "/NOIR/grace/glass.frag";
    }

    std::string stateFilePath() {
        if (const char* env = std::getenv("NOIR_CRT_STATE_FILE"); env && *env)
            return env;
        return homeDir() + "/.local/state/noir/glass";
    }

    std::string themeFilePath() {
        if (const char* env = std::getenv("NOIR_CRT_THEME_FILE"); env && *env)
            return env;
        return homeDir() + "/.local/state/noir/theme";
    }

    std::string readFirstLine(const std::string& path) {
        std::ifstream f(path);
        if (!f.good())
            return {};
        std::string line;
        std::getline(f, line);
        while (!line.empty() && (line.back() == '\r' || line.back() == '\n' || line.back() == ' '))
            line.pop_back();
        return line;
    }

    void writeStateAtomic(const std::string& path, const std::string& val) {
        std::error_code ec;
        std::filesystem::create_directories(std::filesystem::path(path).parent_path(), ec);
        const std::string tmp = path + ".tmp";
        {
            std::ofstream out(tmp, std::ios::trunc);
            if (!out.good())
                return;
            out << val << '\n';
        }
        std::filesystem::rename(tmp, path, ec);
    }

    bool isGraceTheme() {
        if (const char* allow = std::getenv("NOIR_CRT_ALLOW_ANY_THEME"); allow && std::string_view(allow) == "1")
            return true;
        const std::string t = readFirstLine(themeFilePath());
        return t == "grace" || t.starts_with("grace ");
    }

    bool isEffectivelyActive() {
        return g_enabled && isGraceTheme();
    }

    double computeMargin(const Vector2D& size) {
        const double mx = std::ceil(KX * (size.x * 0.5)) + 2.0;
        const double my = std::ceil(KY * (size.y * 0.5)) + 2.0;
        // Include the outer bloom taps and bilinear filter footprint.
        return std::max(mx, my) + 4.0;
    }

    std::string escapeLuaString(const std::string& s) {
        std::string out;
        out.reserve(s.size() + 8);
        for (char c : s) {
            if (c == '\\' || c == '"')
                out.push_back('\\');
            out.push_back(c);
        }
        return out;
    }

    void damageAllMonitors() {
        if (!g_pHyprRenderer || !State::monitorState())
            return;
        for (const auto& m : State::monitorState()->monitors()) {
            if (m && m->m_enabled)
                g_pHyprRenderer->damageMonitor(m);
        }
    }

    void refreshCursorPosition() {
        if (Pointer::mgr())
            Pointer::mgr()->warpTo(Pointer::mgr()->untransformedPosition());
    }

    // Hyprland freezes the standard time uniform with damage tracking.
    // Drive only the previous and current strips. Sleep through the quiet half-cycle.
    using Clock = std::chrono::steady_clock;
    inline wl_event_source* sweepTimer = nullptr;
    inline Clock::time_point sweepStart;
    inline float sweep = 0;
    inline bool scanEnabled = true;

    void damageStrip(float phase) {
        if (!phase || !g_pHyprRenderer || !State::monitorState()) return;
        for (const auto& m : State::monitorState()->monitors()) {
            if (!m || !m->m_enabled) continue;
            const auto pos = m->m_position;
            const auto size = m->m_size;
            const double y = pos.y + (phase - 1.0) * size.y;
            const double pad = std::ceil(size.y * 0.019) + 2;
            const double top = std::max(pos.y, y - pad);
            const double bottom = std::min(pos.y + size.y, y + pad);
            if (top < bottom)
                g_pHyprRenderer->damageBox(CBox{pos.x, top, size.x, bottom - top});
        }
    }

    int tickSweep(void*) {
        damageStrip(sweep);
        sweep = 0;
        if (!scanEnabled || g_appliedShader.empty() || !isEffectivelyActive()) return 0;
        // Anchor to monotonic time so delayed frames never accumulate drift.
        constexpr double period = 5.0, travel = 2.5;
        const double elapsed = std::fmod(std::chrono::duration<double>(Clock::now() - sweepStart).count(), period);
        if (elapsed >= travel) {
            wl_event_source_timer_update(sweepTimer, static_cast<int>(std::ceil((period - elapsed) * 1000)));
        } else {
            sweep = 0.98f + 1.04f * elapsed / travel;
            damageStrip(sweep);
            wl_event_source_timer_update(sweepTimer, 42);
        }
        return 0;
    }

    void resetSweep() {
        if (sweepTimer) {
            wl_event_source_remove(sweepTimer);
            sweepTimer = nullptr;
        }
        damageStrip(sweep);
        sweep = 0;
        if (!scanEnabled || g_appliedShader.empty() || !g_pCompositor) return;
        sweepTimer = wl_event_loop_add_timer(g_pCompositor->m_wlEventLoop, tickSweep, nullptr);
        sweepStart = Clock::now();
        if (sweepTimer) wl_event_source_timer_update(sweepTimer, 1);
    }

    void applyDesiredShaderNow() {
        const bool  active = isEffectivelyActive();
        std::string target;
        if (active) {
            const std::string candidate = defaultShaderPath();
            std::error_code   ec;
            if (std::filesystem::is_regular_file(candidate, ec))
                target = candidate;
        }
        if (target == g_appliedShader)
            return;

        g_appliedShader = target;
        resetSweep();
        HyprlandAPI::invokeHyprctlCommand("eval", std::format("hl.config({{ decoration = {{ screen_shader = \"{}\" }} }})", escapeLuaString(target)));
        damageAllMonitors();
        refreshCursorPosition();
    }

    void refreshShader() {
        applyDesiredShaderNow();
    }

    void scheduleRefresh() {
        if (g_pEventLoopManager)
            g_pEventLoopManager->doLater([] { refreshShader(); });
        else
            refreshShader();
    }

    void hookOpenGLEnd(Render::GL::CHyprOpenGLImpl* thisptr, Render::CRenderContext& ctx) {
        if (g_pendingEndActive && ctx.m_data.pMonitor.get() == g_pendingMonitor) {
            g_pendingEndActive = false;
            if (ctx.m_mode == Render::RENDER_MODE_NORMAL && ctx.m_gl.offloadedFramebuffer)
                ctx.m_data.finalDamage = g_pendingOutDamage;
            // The screen shader is private in 0.57.2. Restore the GL binding
            // before returning to the compositor's cached program state.
            if (thisptr->m_finalScreenShader) {
                const GLuint program = thisptr->m_finalScreenShader->program();
                if (program) {
                    const GLint loc = glGetUniformLocation(program, "noirSweep");
                    if (loc >= 0) {
                        GLint prior = 0;
                        glGetIntegerv(GL_CURRENT_PROGRAM, &prior);
                        glUseProgram(program);
                        glUniform1f(loc, sweep);
                        glUseProgram(prior);
                    }
                }
            }
        }
        reinterpret_cast<FnOpenGLEndT>(g_endHook->m_original)(thisptr, ctx);
    }

    Vector2D hookGetCursorPosForMonitor(Pointer::CPointerManager* thisptr, PHLMONITOR pMonitor) {
        Vector2D pos = reinterpret_cast<FnGetCursorPosForMonT>(g_cursorPosHook->m_original)(thisptr, pMonitor);
        if (!g_cursorCompEnabled || !isEffectivelyActive() || !pMonitor || !pMonitor->m_enabled)
            return pos;
        if (pMonitor->m_transform != WL_OUTPUT_TRANSFORM_NORMAL)
            return pos;
        const double W = pMonitor->m_pixelSize.x;
        const double H = pMonitor->m_pixelSize.y;
        if (W <= 1.0 || H <= 1.0)
            return pos;

        const double qx = (pos.x / W) * 2.0 - 1.0;
        const double qy = (pos.y / H) * 2.0 - 1.0;
        double       px = qx;
        double       py = qy;
        for (int i = 0; i < 6; ++i) {
            const double nx = qx / (1.0 + KX * py * py);
            const double ny = qy / (1.0 + KY * px * px);
            px              = nx;
            py              = ny;
        }
        return {
            std::clamp((px * 0.5 + 0.5) * W, 0.0, W - 1.0),
            std::clamp((py * 0.5 + 0.5) * H, 0.0, H - 1.0),
        };
    }

    // For a full-width strip, source y relative to the centre is
    // output y times [1, 1 + KY]. Include the 3.5 px halo and filtering.
    // Keep the output strip itself for the moving uniform, even when no
    // source pixels changed. Use the original margins for other rectangles.
    CRegion stripDamage(const CRegion& dirty, const Vector2D& size, double margin, bool source) {
        CRegion result;
        const double mid = size.y * 0.5;
        for (const auto& r : dirty.getRects()) {
            if (r.x1 > 0 || r.x2 < size.x) {
                result.add(r.x1 - margin, r.y1 - margin, r.x2 - r.x1 + 2 * margin, r.y2 - r.y1 + 2 * margin);
                continue;
            }
            const double factor = source ? 1 + KY : 1 / (1 + KY);
            auto map = [&](double y) { return mid + (y - mid) * factor; };
            const int top = std::floor(std::min<double>(r.y1, map(r.y1)) - 5);
            const int bottom = std::ceil(std::max<double>(r.y2, map(r.y2)) + 5);
            result.add(0, top, size.x, bottom - top);
        }
        result.intersect(CBox{{}, size});
        return result;
    }

    uint64_t scenePixels = 0, outputPixels = 0, totalPixels = 0, fullFrames = 0;
    uint64_t pixels(const CRegion& region) {
        uint64_t count = 0;
        for (const auto& r : region.getRects())
            count += uint64_t(r.x2 - r.x1) * (r.y2 - r.y1);
        return count;
    }

    std::string buildStatus(IPC::Socket1::eOutputFormat fmt) {
        static auto PSHADER = CConfigValue<std::string>("decoration:screen_shader");
        static auto PDT     = CConfigValue<Config::INTEGER>("debug:damage_tracking");
        if (fmt == IPC::Socket1::FORMAT_JSON) {
            return std::format(
                "{{\"enabled\":{},\"active\":{},\"grace\":{},\"fullscreenBypass\":{},\"cursorComp\":{},\"damageTracking\":{},\"marginPx\":{},\"expandedFrames\":{},\"screenShader\":\"{}\"}}",
                g_enabled, isEffectivelyActive(), isGraceTheme(), false, g_cursorCompEnabled, *PDT, g_lastMarginPx, g_expandedFrames, escapeLuaString(*PSHADER));
        }
        return std::format("enabled={} active={} grace={} fullscreenBypass={} cursorComp={} damageTracking={} marginPx={} expandedFrames={} screenShader={}", g_enabled,
                           isEffectivelyActive(), isGraceTheme(), false, g_cursorCompEnabled, *PDT, g_lastMarginPx, g_expandedFrames, *PSHADER);
    }

    IPC::Socket1::SResponse handleIpc(const IPC::Socket1::SRequest& req) {
        std::string_view cmd = req.command;
        if (cmd.starts_with("noir-crt"))
            cmd.remove_prefix(8);
        while (!cmd.empty() && cmd.front() == ' ')
            cmd.remove_prefix(1);
        while (!cmd.empty() && cmd.back() == ' ')
            cmd.remove_suffix(1);

        if (cmd.empty() || cmd == "status")
            return buildStatus(req.format);

        if (cmd == "stats")
            return std::format("frames={} scene={} output={} total={} full={} sweep={} phase={}", g_expandedFrames,
                               scenePixels, outputPixels, totalPixels, fullFrames, scanEnabled, sweep);
        if (cmd == "refresh") {
            refreshShader();
            return "ok";
        }
        if (cmd == "scan on" || cmd == "scan off") {
            scanEnabled = cmd == "scan on";
            writeStateAtomic(stateFilePath() + ".scan", scanEnabled ? "on" : "off");
            resetSweep();
            return "ok";
        }
        if (cmd == "on") {
            if (!isGraceTheme())
                return "ignored: non-grace theme";
            g_enabled = true;
            writeStateAtomic(stateFilePath(), "on");
            refreshShader();
            return "ok";
        }
        if (cmd == "off") {
            g_enabled = false;
            writeStateAtomic(stateFilePath(), "off");
            refreshShader();
            return "ok";
        }
        if (cmd == "toggle") {
            if (!isGraceTheme())
                return "ignored: non-grace theme";
            g_enabled = !g_enabled;
            writeStateAtomic(stateFilePath(), g_enabled ? "on" : "off");
            refreshShader();
            return "ok";
        }
        if (cmd == "cursor on") {
            g_cursorCompEnabled = true;
            refreshCursorPosition();
            return "ok";
        }
        if (cmd == "cursor off") {
            g_cursorCompEnabled = false;
            refreshCursorPosition();
            return "ok";
        }
        return "unknown subcommand (expected: refresh|stats|scan on|scan off|status|on|off|toggle|cursor on|cursor off)";
    }
}

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    PHANDLE = handle;

    const std::string_view serverHash = __hyprland_api_get_hash();
    const std::string_view clientHash = __hyprland_api_get_client_hash();
    if (serverHash != clientHash)
        throw std::runtime_error(std::format("noir-crt ABI hash mismatch: server={} client={}", serverHash, clientHash));

    void* endAddr = dlsym(RTLD_DEFAULT, "_ZN6Render2GL15CHyprOpenGLImpl3endERNS_14CRenderContextE");
    if (!endAddr)
        throw std::runtime_error("noir-crt: failed to resolve CHyprOpenGLImpl::end");

    void* curAddr = dlsym(RTLD_DEFAULT, "_ZN7Pointer15CPointerManager22getCursorPosForMonitorEN9Hyprutils6Memory14CSharedPointerIN7Monitor8CMonitorEEE");
    if (!curAddr)
        throw std::runtime_error("noir-crt: failed to resolve CPointerManager::getCursorPosForMonitor");

    g_endHook = HyprlandAPI::createFunctionHook(PHANDLE, endAddr, reinterpret_cast<void*>(&hookOpenGLEnd));
    if (!g_endHook || !g_endHook->hook())
        throw std::runtime_error("noir-crt: failed to hook CHyprOpenGLImpl::end");

    g_cursorPosHook = HyprlandAPI::createFunctionHook(PHANDLE, curAddr, reinterpret_cast<void*>(&hookGetCursorPosForMonitor));
    if (!g_cursorPosHook || !g_cursorPosHook->hook()) {
        HyprlandAPI::removeFunctionHook(PHANDLE, g_endHook);
        g_endHook = nullptr;
        throw std::runtime_error("noir-crt: failed to hook CPointerManager::getCursorPosForMonitor");
    }

    g_renderStageListener = Event::bus()->m_events.render.stage.listen([](const Event::SRenderStageEvent& ev) {
        if (ev.stage != RENDER_BEGIN || !ev.context || !ev.monitor)
            return;
        g_pendingEndActive = false;

        auto& ctx = ev.context->get();
        if (ctx.m_mode != Render::RENDER_MODE_NORMAL || ctx.m_data.blockScreenShader)
            return;
        if (!isEffectivelyActive())
            return;
        static auto PSHADER = CConfigValue<std::string>("decoration:screen_shader");
        if (g_appliedShader.empty() || (*PSHADER).empty() || *PSHADER == STRVAL_EMPTY)
            return;
        if (ctx.m_data.damage.empty())
            return;

        const double margin  = computeMargin(ev.monitor->m_transformedSize);
        g_lastMarginPx       = margin;
        const CBox   bounds  = {{}, ev.monitor->m_transformedSize};
        const auto& size = ev.monitor->m_transformedSize;
        const bool strips = scanEnabled && ev.monitor->m_transform == WL_OUTPUT_TRANSFORM_NORMAL;
        CRegion outDmg = strips ? stripDamage(ctx.m_data.damage, size, margin, false)
                                : ctx.m_data.damage.copy().expand(margin).intersect(bounds);
        CRegion scnDmg = strips ? stripDamage(outDmg, size, margin, true)
                                : outDmg.copy().expand(margin).intersect(bounds);
        const uint64_t area = size.x * size.y;
        const auto scene = pixels(scnDmg);
        scenePixels += scene;
        outputPixels += pixels(outDmg);
        totalPixels += area;
        fullFrames += scene == area;

        ctx.m_data.damage    = scnDmg;
        g_pendingOutDamage   = outDmg;
        g_pendingMonitor     = ev.monitor.get();
        g_pendingEndActive   = true;
        ++g_expandedFrames;
    });

    g_monAddListener    = Event::bus()->m_events.monitor.added.listen([](PHLMONITOR) { scheduleRefresh(); });
    g_monRemListener    = Event::bus()->m_events.monitor.removed.listen([](PHLMONITOR) { scheduleRefresh(); });
    g_cfgReloadListener = Event::bus()->m_events.config.reloaded.listen([] {
        g_enabled = (readFirstLine(stateFilePath()) == "on");
        g_appliedShader.clear();
        resetSweep();
        scheduleRefresh();
    });

    scanEnabled = readFirstLine(stateFilePath() + ".scan") != "off";
    g_ipcCmd = HyprlandAPI::registerHyprCtlCommand(PHANDLE, {.name = "noir-crt", .match = IPC::Socket1::COMMAND_MATCH_PREFIX, .handler = handleIpc});

    g_enabled = (readFirstLine(stateFilePath()) == "on");
    if (g_enabled)
        scheduleRefresh();

    return {"noir-crt", "Dual-damage CRT curvature + KMS cursor compensation for GRACE", "NOIR", "1.3.0"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    g_pendingEndActive = false;
    const bool hadShader = !g_appliedShader.empty();
    g_enabled = false;
    g_appliedShader.clear();
    resetSweep();

    if (hadShader)
        HyprlandAPI::invokeHyprctlCommand("eval", "hl.config({ decoration = { screen_shader = \"\" } })");

    g_renderStageListener.reset();
    g_monAddListener.reset();
    g_monRemListener.reset();
    g_cfgReloadListener.reset();

    if (g_ipcCmd) {
        HyprlandAPI::unregisterHyprCtlCommand(PHANDLE, g_ipcCmd);
        g_ipcCmd.reset();
    }

    if (g_cursorPosHook) {
        HyprlandAPI::removeFunctionHook(PHANDLE, g_cursorPosHook);
        g_cursorPosHook = nullptr;
    }
    if (g_endHook) {
        HyprlandAPI::removeFunctionHook(PHANDLE, g_endHook);
        g_endHook = nullptr;
    }

    damageAllMonitors();
    refreshCursorPosition();
}
