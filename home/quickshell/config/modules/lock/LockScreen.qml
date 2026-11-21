import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland
import QtQuick
import qs.modules.bar

// the session lock: hypridle's lock_cmd (and so `loginctl lock-session`) calls `qs ipc call lock lock`
Scope {
    id: root

    // what was typed, shared by every screen's surface so any monitor can take the input
    property string password: ""
    property bool authenticating: false
    property bool failed: false
    // a message PAM marks as an error, e.g. pam_faillock's lockout
    property string pamMessage: ""

    readonly property bool locked: sessionLock.locked
    readonly property string user: Quickshell.env("USER")

    function lock() {
        if (sessionLock.locked)
            return;

        BarPopups.closeActive();
        root.clearInput();
        // written before locking: a crash in between only locks once more on the next start
        stateFile.setText("locked\n");
        sessionLock.locked = true;
    }

    function unlock() {
        sessionLock.locked = false;
        root.clearInput();
        stateFile.setText("");
    }

    function clearInput() {
        root.password = "";
        root.failed = false;
        root.pamMessage = "";
    }

    function submit() {
        if (root.authenticating || root.password.length === 0)
            return;

        root.failed = false;
        root.pamMessage = "";
        root.authenticating = true;

        if (!pam.start()) {
            root.authenticating = false;
            root.failed = true;
        }
    }

    onPasswordChanged: {
        if (root.password.length > 0) {
            root.failed = false;
            root.pamMessage = "";
        }
    }

    WlSessionLock {
        id: sessionLock

        LockSurface {
            lockScreen: root
        }
    }

    PamContext {
        id: pam

        // /etc/pam.d/quickshell, from security.pam.services.quickshell in modules/desktop.nix
        config: "quickshell"

        onPamMessage: {
            if (pam.responseRequired)
                pam.respond(root.password);
            else if (pam.messageIsError)
                root.pamMessage = pam.message;
        }

        onCompleted: result => {
            root.authenticating = false;

            if (result === PamResult.Success) {
                root.unlock();
                return;
            }

            root.password = "";
            root.failed = true;
        }

        onError: error => {
            console.warn("LockScreen: PAM error:", PamError.toString(error));
            root.authenticating = false;
            root.password = "";
            root.failed = true;
        }
    }

    // when quickshell dies while locked, Hyprland keeps the screens locked
    // (misc.allow_session_lock_restore) and the restarted shell takes the lock back from here
    FileView {
        id: stateFile
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/quickshell-lock-state"
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        if (String(stateFile.text()).trim() === "locked")
            root.lock();
    }

    IpcHandler {
        target: "lock"

        function lock(): void {
            root.lock();
        }

        // true only once the compositor confirms every output is covered, so lock_cmd
        // can tell a lock that never happened from one that did
        function isLocked(): bool {
            return sessionLock.secure;
        }

        // lock_cmd gave up waiting for the confirmation and is about to start hyprlock:
        // drop the pending request so the two lockers don't race for the session
        function abandon(): void {
            if (sessionLock.locked && !sessionLock.secure) {
                sessionLock.locked = false;
                root.clearInput();
                stateFile.setText("");
            }
        }
    }
}
