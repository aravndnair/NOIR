#include "src/plugins/PluginAPI.hpp"
#include "src/Compositor.hpp"
#include "src/config/ConfigValue.hpp"
#include "src/desktop/state/FocusState.hpp"
#include "src/event/EventBus.hpp"
#include "src/managers/eventLoop/EventLoopManager.hpp"
#include "src/managers/fullscreen/FullscreenController.hpp"
#include "src/output/Monitor.hpp"
#include "src/pointer/PointerManager.hpp"
#include "src/render/OpenGL.hpp"
#include "src/render/Renderer.hpp"
#include "src/state/MonitorState.hpp"

#include <dlfcn.h>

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
    inline CHyprSignalListener         g_fsListener;
    inline CHyprSignalListener         g_winCloseListener;
    inline CHyprSignalListener         g_wsActiveListener;
    inline CHyprSignalListener         g_wsSpecialListener;
    inline CHyprSignalListener         g_monAddListener;
    inline CHyprSignalListener         g_monRemListener;
    inline CHyprSignalListener         g_cfgReloadListener;

    inline bool                        g_enabled            = false;
    inline bool                        g_cursorCompEnabled  = true;
    inline bool                        g_bypassedFullscreen = false;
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

    bool anyMonitorFullscreen() {
        if (!State::monitorState() || !Fullscreen::controller())
            return false;
        for (const auto& m : State::monitorState()->monitors()) {
            if (!m || !m->m_enabled)
                continue;
            if (Fullscreen::controller()->hasFullscreen(m, true))
                return true;
            if (m->m_activeSpecialWorkspace && Fullscreen::controller()->hasFullscreen(m->m_activeSpecialWorkspace, true))
                return true;
        }
        return false;
    }

    bool isEffectivelyActive() {
        return g_enabled && !g_bypassedFullscreen && isGraceTheme();
    }

    double computeMargin(const Vector2D& size) {
        const double mx = std::ceil(KX * (size.x * 0.5)) + 2.0;
        const double my = std::ceil(KY * (size.y * 0.5)) + 2.0;
        return std::max(mx, my);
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
        HyprlandAPI::invokeHyprctlCommand("eval", std::format("hl.config({{ decoration = {{ screen_shader = \"{}\" }} }})", escapeLuaString(target)));
        damageAllMonitors();
        refreshCursorPosition();
    }

    void refreshBypassAndApply() {
        g_bypassedFullscreen = anyMonitorFullscreen();
        applyDesiredShaderNow();
    }

    void scheduleRefresh() {
        if (g_pEventLoopManager)
            g_pEventLoopManager->doLater([] { refreshBypassAndApply(); });
        else
            refreshBypassAndApply();
    }

    void hookOpenGLEnd(Render::GL::CHyprOpenGLImpl* thisptr, Render::CRenderContext& ctx) {
        if (g_pendingEndActive && ctx.m_data.pMonitor.get() == g_pendingMonitor) {
            g_pendingEndActive = false;
            if (ctx.m_mode == Render::RENDER_MODE_NORMAL && ctx.m_gl.offloadedFramebuffer)
                ctx.m_data.finalDamage = g_pendingOutDamage;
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

    std::string buildStatus(IPC::Socket1::eOutputFormat fmt) {
        static auto PSHADER = CConfigValue<std::string>("decoration:screen_shader");
        static auto PDT     = CConfigValue<Config::INTEGER>("debug:damage_tracking");
        if (fmt == IPC::Socket1::FORMAT_JSON) {
            return std::format(
                "{{\"enabled\":{},\"active\":{},\"grace\":{},\"fullscreenBypass\":{},\"cursorComp\":{},\"damageTracking\":{},\"marginPx\":{},\"expandedFrames\":{},\"screenShader\":\"{}\"}}",
                g_enabled, isEffectivelyActive(), isGraceTheme(), g_bypassedFullscreen, g_cursorCompEnabled, *PDT, g_lastMarginPx, g_expandedFrames, escapeLuaString(*PSHADER));
        }
        return std::format("enabled={} active={} grace={} fullscreenBypass={} cursorComp={} damageTracking={} marginPx={} expandedFrames={} screenShader={}", g_enabled,
                           isEffectivelyActive(), isGraceTheme(), g_bypassedFullscreen, g_cursorCompEnabled, *PDT, g_lastMarginPx, g_expandedFrames, *PSHADER);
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

        if (cmd == "on") {
            if (!isGraceTheme())
                return "ignored: non-grace theme";
            g_enabled = true;
            writeStateAtomic(stateFilePath(), "on");
            refreshBypassAndApply();
            return "ok";
        }
        if (cmd == "off") {
            g_enabled = false;
            writeStateAtomic(stateFilePath(), "off");
            refreshBypassAndApply();
            return "ok";
        }
        if (cmd == "toggle") {
            if (!isGraceTheme())
                return "ignored: non-grace theme";
            g_enabled = !g_enabled;
            writeStateAtomic(stateFilePath(), g_enabled ? "on" : "off");
            refreshBypassAndApply();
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
        return "unknown subcommand (expected: status|on|off|toggle|cursor on|cursor off)";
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
        CRegion      outDmg  = ctx.m_data.damage.copy().expand(margin).intersect(bounds);
        CRegion      scnDmg  = outDmg.copy().expand(margin).intersect(bounds);

        ctx.m_data.damage    = scnDmg;
        g_pendingOutDamage   = outDmg;
        g_pendingMonitor     = ev.monitor.get();
        g_pendingEndActive   = true;
        ++g_expandedFrames;
    });

    g_fsListener        = Event::bus()->m_events.window.fullscreen.listen([](PHLWINDOW) { scheduleRefresh(); });
    g_winCloseListener  = Event::bus()->m_events.window.close.listen([](PHLWINDOW) { scheduleRefresh(); });
    g_wsActiveListener  = Event::bus()->m_events.workspace.active.listen([](PHLWORKSPACE) { scheduleRefresh(); });
    g_wsSpecialListener = Event::bus()->m_events.workspace.specialActive.listen([](PHLWORKSPACE, PHLMONITOR) { scheduleRefresh(); });
    g_monAddListener    = Event::bus()->m_events.monitor.added.listen([](PHLMONITOR) { scheduleRefresh(); });
    g_monRemListener    = Event::bus()->m_events.monitor.removed.listen([](PHLMONITOR) { scheduleRefresh(); });
    g_cfgReloadListener = Event::bus()->m_events.config.reloaded.listen([] {
        g_enabled = (readFirstLine(stateFilePath()) == "on");
        g_appliedShader.clear();
        scheduleRefresh();
    });

    g_ipcCmd = HyprlandAPI::registerHyprCtlCommand(PHANDLE, {.name = "noir-crt", .match = IPC::Socket1::COMMAND_MATCH_PREFIX, .handler = handleIpc});

    g_enabled = (readFirstLine(stateFilePath()) == "on");
    if (g_enabled)
        scheduleRefresh();

    return {"noir-crt", "Dual-damage CRT curvature + KMS cursor compensation for GRACE", "NOIR", "1.0.0"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    g_pendingEndActive = false;
    const bool hadShader = !g_appliedShader.empty();
    g_enabled = false;
    g_appliedShader.clear();

    if (hadShader)
        HyprlandAPI::invokeHyprctlCommand("eval", "hl.config({ decoration = { screen_shader = \"\" } })");

    g_renderStageListener.reset();
    g_fsListener.reset();
    g_winCloseListener.reset();
    g_wsActiveListener.reset();
    g_wsSpecialListener.reset();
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
