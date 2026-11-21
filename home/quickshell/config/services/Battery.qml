pragma Singleton

import Quickshell
import Quickshell.Services.UPower
import QtQuick
import qs.style

// The laptop battery, from UPower (services.upower in modules/services.nix): event-driven, so
// nothing polls. On a machine without one (or without UPower running) `available` is false.
Singleton {
    id: root

    // UPower's display device is the combined laptop battery; peripherals (mice, headsets) report
    // their own devices and are left out
    readonly property var device: UPower.displayDevice
    readonly property bool available: !!root.device && root.device.isLaptopBattery && root.device.isPresent

    // UPower reports 0–1 here; anything above 1 is already a percentage
    readonly property int percent: {
        if (!root.available)
            return 0;
        const value = root.device.percentage;
        return Math.max(0, Math.min(100, Math.round(value <= 1 ? value * 100 : value)));
    }

    readonly property int state: root.available ? root.device.state : UPowerDeviceState.Unknown
    readonly property bool charging: root.state === UPowerDeviceState.Charging
    // the words the kernel uses, which the battery page shows
    readonly property string status: {
        switch (root.state) {
        case UPowerDeviceState.Charging:
            return "Charging";
        case UPowerDeviceState.Discharging:
            return "Discharging";
        case UPowerDeviceState.FullyCharged:
            return "Full";
        case UPowerDeviceState.PendingCharge:
            return "Not charging";
        case UPowerDeviceState.Empty:
            return "Empty";
        default:
            return "Unknown";
        }
    }

    // seconds; 0 when UPower can't estimate it yet
    readonly property real timeToEmpty: root.available ? root.device.timeToEmpty : 0
    readonly property real timeToFull: root.available ? root.device.timeToFull : 0

    // the physical battery's model; the display device itself has none
    readonly property string model: {
        const batteries = UPower.devices.values.filter(function(device) {
            return device.isLaptopBattery && device.model.length > 0;
        });
        return batteries.length > 0 ? batteries[0].model : "Battery";
    }

    readonly property string icon: {
        if (!root.available)
            return Icons.batteryUnknown;
        if (root.charging)
            return Icons.batteryCharging;
        if (root.percent >= 90)
            return Icons.battery;
        if (root.percent >= 70)
            return Icons.battery70;
        if (root.percent >= 50)
            return Icons.battery50;
        if (root.percent >= 30)
            return Icons.battery30;
        return root.percent >= 10 ? Icons.battery10 : Icons.batteryEmpty;
    }

    // below this the bar and the control center draw the level in the error color
    readonly property int lowThreshold: 15
    readonly property bool low: root.available && root.percent <= root.lowThreshold
}
