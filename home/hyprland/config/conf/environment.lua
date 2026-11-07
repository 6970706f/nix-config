local nix = require("conf.generated")

hl.env("HYPRCURSOR_SIZE", tostring(nix.cursorSize))

local apps = nix.apps

local variables = {
    terminal = apps.terminal,
    fileManager = apps.fileManager,
    mainMod = "SUPER",
    editor = apps.editor,
    browser = apps.browser,
    allApps = "vesktop & " .. apps.browser .. " & spotifast",
    autoClick = nix.scripts.autoClick,

    lock = "loginctl lock-session",
    btop = apps.terminal .. " -e btop",
    print = nix.scripts.print,
    record = nix.scripts.record,
    muteUnmute = nix.scripts.mute,

    appLauncherToggle = "qs ipc call appLauncher toggle",

    spotifastVolumeUp = "playerctl --player=spotifast volume 0.05+",
    spotifastVolumeDown = "playerctl --player=spotifast volume 0.05-",
    spotifastPrevious = "spotifast previous",
    spotifastNext = "spotifast next",
    spotifastPlayPause = "spotifast play-pause",

    audioVolumeUp = "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+",
    audioVolumeDown = "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-",
    audioMuteToggle = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle",
    brightnessUp = "brightnessctl -e4 -n2 set 5%+",
    brightnessDown = "brightnessctl -e4 -n2 set 5%-",
    mediaNext = "playerctl next",
    mediaPlayPause = "playerctl play-pause",
    mediaPrevious = "playerctl previous",
}

return variables
