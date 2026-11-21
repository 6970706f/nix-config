import Quickshell
import qs.core
import qs.modules.bar
import qs.modules.lock
import qs.modules.notifications

// The root: the IPC surface, the session lock, notification popups and one bar per screen
// (each with its launcher, control center and calendar). Shared state lives in the singletons
// under core/ and services/.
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
}
