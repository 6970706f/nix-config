local vars = require("conf.environment")

hl.bind("SUPER + SUPER_L", hl.dsp.exec_cmd(vars.appLauncherToggle), { release = true })
hl.bind("SUPER + SUPER_R", hl.dsp.exec_cmd(vars.appLauncherToggle), { release = true })

hl.bind(vars.mainMod .. " + Q", hl.dsp.exec_cmd(vars.terminal))
hl.bind(vars.mainMod .. " + E", hl.dsp.exec_cmd(vars.fileManager))
hl.bind(vars.mainMod .. " + C", hl.dsp.exec_cmd(vars.editor))
hl.bind(vars.mainMod .. " + B", hl.dsp.exec_cmd(vars.browser))
hl.bind(vars.mainMod .. " + P", hl.dsp.exec_cmd(vars.allApps))
hl.bind(vars.mainMod .. " + F5", hl.dsp.exec_cmd(vars.autoClick))

hl.bind(vars.mainMod .. " + W", hl.dsp.window.close())
hl.bind(vars.mainMod .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
hl.bind(vars.mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind("ALT + Tab", hl.dsp.window.cycle_next())

hl.bind(vars.mainMod .. " + L", hl.dsp.exec_cmd(vars.lock))
hl.bind("CTRL + SHIFT + Escape", hl.dsp.exec_cmd(vars.btop))
hl.bind(vars.mainMod .. " + SHIFT + S", hl.dsp.exec_cmd(vars.print))
hl.bind(vars.mainMod .. " + SHIFT + D", hl.dsp.exec_cmd(vars.record))

hl.bind(vars.mainMod .. " + Up", hl.dsp.exec_cmd(vars.spotifastVolumeUp))
hl.bind(vars.mainMod .. " + Down", hl.dsp.exec_cmd(vars.spotifastVolumeDown))
hl.bind(vars.mainMod .. " + Left", hl.dsp.exec_cmd(vars.spotifastPrevious))
hl.bind(vars.mainMod .. " + Right", hl.dsp.exec_cmd(vars.spotifastNext))
hl.bind(vars.mainMod .. " + space", hl.dsp.exec_cmd(vars.spotifastPlayPause))

hl.bind(vars.mainMod .. " + Delete", hl.dsp.exec_cmd(vars.muteUnmute))

hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(vars.audioVolumeUp), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(vars.audioVolumeDown), { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd(vars.audioMuteToggle), { locked = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd(vars.muteUnmute), { locked = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd(vars.brightnessUp), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(vars.brightnessDown), { locked = true, repeating = true })

hl.bind("XF86AudioNext", hl.dsp.exec_cmd(vars.mediaNext), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd(vars.mediaPlayPause), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd(vars.mediaPlayPause), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd(vars.mediaPrevious), { locked = true })

-- SUPER + 1..9, 0 -> workspaces 1..10
for workspace = 1, 10 do
    local key = tostring(workspace % 10)
    hl.bind(vars.mainMod .. " + " .. key, hl.dsp.focus({ workspace = workspace }))
    hl.bind(vars.mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = workspace }))
end

hl.bind(vars.mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(vars.mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

