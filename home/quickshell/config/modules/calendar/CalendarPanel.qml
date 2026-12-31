import Quickshell
import QtQuick
import qs.components
import qs.core
import qs.services
import qs.style

PopupWindow {
    id: root

    readonly property int clockSize: 28

    readonly property var monthNames: [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December"
    ]
    readonly property var weekdayNames: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    readonly property var weekdayNamesLong: [
        "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"
    ]

    property int displayedYear: calendarClock.date.getFullYear()
    property int displayedMonth: calendarClock.date.getMonth()
    property var selectedDate: new Date(
        calendarClock.date.getFullYear(),
        calendarClock.date.getMonth(),
        calendarClock.date.getDate()
    )

    readonly property string todayKey: dateKey(
        calendarClock.date.getFullYear(),
        calendarClock.date.getMonth(),
        calendarClock.date.getDate()
    )
    readonly property string selectedDateKey: dateKey(
        selectedDate.getFullYear(),
        selectedDate.getMonth(),
        selectedDate.getDate()
    )
    readonly property var calendarDays: buildCalendarDays(displayedYear, displayedMonth)
    readonly property var selectedForecast: Weather.byDate[selectedDateKey]
    readonly property var selectedHours: selectedForecast ? selectedForecast.hours : []

    panelWidth: 344
    panelHeight: (selectedForecast ? 610 : 460)

    SystemClock {
        id: calendarClock
        precision: SystemClock.Minutes
    }

    function weatherSymbol(code) {
        if (code === 0) return Icons.sun;
        if (code === 1 || code === 2) return Icons.partlyCloudy;
        if (code === 3) return Icons.cloudy;
        if (code === 45 || code === 48) return Icons.fog;
        if (code >= 51 && code <= 67) return Icons.rain;
        if (code >= 71 && code <= 77) return Icons.snow;
        if (code >= 80 && code <= 82) return Icons.rain;
        if (code >= 95) return Icons.storm;
        return Icons.cloudy;
    }

    function updateWeatherChart() {
        weatherChart.requestPaint();
    }

    onSelectedDateKeyChanged: updateWeatherChart()

    Connections {
        target: Theme

        function onModeChanged() {
            root.updateWeatherChart();
        }
    }

    Connections {
        target: Weather

        function onByDateChanged() {
            root.updateWeatherChart();
        }
    }

    function twoDigits(value) {
        return value < 10 ? "0" + value : String(value);
    }

    function dateKey(year, month, day) {
        return String(year) + "-" + twoDigits(month + 1) + "-" + twoDigits(day);
    }

    function formatTime(date) {
        return twoDigits(date.getHours()) + ":" + twoDigits(date.getMinutes());
    }

    function formatFullDate(date) {
        return weekdayNamesLong[date.getDay()] + ", "
            + monthNames[date.getMonth()] + " "
            + date.getDate() + ", " + date.getFullYear();
    }

    function buildCalendarDays(year, month) {
        const firstOfMonth = new Date(year, month, 1);
        const mondayFirstOffset = (firstOfMonth.getDay() + 6) % 7;
        const days = [];

        for (let index = 0; index < 42; index++) {
            const date = new Date(year, month, 1 - mondayFirstOffset + index);
            days.push({
                year: date.getFullYear(),
                month: date.getMonth(),
                day: date.getDate(),
                key: dateKey(date.getFullYear(), date.getMonth(), date.getDate()),
                currentMonth: date.getFullYear() === year && date.getMonth() === month
            });
        }

        return days;
    }

    function setDisplayedMonth(year, month) {
        const normalizedMonth = new Date(year, month, 1);
        displayedYear = normalizedMonth.getFullYear();
        displayedMonth = normalizedMonth.getMonth();
    }

    function changeMonth(offset) {
        setDisplayedMonth(displayedYear, displayedMonth + offset);
    }

    function selectDay(year, month, day) {
        selectedDate = new Date(year, month, day);
        if (year !== displayedYear || month !== displayedMonth)
            setDisplayedMonth(year, month);
    }

    function goToToday() {
        const now = calendarClock.date;
        setDisplayedMonth(now.getFullYear(), now.getMonth());
        selectedDate = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    }

    function openPanel() {
        goToToday();
        open = true;
    }

    function togglePanel() {
        if (open)
            closePanel();
        else
            openPanel();
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: root.open
        onActivated: root.closePanel()
    }

    PanelSurface {
        id: outerBorder
        window: root

        Column {
            id: contentColumn
            anchors.fill: parent
            spacing: 8

            Item {
                id: dateHeader
                width: parent.width
                height: 64

                Column {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0

                    UiText {
                        id: timeLabel
                        text: root.formatTime(calendarClock.date)
                        font.pixelSize: root.clockSize
                        font.weight: Tokens.weightMedium
                        font.features: ({ tnum: 1 })
                    }

                    UiText {
                        text: root.formatFullDate(calendarClock.date)
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontSmall
                    }
                }

                Column {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    Icon {
                        anchors.right: parent.right
                        text: root.selectedForecast
                            ? root.weatherSymbol(root.selectedForecast.code)
                            : (Weather.currentCode >= 0 ? root.weatherSymbol(Weather.currentCode) : "")
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontTitle
                    }

                    UiText {
                        anchors.right: parent.right
                        text: root.selectedForecast
                            ? root.selectedForecast.high + "° / " + root.selectedForecast.low + "°"
                            : (root.selectedDateKey === root.todayKey && Weather.current.length
                                ? "Now " + Weather.current
                                : "No forecast")
                        font.pixelSize: Tokens.fontBody
                    }

                    UiText {
                        anchors.right: parent.right
                        text: Weather.locationName
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontTiny
                    }
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Theme.line
                }
            }

            Item {
                id: monthNavigation
                width: parent.width
                height: 32

                SoftButton {
                    id: previousMonthButton
                    anchors.left: parent.left
                    variant: "ghost"
                    glyph: Icons.chevronLeft
                    onClicked: root.changeMonth(-1)
                }

                UiText {
                    anchors.centerIn: parent
                    text: root.monthNames[root.displayedMonth] + " " + root.displayedYear
                    font.weight: Tokens.weightMedium
                    font.pixelSize: Tokens.fontDefault
                }

                SoftButton {
                    id: nextMonthButton
                    anchors.right: todayButton.left
                    anchors.rightMargin: 2
                    variant: "ghost"
                    glyph: Icons.chevronRight
                    onClicked: root.changeMonth(1)
                }

                SoftButton {
                    id: todayButton
                    anchors.right: parent.right
                    label: "Today"
                    fontSize: Tokens.fontSmall
                    onClicked: root.goToToday()
                }
            }

            Row {
                id: weekdayHeader
                width: parent.width
                height: 16
                spacing: 2

                Repeater {
                    model: root.weekdayNames

                    delegate: Item {
                        required property string modelData
                        required property int index
                        width: (weekdayHeader.width - (weekdayHeader.spacing * 6)) / 7
                        height: weekdayHeader.height

                        UiText {
                            anchors.centerIn: parent
                            text: parent.modelData
                            color: parent.index >= 5 ? Theme.secondaryText : Theme.mutedText
                            font.pixelSize: Tokens.fontCaption
                        }
                    }
                }
            }

            Grid {
                id: dayGrid
                width: parent.width
                height: (6 * 46) + (5 * 2)
                columns: 7
                rowSpacing: 2
                columnSpacing: 2

                Repeater {
                    model: root.calendarDays

                    delegate: Item {
                        id: dayCell
                        required property var modelData

                        width: (dayGrid.width - (dayGrid.columnSpacing * 6)) / 7
                        height: 46

                        readonly property bool isToday: modelData.key === root.todayKey
                        readonly property bool isSelected: modelData.key === root.selectedDateKey
                        readonly property var forecast: Weather.byDate[modelData.key]
                        readonly property color inkColor: isSelected
                            ? Theme.accentText
                            : (modelData.currentMonth ? Theme.text : Theme.mutedText)

                        Rectangle {
                            anchors.fill: parent
                            radius: Tokens.radiusField
                            color: dayMouse.containsMouse ? Theme.cardHover : "transparent"
                            border.width: dayCell.isToday && !dayCell.isSelected ? 1 : 0
                            border.color: Theme.accent
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: Tokens.radiusField
                            visible: dayCell.isSelected
                            color: Theme.accent
                        }

                        UiText {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.leftMargin: 7
                            anchors.topMargin: 5
                            text: String(dayCell.modelData.day)
                            color: dayCell.inkColor
                            font.weight: dayCell.isToday || dayCell.isSelected ? Tokens.weightStrong : Tokens.weightRegular
                            font.pixelSize: Tokens.fontBody
                        }

                        Icon {
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.rightMargin: 5
                            anchors.topMargin: 4
                            text: dayCell.forecast ? root.weatherSymbol(dayCell.forecast.code) : ""
                            color: dayCell.isSelected
                                ? Theme.accentText
                                : Theme.secondaryText
                            font.pixelSize: Tokens.fontDefault
                        }

                        UiText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 4
                            text: dayCell.forecast ? dayCell.forecast.high + "° " + dayCell.forecast.low + "°" : ""
                            color: dayCell.isSelected
                                ? Theme.accentText
                                : (dayCell.modelData.currentMonth ? Theme.secondaryText : Theme.mutedText)
                            font.pixelSize: Tokens.fontTiny
                        }

                        MouseArea {
                            id: dayMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectDay(
                                dayCell.modelData.year,
                                dayCell.modelData.month,
                                dayCell.modelData.day
                            )
                        }
                    }
                }
            }

            Rectangle {
                visible: !!root.selectedForecast
                width: parent.width
                height: 142
                radius: Tokens.radiusCard
                color: Theme.card

                Column {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 3

                    UiText {
                        width: parent.width
                        text: root.formatFullDate(root.selectedDate)
                        font.pixelSize: Tokens.fontBody
                        elide: Text.ElideRight
                    }

                    Canvas {
                        id: weatherChart
                        width: parent.width
                        height: 88

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const hours = root.selectedHours;
                            if (!hours || hours.length === 0)
                                return;

                            const left = 16;
                            const right = width - 16;
                            const top = 18;
                            const bottom = height - 18;
                            const values = hours.map(function(item) { return item.temperature; });
                            const minValue = Math.min.apply(null, values) - 2;
                            const maxValue = Math.max.apply(null, values) + 2;
                            const xAt = function(index) {
                                return left + (right - left) * index / Math.max(1, hours.length - 1);
                            };
                            const yAt = function(value) {
                                return bottom - (value - minValue) / Math.max(1, maxValue - minValue) * (bottom - top);
                            };
                            const trace = function() {
                                ctx.moveTo(xAt(0), yAt(values[0]));
                                for (let i = 1; i < hours.length; i++)
                                    ctx.lineTo(xAt(i), yAt(values[i]));
                            };

                            ctx.beginPath();
                            trace();
                            ctx.strokeStyle = Theme.accent.toString();
                            ctx.lineWidth = 1.5;
                            ctx.stroke();

                            ctx.font = "400 9px '" + Theme.fontFamily + "'";
                            ctx.textAlign = "center";
                            const labelStep = Math.max(1, Math.floor((hours.length - 1) / 5));
                            for (let i = 0; i < hours.length; i += labelStep) {
                                const x = xAt(i);
                                const y = yAt(values[i]);
                                ctx.fillStyle = Theme.text.toString();
                                ctx.beginPath();
                                ctx.arc(x, y, 2.5, 0, Math.PI * 2);
                                ctx.fill();
                                ctx.fillText(values[i] + "°", x, Math.max(10, y - 6));
                                ctx.fillStyle = Theme.mutedText.toString();
                                ctx.fillText(hours[i].time.slice(0, 5), x, height - 3);
                            }
                        }
                    }

                    UiText {
                        width: parent.width
                        text: {
                            const hours = root.selectedHours || [];
                            if (hours.length === 0) return "Hourly details unavailable";
                            const rain = Math.max.apply(null, hours.map(function(item) { return item.rain; }));
                            const wind = Math.round(hours.reduce(function(total, item) { return total + item.wind; }, 0) / hours.length);
                            return "Rain up to " + rain + "%   ·   Wind " + wind + " km/h";
                        }
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontCaption
                    }
                }
            }
        }
    }
}
