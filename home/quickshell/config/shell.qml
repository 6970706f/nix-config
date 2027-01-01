import Quickshell
import qs.core
import qs.modules.bar
import qs.modules.clipboard
import qs.modules.dialogs
import qs.modules.lock
import qs.modules.notch
import qs.modules.notifications
import qs.modules.settings
import qs.modules.wallpaper
import qs.services

// The root: the IPC surface, the session lock, notification popups, one bar per screen
// (each with its launcher, control center and calendar) and the standalone windows, which
// only exist while open. Shared state lives in the singletons under core/ and services/.
Scope {
    Ipc {
        lockScreen: lockScreen
    }

    LockScreen {
        id: lockScreen
    }

    NotificationPopups {}

    Variants {
        model: Quickshell.screens

        Bar {}
    }

    Variants {
        model: Quickshell.screens

        NotchWindow {
            locked: lockScreen.secure
        }
    }

    LazyLoader {
        active: Windows.settingsOpen

        SettingsWindow {}
    }

    LazyLoader {
        active: Windows.wallpaperOpen

        WallpaperCarousel {}
    }

    LazyLoader {
        active: Windows.clipboardOpen

        ClipboardWindow {}
    }

    LazyLoader {
        active: Windows.powerOpen

        PowerDialog {}
    }

    LazyLoader {
        active: Displays.pending !== null

        DisplayDialog {}
    }
}
