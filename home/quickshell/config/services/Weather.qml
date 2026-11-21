pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.config

// The open-meteo forecast for my.location, fetched once for the whole shell (not once per
// screen) every 30 minutes. The last answer is cached, so a restart within that window
// doesn't fetch again and the calendar has a forecast from its first frame.
Singleton {
    id: root

    readonly property string locationName: Settings.values["weather.locationName"]
    readonly property real latitude: Settings.values["weather.latitude"]
    readonly property real longitude: Settings.values["weather.longitude"]

    // "YYYY-MM-DD" -> { code, high, low, hours: [{ time, temperature, rain, wind }] }
    property var byDate: ({})
    property string current: "" // e.g. "21°"
    property int currentCode: -1 // WMO weather code
    // loading, ready, unavailable (bad answer), offline (no connection)
    property string status: "loading"

    readonly property int refreshInterval: 30 * 60 * 1000
    readonly property int retryInterval: 60 * 1000

    readonly property string url: "https://api.open-meteo.com/v1/forecast?latitude=" + root.latitude
        + "&longitude=" + root.longitude
        + "&current=temperature_2m,weather_code&daily=weather_code,temperature_2m_max,temperature_2m_min&hourly=temperature_2m,precipitation_probability,wind_speed_10m&forecast_days=8&timezone="
        + encodeURIComponent(Host.timeZone)

    // a location changed in the settings fetches right away (the refresh timer only runs
    // once the startup check below is done)
    onUrlChanged: {
        if (refreshTimer.running) {
            root.byDate = {};
            root.status = "loading";
            root.refresh();
        }
    }

    function refresh() {
        if (!fetcher.running)
            fetcher.running = true;
    }

    // fills the properties from an open-meteo answer; false when it isn't one
    function apply(text) {
        try {
            const data = JSON.parse(text);
            const daily = data.daily;
            const hourly = data.hourly;
            const forecast = {};
            for (let i = 0; i < daily.time.length; i++) {
                forecast[daily.time[i]] = {
                    code: daily.weather_code[i],
                    high: Math.round(daily.temperature_2m_max[i]),
                    low: Math.round(daily.temperature_2m_min[i]),
                    hours: []
                };
            }
            for (let i = 0; i < hourly.time.length; i++) {
                const key = hourly.time[i].slice(0, 10);
                if (forecast[key]) {
                    forecast[key].hours.push({
                        time: hourly.time[i].slice(11, 16),
                        temperature: Math.round(hourly.temperature_2m[i]),
                        rain: hourly.precipitation_probability[i],
                        wind: Math.round(hourly.wind_speed_10m[i])
                    });
                }
            }
            root.byDate = forecast;
            root.currentCode = data.current.weather_code;
            root.current = Math.round(data.current.temperature_2m) + "°";
            root.status = "ready";
            return true;
        } catch (error) {
            return false;
        }
    }

    function hasForecast() {
        return Object.keys(root.byDate).length > 0;
    }

    // { url, fetchedAt, answer }: the url ties the cache to the location
    FileView {
        id: cache
        path: Quickshell.cachePath("weather.json")
        blockLoading: true
        printErrors: false
        atomicWrites: true
    }

    Component.onCompleted: {
        let age = Infinity;
        try {
            const saved = JSON.parse(String(cache.text()));
            if (saved.url === root.url && root.apply(saved.answer))
                age = Date.now() - Number(saved.fetchedAt || 0);
        } catch (error) {
            // no cache yet, or an unreadable one: fetch
        }
        if (age >= 0 && age < root.refreshInterval)
            refreshTimer.interval = root.refreshInterval - age;
        else
            root.refresh();
        refreshTimer.start();
    }

    Process {
        id: fetcher
        command: [Quickshell.shellPath("scripts/curl"), "-fsS", "--max-time", "12", root.url]

        stdout: StdioCollector {
            onStreamFinished: {
                if (root.apply(this.text)) {
                    cache.setText(JSON.stringify({ url: root.url, fetchedAt: Date.now(), answer: this.text }));
                } else if (!root.hasForecast()) {
                    root.status = "unavailable";
                    retryTimer.start();
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (this.text.trim().length > 0 && !root.hasForecast())
                    root.status = "offline";
            }
        }
    }

    Timer {
        id: retryTimer
        interval: root.retryInterval
        onTriggered: root.refresh()
    }

    Timer {
        id: refreshTimer
        repeat: true
        onTriggered: {
            refreshTimer.interval = root.refreshInterval;
            root.refresh();
        }
    }
}
