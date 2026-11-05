local vars = require("conf.environment")

hl.bind("SUPER + SUPER_L", hl.dsp.exec_cmd(vars.appLauncherToggle), { release = true })
hl.bind("SUPER + SUPER_R", hl.dsp.exec_cmd(vars.appLauncherToggle), { release = true })

hl.bind(vars.mainMod .. " + Q", hl.dsp.exec_cmd(vars.terminal))
hl.bind(vars.mainMod .. " + E", hl.dsp.exec_cmd(vars.fileManager))
hl.bind(vars.mainMod .. " + C", hl.dsp.exec_cmd(vars.code))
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

-- Os atalhos SUPER + setas foram reservados para a navegação da tela infinita.
-- Os controles de mídia continuam disponíveis pelas teclas XF86Audio* abaixo.
-- hl.bind(vars.mainMod .. " + Up", hl.dsp.exec_cmd(vars.spotifastVolumeUp))
-- hl.bind(vars.mainMod .. " + Down", hl.dsp.exec_cmd(vars.spotifastVolumeDown))
-- hl.bind(vars.mainMod .. " + Left", hl.dsp.exec_cmd(vars.spotifastPrevious))
-- hl.bind(vars.mainMod .. " + Right", hl.dsp.exec_cmd(vars.spotifastNext))
-- hl.bind(vars.mainMod .. " + space", hl.dsp.exec_cmd(vars.spotifastPlayPause))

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

-- Workspaces numerados
hl.bind(vars.mainMod .. " + 1", hl.dsp.focus({ workspace = 1 }))
hl.bind(vars.mainMod .. " + 2", hl.dsp.focus({ workspace = 2 }))
hl.bind(vars.mainMod .. " + 3", hl.dsp.focus({ workspace = 3 }))
hl.bind(vars.mainMod .. " + 4", hl.dsp.focus({ workspace = 4 }))
hl.bind(vars.mainMod .. " + 5", hl.dsp.focus({ workspace = 5 }))
hl.bind(vars.mainMod .. " + 6", hl.dsp.focus({ workspace = 6 }))
hl.bind(vars.mainMod .. " + 7", hl.dsp.focus({ workspace = 7 }))
hl.bind(vars.mainMod .. " + 8", hl.dsp.focus({ workspace = 8 }))
hl.bind(vars.mainMod .. " + 9", hl.dsp.focus({ workspace = 9 }))
hl.bind(vars.mainMod .. " + 0", hl.dsp.focus({ workspace = 10 }))

hl.bind(vars.mainMod .. " + SHIFT + 1", hl.dsp.window.move({ workspace = 1 }))
hl.bind(vars.mainMod .. " + SHIFT + 2", hl.dsp.window.move({ workspace = 2 }))
hl.bind(vars.mainMod .. " + SHIFT + 3", hl.dsp.window.move({ workspace = 3 }))
hl.bind(vars.mainMod .. " + SHIFT + 4", hl.dsp.window.move({ workspace = 4 }))
hl.bind(vars.mainMod .. " + SHIFT + 5", hl.dsp.window.move({ workspace = 5 }))
hl.bind(vars.mainMod .. " + SHIFT + 6", hl.dsp.window.move({ workspace = 6 }))
hl.bind(vars.mainMod .. " + SHIFT + 7", hl.dsp.window.move({ workspace = 7 }))
hl.bind(vars.mainMod .. " + SHIFT + 8", hl.dsp.window.move({ workspace = 8 }))
hl.bind(vars.mainMod .. " + SHIFT + 9", hl.dsp.window.move({ workspace = 9 }))
hl.bind(vars.mainMod .. " + SHIFT + 0", hl.dsp.window.move({ workspace = 10 }))

hl.bind(vars.mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(vars.mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Tela infinita: navegação, movimentação e redimensionamento.
local mainMod = vars.mainMod

hl.bind(mainMod .. " + Z", hl.dsp.focus({ workspace = "-1" }))
hl.bind(mainMod .. " + X", hl.dsp.focus({ workspace = "+1" }))
hl.bind(mainMod .. " + SHIFT + Z", hl.dsp.window.move({ workspace = "-1" }))
hl.bind(mainMod .. " + SHIFT + X", hl.dsp.window.move({ workspace = "+1" }))

hl.bind(mainMod .. " + D", hl.dsp.exec_cmd("python3 ~/scripts/floating_tile_toggle.py"))

hl.bind(mainMod .. " + left", hl.dsp.exec_cmd("python3 ~/scripts/navigate_windows.py left"))
hl.bind(mainMod .. " + right", hl.dsp.exec_cmd("python3 ~/scripts/navigate_windows.py right"))
hl.bind(mainMod .. " + up", hl.dsp.exec_cmd("python3 ~/scripts/navigate_windows.py up"))
hl.bind(mainMod .. " + down", hl.dsp.exec_cmd("python3 ~/scripts/navigate_windows.py down"))

hl.bind(mainMod .. " + ALT + left", hl.dsp.exec_cmd("python3 ~/scripts/move_window_tiled.py left"))
hl.bind(mainMod .. " + ALT + right", hl.dsp.exec_cmd("python3 ~/scripts/move_window_tiled.py right"))
hl.bind(mainMod .. " + ALT + up", hl.dsp.exec_cmd("python3 ~/scripts/move_window_tiled.py up"))
hl.bind(mainMod .. " + ALT + down", hl.dsp.exec_cmd("python3 ~/scripts/move_window_tiled.py down"))

hl.bind(mainMod .. " + SHIFT + left", hl.dsp.exec_cmd("python3 ~/scripts/move_window.py left"), { repeating = true })
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.exec_cmd("python3 ~/scripts/move_window.py right"), { repeating = true })
hl.bind(mainMod .. " + SHIFT + up", hl.dsp.exec_cmd("python3 ~/scripts/move_window.py up"), { repeating = true })
hl.bind(mainMod .. " + SHIFT + down", hl.dsp.exec_cmd("python3 ~/scripts/move_window.py down"), { repeating = true })

hl.bind(mainMod .. " + CTRL + left", hl.dsp.exec_cmd("python3 ~/scripts/resize_window.py left"), { repeating = true })
hl.bind(mainMod .. " + CTRL + right", hl.dsp.exec_cmd("python3 ~/scripts/resize_window.py right"), { repeating = true })
hl.bind(mainMod .. " + CTRL + up", hl.dsp.exec_cmd("python3 ~/scripts/resize_window.py up"), { repeating = true })
hl.bind(mainMod .. " + CTRL + down", hl.dsp.exec_cmd("python3 ~/scripts/resize_window.py down"), { repeating = true })
