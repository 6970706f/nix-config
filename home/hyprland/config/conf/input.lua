local nix = require("conf.generated")

hl.config({
    input = {
        kb_layout  = nix.kbLayout,
        kb_variant = nix.kbVariant,
        kb_options = nix.kbOptions,

        follow_mouse = 1,
        sensitivity  = 0,
        accel_profile = "flat",

        touchpad = {
            natural_scroll = true,
        },
    },
})

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace",
})
