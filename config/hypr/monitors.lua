-- NOIR — Monitor configuration
-- Internal laptop panel (HP Victus 15 eDP-1 @ 144 Hz)
hl.monitor({
    output   = "eDP-1",
    mode     = "1920x1080@144",
    position = "0x0",
    scale    = 1,
})

-- AOC Q27G4 external display (2560x1440 @ 144 Hz, extended right of eDP-1)
hl.monitor({
    output   = "desc:AOC Q27G4 1O0R8HA004290",
    mode     = "2560x1440@144",
    position = "1920x0",
    scale    = 1,
})

-- Fallback rule for any other display
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})
