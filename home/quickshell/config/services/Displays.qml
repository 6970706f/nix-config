pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// The monitors as Hyprland reports them, and changing one of them for this session only:
// my.monitors also feeds the kernel's video= and SDDM, so a permanent change is made there.
//
// apply() switches at once and starts a countdown: without keep() the previous mode comes back,
// since a mode the monitor can't show would leave nothing to click. The countdown lives here
// and not in the dialog, so it survives whatever happens to the window that asked.
Singleton {
    id: root

    readonly property int confirmSeconds: 15

    // { name, description, width, height, refresh, scale, x, y, focused, modes: [{ width, height, rates }] }
    // modes from the largest to the smallest, rates from the fastest to the slowest
    property var monitors: []
    // { monitor, previous, next }, both modes as { width, height, refresh, scale }
    property var pending: null
    property int secondsLeft: 0
    property bool busy: false
    property string error: ""

    property real deadline: 0
    // what the running monitor-mode call is for: "apply" or "revert"
    property string running: ""
    property var requested: null
    property bool revertQueued: false

    signal reverted()
    signal kept()

    function monitor(name) {
        return root.monitors.find(function(candidate) { return candidate.name === name; }) || root.monitors[0] || null;
    }

    function refresh() {
        if (!query.running)
            query.running = true;
    }

    function parse(text) {
        let parsed;
        try {
            parsed = JSON.parse(text);
        } catch (error) {
            return [];
        }
        return parsed.filter(function(info) { return !info.disabled; }).map(root.describe);
    }

    function describe(info) {
        const sizes = ({});
        const add = function(width, height, refresh) {
            const key = width + "x" + height;
            if (!sizes[key])
                sizes[key] = { width: width, height: height, rates: [] };
            // 60.00 and 59.94 Hz are one entry for whoever reads the list; the faster one wins
            const rates = sizes[key].rates;
            const same = rates.findIndex(function(rate) { return Math.round(rate) === Math.round(refresh); });
            if (same < 0)
                rates.push(refresh);
            else
                rates[same] = Math.max(rates[same], refresh);
        };
        add(info.width, info.height, info.refreshRate);
        (info.availableModes || []).forEach(function(mode) {
            const match = String(mode).match(/^(\d+)x(\d+)@([\d.]+)Hz$/);
            if (match)
                add(Number(match[1]), Number(match[2]), Number(match[3]));
        });
        const modes = Object.values(sizes).sort(function(a, b) { return b.width * b.height - a.width * a.height; });
        modes.forEach(function(mode) { mode.rates.sort(function(a, b) { return b - a; }); });
        return {
            name: info.name,
            description: info.description || info.name,
            width: info.width,
            height: info.height,
            refresh: info.refreshRate,
            scale: info.scale,
            x: info.x,
            y: info.y,
            focused: info.focused === true,
            modes: modes
        };
    }

    function rates(monitor, width, height) {
        const mode = monitor ? monitor.modes.find(function(candidate) {
            return candidate.width === width && candidate.height === height;
        }) : null;
        return mode ? mode.rates : [];
    }

    // only the scales that leave whole logical pixels: Hyprland refuses the others
    function scales(width, height) {
        const whole = [1, 1.25, 1.5, 1.6, 2].filter(function(scale) {
            return Number.isInteger(width / scale) && Number.isInteger(height / scale) && height / scale >= 600;
        });
        // 160% only stands in for the 150% that some widths can't have
        return whole.indexOf(1.5) < 0 ? whole : whole.filter(function(scale) { return scale !== 1.6; });
    }

    function sizeLabel(mode) {
        return mode.width + "×" + mode.height;
    }

    function aspectLabel(mode) {
        const ratio = mode.width / mode.height;
        if (ratio > 2.2)
            return "21:9";
        if (ratio > 1.7)
            return "16:9";
        if (ratio > 1.55)
            return "16:10";
        return ratio > 1.3 ? "4:3" : "5:4";
    }

    function current(monitor) {
        return { width: monitor.width, height: monitor.height, refresh: monitor.refresh, scale: monitor.scale };
    }

    function sameMode(a, b) {
        return a.width === b.width && a.height === b.height
            && Math.round(a.refresh) === Math.round(b.refresh) && a.scale === b.scale;
    }

    // next: any of { width, height, refresh, scale }. The refresh rate and the scale follow the
    // resolution when they aren't given and the new one doesn't have them
    function complete(monitor, next) {
        const wanted = Object.assign(root.current(monitor), next);
        const rates = root.rates(monitor, wanted.width, wanted.height);
        const near = rates.find(function(rate) { return Math.round(rate) === Math.round(wanted.refresh); });
        if (near !== undefined)
            wanted.refresh = near;
        else if (rates.length > 0)
            wanted.refresh = rates.find(function(rate) { return rate <= wanted.refresh; }) || rates[0];
        const scales = root.scales(wanted.width, wanted.height);
        if (scales.indexOf(wanted.scale) < 0 && !root.sameSize(monitor, wanted))
            wanted.scale = 1;
        return wanted;
    }

    function sameSize(a, b) {
        return a.width === b.width && a.height === b.height;
    }

    // "" when it started, otherwise why not
    function apply(name, next) {
        const monitor = root.monitor(name);
        if (!monitor)
            return "no monitor to change";
        if (root.busy || root.pending)
            return "another change is waiting";
        const wanted = root.complete(monitor, next);
        if (root.sameMode(wanted, monitor))
            return "";
        root.requested = {
            monitor: monitor.name,
            previous: Object.assign(root.current(monitor), { position: monitor.x + "x" + monitor.y }),
            next: wanted
        };
        root.call("apply", monitor.name, wanted);
        return "";
    }

    function keep() {
        if (!root.pending)
            return;
        root.pending = null;
        root.kept();
    }

    function revert() {
        if (!root.pending)
            return;
        // the mode before the change, not `hyprctl reload`, which would also drop everything
        // else set since the session started
        if (root.busy) {
            root.revertQueued = true;
            return;
        }
        const change = root.pending;
        root.pending = null;
        root.call("revert", change.monitor, change.previous);
    }

    // back to the configured mode on every monitor (my.monitors)
    function reset() {
        if (root.busy || root.pending)
            return;
        root.running = "reset";
        root.error = "";
        root.busy = true;
        setter.exec([Quickshell.shellPath("scripts/monitor-mode")]);
    }

    function call(what, name, mode) {
        root.running = what;
        root.error = "";
        root.busy = true;
        setter.exec([
            Quickshell.shellPath("scripts/monitor-mode"), name,
            mode.width + "x" + mode.height + "@" + mode.refresh.toFixed(2),
            String(mode.scale), mode.position || "auto"
        ]);
    }

    function tick() {
        if (!root.pending)
            return;
        root.secondsLeft = Math.max(0, Math.ceil((root.deadline - Date.now()) / 1000));
        if (root.secondsLeft === 0)
            root.revert();
    }

    Component.onCompleted: root.refresh()

    Process {
        id: query
        command: [Quickshell.shellPath("scripts/hyprctl"), "monitors", "-j"]
        stdout: StdioCollector {
            id: queryOutput
        }
        onExited: function(exitCode, exitStatus) {
            root.monitors = exitCode === 0 ? root.parse(queryOutput.text) : [];
        }
    }

    Process {
        id: setter
        stdout: StdioCollector {
            id: setterOutput
        }
        stderr: StdioCollector {
            id: setterErrors
        }
        onExited: function(exitCode, exitStatus) {
            root.busy = false;
            const what = root.running;
            root.running = "";
            // hyprctl exits 0 even when it refuses; it answers "ok" when it doesn't
            const answer = String(setterOutput.text || "").trim();
            const ok = exitCode === 0 && answer.startsWith("ok");
            if (!ok) {
                root.error = String(setterErrors.text || answer || "").trim().split(/\r?\n/)[0]
                    || "Hyprland refused the change.";
                console.warn("Displays:", what, "failed:", root.error);
            } else if (what === "apply") {
                root.pending = root.requested;
                root.deadline = Date.now() + root.confirmSeconds * 1000;
                root.secondsLeft = root.confirmSeconds;
            } else if (what === "revert") {
                root.reverted();
            }
            root.refresh();
            if (root.revertQueued) {
                root.revertQueued = false;
                root.revert();
            }
        }
    }

    Timer {
        interval: 250
        repeat: true
        running: root.pending !== null
        onTriggered: root.tick()
    }

    // monitors come and go
    Connections {
        target: Quickshell

        function onScreensChanged() {
            root.refresh();
        }
    }
}
