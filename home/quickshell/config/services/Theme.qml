pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: theme

    // mirror of the theme manager's global mode; changing it goes through theme-core
    property string mode: Host.theme.defaultMode
    readonly property bool dark: theme.mode !== "light"
    property bool stateMissing: false
    // home/theme/themes/<mode>.json
    readonly property var palette: Host.theme.palettes[theme.mode]

    readonly property color background: theme.palette.background
    readonly property color surface: theme.palette.surface
    readonly property color foreground: theme.palette.foreground

    readonly property color text: theme.palette.text
    readonly property color secondaryText: theme.palette.secondaryText
    readonly property color mutedText: theme.palette.mutedText
    readonly property color accentText: theme.palette.accentText

    readonly property color border: theme.palette.border
    // small filled pieces that sit on a surface: meter tracks, badges, artwork placeholders
    readonly property color raised: theme.palette.raised
    readonly property color hover: theme.palette.hover
    readonly property color selected: theme.palette.selected

    readonly property color accent: theme.palette.accent

    readonly property color error: theme.palette.error
    readonly property color warning: theme.palette.warning
    readonly property color success: theme.palette.success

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

    // hover state for a solid accent fill: pulls it towards the background
    function accentHover(color) {
        return Qt.tint(color, tint(theme.background, 0.18));
    }

    function levelColor(percent, normalColor) {
        if (percent >= 90)
            return theme.error;
        return percent >= 70 ? theme.warning : normalColor;
    }

    // the mode only changes here once theme-core has written it, so the shell never
    // disagrees with the other apps; its report goes to the theme manager's log
    function setMode(next) {
        if (Host.theme.palettes[next] === undefined)
            return;
        Quickshell.execDetached([Quickshell.shellPath("scripts/theme-core"), "set", next]);
    }

    function toggle() {
        Quickshell.execDetached([Quickshell.shellPath("scripts/theme-core"), "toggle"]);
    }

    function readState() {
        const saved = String(stateFile.text()).trim();
        theme.mode = Host.theme.palettes[saved] !== undefined ? saved : Host.theme.defaultMode;
    }

    // blocking load, so the first frame already uses the saved mode instead of flashing dark
    FileView {
        id: stateFile
        path: Host.theme.stateFile
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            theme.stateMissing = false;
            theme.readState();
        }
        onLoadFailed: {
            theme.stateMissing = true;
            theme.mode = Host.theme.defaultMode;
        }
    }

    // a file that doesn't exist yet can't be watched: look again until theme-core creates it
    Timer {
        interval: 2000
        repeat: true
        running: theme.stateMissing
        onTriggered: stateFile.reload()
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
