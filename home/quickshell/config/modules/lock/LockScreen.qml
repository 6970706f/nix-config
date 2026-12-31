import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.services

// the session lock: hypridle's lock_cmd (and so `loginctl lock-session`) calls `qs ipc call lock lock`
Scope {
    id: root

    // what was typed, shared by every screen's surface so any monitor can take the input
    property string password: ""
    property bool authenticating: false
    property bool failed: false
    // a message PAM marks as an error, e.g. pam_faillock's lockout
    property string pamMessage: ""

    // the field and the buttons are out of sight until a key or the mouse is used, and go again
    // once nothing has happened for a moment
    property bool awake: false
    readonly property bool active: root.awake || root.password.length > 0 || root.authenticating

    // Qt can't tell the state of Caps Lock, so it's worked out from the letters typed: unknown
    // (and false) until the first one
    property bool capsLock: false
    property bool capsLockKnown: false

    // the session action being asked about (services/Session) and the screen it's asked on
    property string asking: ""
    property string askingOn: ""

    // for the tests, through IPC. It says nothing about the password beyond that there is one
    readonly property string phase: {
        // not sessionLock.locked, which quickshell 0.3.2 doesn't notify about when unlocking
        if (!root.secure)
            return "";
        if (root.asking.length > 0)
            return root.asking;
        if (root.authenticating)
            return "checking";
        if (root.password.length > 0)
            return root.capsLock ? "typing capslock" : "typing";
        if (root.failed)
            return "failed";
        return root.awake ? "awake" : "idle";
    }

    // the compositor confirmed every output is covered (what core/Ipc's isLocked reports)
    readonly property bool secure: sessionLock.secure

    function lock() {
        if (sessionLock.locked)
            return;

        Popups.closeActive();
        root.clearInput();
        root.awake = false;
        root.capsLock = false;
        root.capsLockKnown = false;
        Wallpapers.refreshCurrent();
        // written before locking: a crash in between only locks once more on the next start
        stateFile.setText("locked\n");
        sessionLock.locked = true;
    }

    function unlock() {
        sessionLock.locked = false;
        root.clearInput();
        stateFile.setText("");
    }

    // lock_cmd gave up waiting for the confirmation and is about to start hyprlock:
    // drop the pending request so the two lockers don't race for the session
    function abandon() {
        if (sessionLock.locked && !sessionLock.secure) {
            sessionLock.locked = false;
            root.clearInput();
            stateFile.setText("");
        }
    }

    function clearInput() {
        root.password = "";
        root.failed = false;
        root.pamMessage = "";
        root.asking = "";
    }

    function wake() {
        root.awake = true;
        sleepDelay.restart();
    }

    // a key on its way to the field
    function keyPressed(event) {
        root.wake();
        if (event.key === Qt.Key_CapsLock) {
            if (root.capsLockKnown)
                root.capsLock = !root.capsLock;
            return;
        }
        const upper = event.text.toUpperCase();
        const lower = event.text.toLowerCase();
        if (event.text.length !== 1 || upper === lower)
            return;
        root.capsLock = (event.text === upper) !== ((event.modifiers & Qt.ShiftModifier) !== 0);
        root.capsLockKnown = true;
    }

    // asks before suspending, restarting or powering off
    function ask(action, screenName) {
        Session.error = "";
        root.askingOn = screenName;
        root.asking = action;
    }

    function stopAsking() {
        root.asking = "";
        root.wake();
    }

    function submit() {
        if (root.authenticating || root.password.length === 0)
            return;

        root.failed = false;
        root.pamMessage = "";
        root.authenticating = true;

        if (!pam.start())
            root.refuse("The password couldn't be checked");
    }

    // reason: when it isn't the password that's wrong
    function refuse(reason) {
        root.authenticating = false;
        root.password = "";
        root.failed = true;
        if (reason.length > 0)
            root.pamMessage = reason;
        root.wake();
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
            if (result === PamResult.Success) {
                root.authenticating = false;
                root.unlock();
                return;
            }
            root.refuse(result === PamResult.Error ? "The password couldn't be checked" : "");
        }

        onError: error => {
            console.warn("LockScreen: PAM error:", PamError.toString(error));
            root.refuse("The password couldn't be checked");
        }
    }

    Timer {
        id: sleepDelay
        interval: 4000
        onTriggered: root.awake = false
    }

    // the action worked: it either ends the session or has just paused it
    Connections {
        target: Session

        function onFinished(ok) {
            if (ok && root.asking.length > 0)
                root.stopAsking();
        }
    }

    // each screen's wallpaper, small, kept loaded so the lock comes up with it already there
    Variants {
        model: Quickshell.screens

        LockBackdrop.Picture {
            required property var modelData

            screenName: modelData.name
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
}
