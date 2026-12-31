pragma Singleton

import Quickshell
import QtQuick

// The time as the shell writes it: 24 h, dates in English whatever the system's locale is.
Singleton {
    id: root

    readonly property date date: clock.date
    readonly property string time: root.formatTime(clock.date)
    readonly property string shortDate: root.format(clock.date, "ddd d MMM") // Thu 31 Dec

    readonly property var locale: Qt.locale("en_GB")

    function format(date, pattern) {
        return date.toLocaleDateString(root.locale, pattern);
    }

    function formatTime(date) {
        return date.toLocaleTimeString(root.locale, "HH:mm");
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
}
