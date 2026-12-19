-- NOIR — Engineered spring & restrained bezier motion
hl.config({
    animations = {
        enabled = true,
    },
})

-- Critically-to-lightly damped spring (fast response, controlled settle)
hl.curve("noirSpring", { type = "spring", mass = 1, stiffness = 360, damping = 32 })
hl.curve("noirEase",   { type = "bezier", points = { {0.22, 1}, {0.36, 1} } })
hl.curve("noirSmooth", { type = "bezier", points = { {0.4, 0},  {0.2, 1}  } })

hl.animation({ leaf = "global",        enabled = true, speed = 8,   bezier = "noirEase" })
hl.animation({ leaf = "border",        enabled = false, speed = 4,   bezier = "noirSmooth" })
hl.animation({ leaf = "windows",       enabled = true, speed = 5,   spring = "noirSpring" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 5,   spring = "noirSpring", style = "popin 88%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 3.5, bezier = "noirSmooth", style = "popin 88%" })
hl.animation({ leaf = "fade",          enabled = true, speed = 3.5, bezier = "noirSmooth" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 3,   bezier = "noirSmooth" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 2.5, bezier = "noirSmooth" })
hl.animation({ leaf = "layers",        enabled = true, speed = 4,   bezier = "noirEase" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 4,   bezier = "noirEase",   style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 2.5, bezier = "noirSmooth", style = "fade" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 2.25, bezier = "noirEase",   style = "slide" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 2.25, bezier = "noirEase",   style = "slide" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 2.25, bezier = "noirEase",   style = "slide" })
