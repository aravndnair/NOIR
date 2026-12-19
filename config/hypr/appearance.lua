-- NOIR — Monochrome sharp-geometry appearance with restrained smoked glass
hl.config({
    general = {
        gaps_in     = 4,
        gaps_out    = 8,
        border_size = 1,

        col = {
            active_border   = "rgba(e8e8e5ff)", -- Ivory (#E8E8E5)
            inactive_border = "rgba(343434ee)", -- Charcoal (#343434)
        },

        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding         = 0,
        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        shadow = {
            enabled = false,
        },

        blur = {
            enabled  = true,
            size     = 5,
            passes   = 2,
            vibrancy = 0.0,
        },
    },

    dwindle = {
        preserve_split = true,
    },

    misc = {
        force_default_wallpaper         = 0,
        disable_hyprland_logo           = true,
        disable_splash_rendering        = true,
        disable_hyprland_guiutils_check = true,
    },

    layers = {
        allow_new_top_layers_over_existing_fullscreen = true,
    },

    render = {
        direct_scanout = 0,
    },
})

local home = os.getenv("HOME")
local theme = io.open(home .. "/.local/state/noir/theme", "r")
if theme then
    local grace = theme:read("*l") or ""
    theme:close()
    if grace == "grace" or grace:match("^grace ") then
        hl.config({
            general = { col = { active_border = "rgba(ff9d32ff)", inactive_border = "rgba(653712ee)" } }
        })
    end
end

local function isNvidiaPrimarySession()
    local drm = os.getenv("AQ_DRM_DEVICES") or ""
    local first = drm:match("^([^:]+)")
    if not first then return false end
    local card = first:match("/(card%d+)$")
    if not card then return false end
    local vf = io.open("/sys/class/drm/" .. card .. "/device/vendor", "r")
    if not vf then return false end
    local vendor = (vf:read("*l") or ""):gsub("%s+", "")
    vf:close()
    return vendor == "0x10de"
end

if isNvidiaPrimarySession() then
    hl.config({
        cursor = {
            no_hardware_cursors = 0,
        },
    })
end
