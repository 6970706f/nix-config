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
    name = "floating-file-manager",
    match = {
        class = "^(" .. nix.apps.fileManager .. ")$",
    },
    float = true,
    size = { 1000, 700 },
    move = { "(cursor_x-(window_w*0.5))", "(cursor_y-(window_h*0.5))" },
})
