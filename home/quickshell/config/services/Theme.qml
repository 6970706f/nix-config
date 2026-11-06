pragma Singleton

import Quickshell
import QtQuick

Singleton {
    id: theme

    readonly property color base: "#000000"
    readonly property color surface: "#141414"
    readonly property color raised: "#262626"
    readonly property color hover: "#3a3a3a"
    readonly property color stroke: Qt.tint(base, tint(text, 0.18))

    readonly property color text: "#ffffff"
    readonly property color subtle: "#b3b3b3"
    readonly property color muted: "#7a7a7a"
    readonly property color onAccent: "#000000"

    readonly property color iris: "#ffffff"

    readonly property color love: "#ffffff"
    readonly property color gold: "#ffffff"
    readonly property color mint: "#ffffff"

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
        star: cp(0xF04CE),
        starOutline: cp(0xF04D2),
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

    function levelColor(percent, normalColor) {
        if (percent >= 90)
            return love;
        return percent >= 70 ? gold : normalColor;
    }
}
