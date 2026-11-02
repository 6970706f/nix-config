--####################
--### GERAL
--####################

hl.config({
    general = {
        gaps_in  = 2,
        gaps_out = 4,

        border_size = 0,

        resize_on_border = false,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    --####################
    --### DECORAÇÃO
    --####################

    decoration = {
        rounding       = 0,

        active_opacity   = 1,
        inactive_opacity = 1,

        shadow = {
            enabled      = true,
            range        = 4,
            render_power = 3,
            color        = 0xee1a1a1a,
        },

        blur = {
            enabled = false,
        },
    },

    --####################
    --### ANIMAÇÕES
    --####################

    animations = {
        enabled = false,
    },

    --####################
    --### LAYOUTS
    --####################

    dwindle = {
        preserve_split = true,
    },

    --####################
    --### MISC
    --####################

    misc = {
        force_default_wallpaper = -1,
        disable_hyprland_logo   = true,
    },
})
