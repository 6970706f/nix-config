pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: theme

    // "dark" or "light", kept in the state dir so it outlives restarts and rebuilds
    property string mode: "dark"
    readonly property bool dark: theme.mode !== "light"

    readonly property color background: theme.dark ? "#000000" : "#ffffff"
    readonly property color surface: theme.background
    readonly property color foreground: theme.dark ? "#ffffff" : "#000000"

    readonly property color text: theme.foreground
    readonly property color secondaryText: shade(0.7)
    readonly property color mutedText: shade(0.48)
    readonly property color accentText: theme.background

    readonly property color border: shade(0.18)
    // small filled pieces that sit on a surface: meter tracks, badges, artwork placeholders
    readonly property color raised: shade(0.22)
    readonly property color hover: shade(0.15)
    readonly property color selected: shade(0.22)

    readonly property color accent: theme.foreground

    readonly property color error: theme.foreground
    readonly property color warning: theme.foreground
    readonly property color success: theme.foreground

    // older names the control center still reads
    readonly property color subtle: theme.secondaryText
    readonly property color muted: theme.mutedText
    readonly property color stroke: theme.border
    readonly property color iris: theme.accent
    readonly property color love: theme.error
    // assigned instead of bound, since a binding on an on<Uppercase> property is never re-evaluated
    property color onAccent: theme.accentText

    onAccentTextChanged: theme.onAccent = theme.accentText

    readonly property string fontFamily: Host.font
    readonly property int fontWeight: Font.ExtraLight
    readonly property string iconFont: Host.font + " Propo"

    readonly property int barHeight: 30
    readonly property int tabHeight: 29

    readonly property var icons: ({
        nix: "",
        search: cp(0xF0349),
        cpu: cp(0xF0EE0),
        memory: cp(0xF035B),
        volumeHigh: cp(0xF057E),
        volumeMid: cp(0xF0580),
        volumeOff: cp(0xF0581),
        mic: cp(0xF036C),
        micOff: cp(0xF036D),
        bluetooth: cp(0xF00AF),
        bluetoothOff: cp(0xF00B2),
        wifi1: cp(0xF091F),
        wifi2: cp(0xF0922),
        wifi3: cp(0xF0925),
        wifi4: cp(0xF0928),
        wifiOff: cp(0xF092D),
        ethernet: cp(0xF0200),
        network: cp(0xF05A9),
        networkOff: cp(0xF05AA),
        disk: cp(0xF02CA),
        lock: cp(0xF033E),
        power: cp(0xF0425),
        check: cp(0xF012C),
        refresh: cp(0xF0450),
        trash: cp(0xF0A7A),
        swap: cp(0xF04E1),
        chevronLeft: cp(0xF0141),
        chevronRight: cp(0xF0142),
        play: cp(0xF040A),
        pause: cp(0xF03E4),
        previous: cp(0xF04AE),
        next: cp(0xF04AD),
        music: cp(0xF075A),
        musicNote: cp(0xF0386),
        image: cp(0xF02E9),
        battery: cp(0xF0079),
        batteryCharging: cp(0xF0084),
        sun: cp(0xF0599),
        moon: cp(0xF0594),
        partlyCloudy: cp(0xF0595),
        cloudy: cp(0xF0590),
        fog: cp(0xF0591),
        rain: cp(0xF0597),
        snow: cp(0xF0598),
        storm: cp(0xF0593),
        bell: cp(0xF009A),
        bellOutline: cp(0xF009C),
        bellOff: cp(0xF009B),
        close: cp(0xF0156),
        chevronDown: cp(0xF0140),
        chevronUp: cp(0xF0143),
        clipboard: cp(0xF014D)
    })

    function cp(code) {
        return String.fromCodePoint(code);
    }

    function tint(color, alpha) {
        return Qt.rgba(color.r, color.g, color.b, alpha);
    }

    // opaque mix of the foreground over the background, so neutral tones follow the mode
    function shade(alpha) {
        return Qt.tint(theme.background, tint(theme.foreground, alpha));
    }

    // hover state for a solid accent fill: pulls it towards the background
    function accentHover(color) {
        return Qt.tint(color, tint(theme.background, 0.18));
    }

    function levelColor(percent, normalColor) {
        if (percent >= 90)
            return theme.error;
        return percent >= 70 ? theme.warning : normalColor;
    }

    function setMode(next) {
        if (next !== "dark" && next !== "light")
            return;
        theme.mode = next;
        try {
            stateFile.setText(JSON.stringify({ version: 1, mode: next }));
        } catch (error) {
            console.warn("Theme: could not save mode:", error);
        }
    }

    function toggle() {
        theme.setMode(theme.dark ? "light" : "dark");
    }

    function restore() {
        try {
            const raw = stateFile.text();
            const saved = raw && raw.trim().length > 0 ? JSON.parse(raw) : null;
            if (saved && (saved.mode === "dark" || saved.mode === "light"))
                theme.mode = saved.mode;
        } catch (error) {
            console.warn("Theme: state file is invalid; keeping the dark mode.", error);
        }
    }

    // blocking load, so the first frame already uses the saved mode instead of flashing dark
    FileView {
        id: stateFile
        path: Quickshell.statePath("theme.json")
        blockLoading: true
        printErrors: false
        watchChanges: false
        onLoaded: theme.restore()
        onSaveFailed: function(error) {
            console.warn("Theme: mode write failed:", error);
        }
    }

    IpcHandler {
        target: "theme"

        function toggle(): void {
            theme.toggle();
        }

        function set(mode: string): void {
            theme.setMode(mode);
        }

        function get(): string {
            return theme.mode;
        }
    }
}
