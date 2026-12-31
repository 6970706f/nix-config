pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.style

// Ending or pausing the session: the commands behind the power dialog and the launcher.
// Asking first is up to who calls run(); locking is the only action that never needs it.
Singleton {
    id: root

    readonly property var actions: [
        { key: "shutdown", label: "Power off", icon: Icons.power, danger: true,
          question: "Power off the computer?", details: "Open apps will be closed. Save your work first.", keywords: "shutdown turn off" },
        { key: "reboot", label: "Restart", icon: Icons.restart, danger: true,
          question: "Restart the computer?", details: "Open apps will be closed, then the system comes back.", keywords: "reboot" },
        { key: "suspend", label: "Sleep", icon: Icons.sleep, danger: false,
          question: "Put the computer to sleep?", details: "Apps stay open. Press a key to wake it.", keywords: "suspend" },
        { key: "hibernate", label: "Hibernate", icon: Icons.hibernate, danger: false,
          question: "Hibernate the computer?", details: "Memory is saved to disk, which has to be set up in the system.", keywords: "suspend disk" },
        { key: "logout", label: "Log out", icon: Icons.logout, danger: true,
          question: "Log out?", details: "Open apps will be closed and the login screen comes back.", keywords: "sign out exit quit session" },
        { key: "lock", label: "Lock", icon: Icons.lock, danger: false,
          question: "Lock the screen?", details: "The session keeps running behind the lock screen.", keywords: "screen" }
    ]

    property bool busy: false
    property string pending: ""
    property string error: ""

    // error is the first line of what the command said
    signal finished(bool ok)

    function action(key) {
        return root.actions.find(function(candidate) { return candidate.key === key; }) || null;
    }

    function command(key) {
        switch (key) {
        case "lock": return [Quickshell.shellPath("scripts/loginctl"), "lock-session"];
        case "suspend": return [Quickshell.shellPath("scripts/systemctl"), "suspend"];
        case "hibernate": return [Quickshell.shellPath("scripts/systemctl"), "hibernate"];
        case "logout": return [Quickshell.shellPath("scripts/hyprctl"), "dispatch", "hl.dsp.exit()"];
        case "reboot": return [Quickshell.shellPath("scripts/systemctl"), "reboot"];
        case "shutdown": return [Quickshell.shellPath("scripts/systemctl"), "poweroff"];
        }
        return [];
    }

    function run(key) {
        const next = root.command(key);
        if (root.busy || next.length === 0)
            return;
        root.error = "";
        root.pending = key;
        root.busy = true;
        process.exec(next);
    }

    Process {
        id: process
        stdout: StdioCollector {
            id: output
        }
        stderr: StdioCollector {
            id: errors
        }
        onExited: function(exitCode, exitStatus) {
            root.busy = false;
            // hyprctl exits 0 even when the dispatch is refused
            const refused = root.pending === "logout" && !String(output.text || "").startsWith("ok");
            const ok = exitCode === 0 && !refused;
            if (!ok) {
                const details = String(errors.text || output.text || "").trim();
                root.error = details.length > 0
                    ? details.split(/\r?\n/)[0]
                    : "The command failed. Check system permissions and configuration.";
            }
            root.finished(ok);
        }
    }
}
