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
})

local home = os.getenv("HOME")
local theme = io.open(home .. "/.local/state/noir/theme", "r")
if theme then
    local grace = theme:read("*l") or ""
    theme:close()
    if grace:match("^grace ") then
        hl.config({
            decoration = { screen_shader = home .. "/NOIR/grace/crt.frag" },
            general = { col = { active_border = "rgba(ffb938ff)", inactive_border = "rgba(653712ee)" } }
        })
    end
end
