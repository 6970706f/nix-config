local nix = require("conf.generated")

hl.window_rule({
    name = "suppress-maximize-events",
    match = {
        class = ".*",
    },
    suppress_event = "maximize",
})

hl.window_rule({
    name = "fix-xwayland-drags",
    match = {
        class = "^$",
        title = "^$",
        xwayland = true,
        float = true,
        fullscreen = false,
        pin = false,
    },
    no_initial_focus = true,
})

hl.window_rule({
    name = "floating-terminal",
    match = {
        class = "^(" .. nix.apps.terminal .. ")$",
    },
    float = true,
    size = { 1000, 700 },
    move = { "(cursor_x-(window_w*0.5))", "(cursor_y-(window_h*0.5))" },
})

hl.window_rule({
    -- case-insensitive: started by D-Bus/systemd, Thunar's class is "Thunar" instead of "thunar"
    name = "floating-file-manager",
    match = {
        class = "^(?i:" .. nix.apps.fileManager .. ")$",
    },
    float = true,
    size = { 1000, 700 },
    move = { "(cursor_x-(window_w*0.5))", "(cursor_y-(window_h*0.5))" },
})

-- commands run from the quickshell launcher (">") open in the middle of the screen; the
-- launcher starts the terminal with this class so the rule doesn't catch other terminals
hl.window_rule({
    name = "launcher-command",
    match = {
        class = "^(quickshell-command)$",
    },
    float = true,
    size = { 1000, 700 },
    center = true,
})

-- the quickshell settings app (modules/settings) floats in the middle, like a dialog
hl.window_rule({
    name = "quickshell-settings",
    match = {
        class = "^(org.quickshell)$",
        title = "^(Shell settings)$",
    },
    float = true,
    size = { 1120, 760 },
    center = true,
    rounding = 26,
})
