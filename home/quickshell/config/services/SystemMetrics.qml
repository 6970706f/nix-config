pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: metrics

    property int cpuUsage: 0
    property int cpuCores: 1
    property string cpuModel: "Detecting processor…"
    property int cpuFrequencyMhz: 0
    property real load1: 0
    property real load5: 0
    property real load15: 0
    property int uptimeSeconds: 0
    property int processCount: 0

    property real lastCpuTotal: -1
    property real lastCpuIdle: -1

    property int memTotalKb: 0
    property int memAvailableKb: 0
    property int memFreeKb: 0
    property int memCachedKb: 0
    property int memUsedKb: 0
    property int swapTotalKb: 0
    property int swapFreeKb: 0
    property int memoryUsage: 0

    property int diskTotalKb: 0
    property int diskUsedKb: 0
    property string diskPercent: "--"
    property int diskAvailableKb: 0
    property string diskDevice: ""
    property string diskType: ""
    // filesystems on block devices: { device, type, totalKb, usedKb, availableKb, percent, mountpoint }
    property var mounts: []
    // bytes per second across all disks, from two consecutive readings; -1 until there are two
    property real diskReadRate: -1
    property real diskWriteRate: -1
    property var lastDiskIo: null
    property var topCpuProcesses: []
    property var topMemoryProcesses: []

    function refreshDetails() {
        if (!detailsProcess.running)
            detailsProcess.running = true;
    }

    function formatMemory(kilobytes) {
        const value = Math.max(0, Number(kilobytes) || 0);
        if (value >= 1048576)
            return (value / 1048576).toFixed(1) + " GiB";
        if (value >= 1024)
            return Math.round(value / 1024) + " MiB";
        return Math.round(value) + " KiB";
    }

    function formatUptime(seconds) {
        const value = Math.max(0, Number(seconds) || 0);
        const days = Math.floor(value / 86400);
        const hours = Math.floor((value % 86400) / 3600);
        const minutes = Math.floor((value % 3600) / 60);
        if (days > 0)
            return days + "d " + hours + "h";
        if (hours > 0)
            return hours + "h " + minutes + "m";
        return minutes + "m";
    }

    function formatRate(bytesPerSecond) {
        if (bytesPerSecond < 0)
            return "--";
        return metrics.formatMemory(bytesPerSecond / 1024) + "/s";
    }

    function clampPercent(value) {
        return Math.max(0, Math.min(100, Number(value) || 0));
    }

    function parseStat(output) {
        const match = String(output || "").match(/^cpu +(.*)$/m);
        if (!match)
            return;

        const counters = match[1].trim().split(/ +/).slice(0, 8);
        if (counters.length < 5)
            return;

        let total = 0;
        for (let i = 0; i < counters.length; i++)
            total += Number(counters[i]) || 0;

        const idle = (Number(counters[3]) || 0) + (Number(counters[4]) || 0);
        if (lastCpuTotal >= 0 && total > lastCpuTotal) {
            const deltaTotal = total - lastCpuTotal;
            const deltaIdle = idle - lastCpuIdle;
            cpuUsage = clampPercent(Math.round((deltaTotal - deltaIdle) * 100 / deltaTotal));
        }
        lastCpuTotal = total;
        lastCpuIdle = idle;
    }

    function parseMemInfo(output) {
        const values = ({});
        const lines = String(output || "").split("\n");

        for (let i = 0; i < lines.length; i++) {
            const match = lines[i].match(/^(\w+): +(\d+)/);
            if (match)
                values[match[1]] = parseInt(match[2], 10);
        }

        memTotalKb = values.MemTotal || 0;
        memAvailableKb = values.MemAvailable || 0;
        memFreeKb = values.MemFree || 0;
        memCachedKb = (values.Cached || 0) + (values.Buffers || 0) + (values.SReclaimable || 0);
        memUsedKb = Math.max(0, memTotalKb - memAvailableKb);
        memoryUsage = memTotalKb > 0
            ? clampPercent(Math.round(memUsedKb * 100 / memTotalKb))
            : 0;

        swapTotalKb = values.SwapTotal || 0;
        swapFreeKb = values.SwapFree || 0;
    }

    function parseDetails(output) {
        const values = ({});
        const cpuList = [];
        const memoryList = [];
        const mountList = [];
        const lines = String(output || "").split(/\r?\n/);

        for (let i = 0; i < lines.length; i++) {
            if (lines[i].length === 0)
                continue;

            const separator = lines[i].indexOf("|");
            if (separator < 0)
                continue;

            const key = lines[i].substring(0, separator);
            const fields = lines[i].substring(separator + 1).split("|");

            if (key === "cpu_proc") {
                cpuList.push({
                    pid: fields[0] || "",
                    name: fields[1] || "unknown",
                    cpu: Number(fields[2]) || 0,
                    mem: Number(fields[3]) || 0,
                    rss: Number(fields[4]) || 0
                });
            } else if (key === "mount") {
                mountList.push({
                    device: fields[0] || "",
                    type: fields[1] || "",
                    totalKb: Number(fields[2]) || 0,
                    usedKb: Number(fields[3]) || 0,
                    availableKb: Number(fields[4]) || 0,
                    percent: parseInt(fields[5] || "0", 10) || 0,
                    mountpoint: fields.slice(6).join("|")
                });
            } else if (key === "mem_proc") {
                memoryList.push({
                    pid: fields[0] || "",
                    name: fields[1] || "unknown",
                    cpu: Number(fields[2]) || 0,
                    mem: Number(fields[3]) || 0,
                    rss: Number(fields[4]) || 0
                });
            } else {
                values[key] = fields;
            }
        }

        cpuModel = (values.cpu_model && values.cpu_model[0])
            ? values.cpu_model.join("|")
            : "Processor model unavailable";
        cpuCores = Math.max(1, parseInt((values.cores || [1])[0], 10) || 1);
        cpuFrequencyMhz = Math.round(Number((values.cpu_mhz || [0])[0]) || 0);

        const load = values.load || [];
        load1 = Number(load[0]) || 0;
        load5 = Number(load[1]) || 0;
        load15 = Number(load[2]) || 0;
        uptimeSeconds = parseInt((values.uptime || [0])[0], 10) || 0;
        processCount = parseInt((values.processes || [0])[0], 10) || 0;

        const disk = values.disk || [];
        diskTotalKb = parseInt(disk[0] || "0", 10) || 0;
        diskUsedKb = parseInt(disk[1] || "0", 10) || 0;
        diskPercent = disk[2] || "--";
        diskAvailableKb = parseInt(disk[3] || "0", 10) || 0;
        mounts = mountList;
        const rootMount = mountList.find(function(mount) { return mount.mountpoint === "/"; });
        diskDevice = rootMount ? rootMount.device.replace(/^\/dev\//, "") : "";
        diskType = rootMount ? rootMount.type : "";

        const io = values.diskio || [];
        const now = Date.now();
        const sample = { read: Number(io[0]) || 0, written: Number(io[1]) || 0, time: now };
        // a reading from long ago (the page was closed) would average over minutes: start over
        if (io.length >= 2 && lastDiskIo && now > lastDiskIo.time && now - lastDiskIo.time < 10000) {
            const seconds = (now - lastDiskIo.time) / 1000;
            diskReadRate = Math.max(0, (sample.read - lastDiskIo.read) / seconds);
            diskWriteRate = Math.max(0, (sample.written - lastDiskIo.written) / seconds);
        } else {
            diskReadRate = -1;
            diskWriteRate = -1;
        }
        lastDiskIo = io.length >= 2 ? sample : null;

        topCpuProcesses = cpuList;
        topMemoryProcesses = memoryList;
    }

    FileView {
        id: statFile
        path: "/proc/stat"
        onLoaded: metrics.parseStat(text())
    }

    FileView {
        id: memInfoFile
        path: "/proc/meminfo"
        onLoaded: metrics.parseMemInfo(text())
    }

    Timer {
        interval: 1500
        running: true
        repeat: true
        onTriggered: {
            statFile.reload();
            memInfoFile.reload();
        }
    }

    Process {
        id: detailsProcess
        command: [Quickshell.shellPath("scripts/metrics-details")]
        running: true

        stdout: StdioCollector {
            onStreamFinished: metrics.parseDetails(this.text)
        }
    }
}
