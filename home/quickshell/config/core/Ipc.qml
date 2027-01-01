import Quickshell
import Quickshell.Io
import QtQuick
import qs.config
import qs.services
import qs.style

// Every IPC target the shell answers (`qs ipc call <target> <function> [args]`), in one place.
// Handlers only translate the call; the behaviour lives in the services and surfaces.
// Callers: Hyprland binds (appLauncher), hypridle's lock_cmd (lock), record.sh (recording),
// home/quickshell/tests (all of them).
Scope {
    id: root

    // the lock is a Scope in shell.qml rather than a singleton, since it owns its surfaces
    required property var lockScreen

    function toggleOnFocused(kind, argument) {
        const surface = Screens.focused(kind);
        if (surface)
            Popups.toggle(surface, argument);
    }

    IpcHandler {
        target: "appLauncher"

        function toggle(): void {
            root.toggleOnFocused("launcher");
        }

        // opens with a query typed in, e.g. ">", "?"; "wall" and "clip" open their surfaces
        function open(query: string): void {
            const launcher = Screens.focused("launcher");
            if (!launcher)
                return;
            Popups.closeActive(launcher);
            launcher.openWithQuery(query);
        }

        // what the focused monitor's launcher has typed and lists, one "group|type|name" a line
        function query(): string {
            const launcher = Screens.focused("launcher");
            return launcher && launcher.open ? launcher.searchQuery : "";
        }

        function results(): string {
            const launcher = Screens.focused("launcher");
            if (!launcher || !launcher.open)
                return "";
            return launcher.results.map(function(item) {
                return [item.group || "", item.type, item.name].join("|");
            }).join("\n");
        }
    }

    IpcHandler {
        target: "controlCenter"

        function toggle(): void {
            root.toggleOnFocused("controlCenter", "home");
        }

        // home, network, sound, bluetooth, system, battery; notifications are on home, and
        // power is the dialog
        function togglePage(page: string): void {
            root.toggleOnFocused("controlCenter", page);
        }

        // opens a page on one of its tabs, e.g. `openTab system disk`, or with a drawer open:
        // `openTab home network` (network, silence, display, sound), `openTab network SSID`
        function openTab(page: string, tab: string): void {
            const center = Screens.focused("controlCenter");
            if (!center)
                return;
            Popups.closeActive(center);
            center.openPage(page, tab);
        }
    }

    IpcHandler {
        target: "calendar"

        function toggle(): void {
            root.toggleOnFocused("calendar");
        }
    }

    // the notch of the focused monitor (modules/notch); by hand it opens under the pointer
    IpcHandler {
        target: "notch"

        // tab: panel, notifications or media (panel while there is no player)
        function toggle(tab: string): void {
            const open = Notch.openOn === Screens.focusedName && Notch.tab === tab;
            if (open)
                Notch.close();
            else
                this.open(tab);
        }

        function open(tab: string): void {
            Popups.closeActive();
            Notch.open(Screens.focusedName, tab);
        }

        function close(): void {
            Notch.close();
        }

        // what the focused monitor's notch shows: idle, notice, level, toast, open or hidden
        function state(): string {
            const notch = Screens.focused("notch");
            return notch && notch.visible ? notch.mode : "hidden";
        }

        // the volume, as the volume keys show it
        function showVolume(): void {
            Notch.showVolume();
        }
    }

    // the player the notch shows (services/Media)
    IpcHandler {
        target: "media"

        function toggle(): void {
            Media.toggle();
        }

        function next(): void {
            Media.next();
        }

        function previous(): void {
            Media.previous();
        }
    }

    // the wallpaper carousel (modules/wallpaper)
    IpcHandler {
        target: "wallpaper"

        function toggle(): void {
            if (Windows.wallpaperOpen)
                Windows.wallpaperOpen = false;
            else
                Windows.openWallpaper();
        }

        function next(): void {
            Windows.wallpaperStep(1);
        }

        function previous(): void {
            Windows.wallpaperStep(-1);
        }

        // the one in the middle; the carousel closes once it's on
        function apply(): void {
            Windows.wallpaperApply();
        }

        // the name of the one in the middle; nothing while it's closed
        function selected(): string {
            const item = Windows.wallpaperOpen ? Wallpapers.items[Windows.wallpaperIndex] : null;
            return item ? item.name : "";
        }
    }

    // what was copied before (modules/clipboard)
    IpcHandler {
        target: "clipboard"

        function toggle(): void {
            if (Windows.clipboardOpen)
                Windows.clipboardOpen = false;
            else
                Windows.openClipboard();
        }

        function isOpen(): bool {
            return Windows.clipboardOpen;
        }
    }

    IpcHandler {
        target: "power"

        // the dialog that asks first; it never runs anything by itself
        function toggle(): void {
            Windows.togglePower();
        }

        // action: shutdown, reboot, suspend, hibernate or logout
        function open(action: string): void {
            Windows.openPower(action);
        }

        function close(): void {
            Windows.closePower();
        }

        // the answer Enter would give now: cancel, accept or nothing
        function focused(): string {
            return Windows.powerOpen ? Windows.powerFocus : "";
        }
    }

    IpcHandler {
        target: "shell"

        function closePopups(): void {
            Popups.closeActive();
        }
    }

    IpcHandler {
        target: "notifications"

        // the notch, on its notifications
        function toggle(): void {
            if (Notch.openOn === Screens.focusedName && Notch.tab === "notifications") {
                Notch.close();
                return;
            }
            Popups.closeActive();
            Notch.open(Screens.focusedName, "notifications");
        }

        function clearAll(): void {
            NotificationService.clearAll();
        }

        function markAllRead(): void {
            NotificationService.markAllRead();
        }

        function toggleDoNotDisturb(): void {
            NotificationService.doNotDisturb = !NotificationService.doNotDisturb;
        }

        // do not disturb for some hours; 0 is until turned off
        function silence(hours: real): void {
            NotificationService.silenceFor(hours);
        }

        // when it ends by itself, in ms since the epoch; 0 when it doesn't
        function silencedUntil(): string {
            // text, because a real this long comes out in exponent notation
            return String(NotificationService.doNotDisturb ? NotificationService.doNotDisturbUntil : 0);
        }

        function isSilenced(): bool {
            return NotificationService.doNotDisturb;
        }
    }

    IpcHandler {
        target: "theme"

        function toggle(): void {
            Theme.toggle();
        }

        function set(mode: string): void {
            Theme.setMode(mode);
        }

        function get(): string {
            return Theme.mode;
        }
    }

    // runtime preferences (config/Settings); values travel as JSON text
    IpcHandler {
        target: "settings"

        // the effective value, e.g. `get recording.encoder` -> "h264_vaapi" (with quotes)
        function get(key: string): string {
            const value = Settings.values[key];
            return value === undefined ? "" : JSON.stringify(value);
        }

        // "" when applied, otherwise why not, e.g. `set weather.latitude -25.5`
        function set(key: string, json: string): string {
            let value;
            try {
                value = JSON.parse(json);
            } catch (error) {
                return "not JSON: " + json;
            }
            return Settings.set(key, value);
        }

        function reset(key: string): string {
            return Settings.reset(key);
        }

        // every effective value, as one JSON object
        function list(): string {
            return JSON.stringify(Settings.values, null, 2);
        }

        // why the file is read-only or which stored values were ignored; empty when fine
        function problems(): string {
            return Settings.problems.join("\n");
        }

        // the settings app (modules/settings)
        function open(): void {
            Windows.openSettings("");
        }

        // page: network, sound, notifications, appearance, displays or a group of settings
        // ("launcher", "weather"…). "" when it opened, otherwise the pages there are
        function openPage(page: string): string {
            const pages = Windows.settingsPages.map(function(candidate) { return candidate.key; });
            if (pages.indexOf(page) < 0)
                return "no such page; one of: " + pages.join(" ");
            Windows.openSettings(page);
            return "";
        }

        function close(): void {
            Windows.settingsOpen = false;
        }
    }

    // the monitors, for this session (services/Displays)
    IpcHandler {
        target: "displays"

        // every monitor with its modes, as JSON
        function list(): string {
            return JSON.stringify(Displays.monitors, null, 2);
        }

        // mode is WIDTHxHEIGHT or WIDTHxHEIGHT@REFRESH. "" when it was sent, otherwise why not;
        // without `keep` it goes back after 15 s
        function apply(output: string, mode: string, scale: real): string {
            const match = mode.match(/^(\d+)x(\d+)(?:@([\d.]+))?$/);
            if (!match)
                return "expected WIDTHxHEIGHT@REFRESH";
            const next = { width: Number(match[1]), height: Number(match[2]), scale: scale };
            if (match[3])
                next.refresh = Number(match[3]);
            return Displays.apply(output, next);
        }

        function keep(): void {
            Displays.keep();
        }

        function revert(): void {
            Displays.revert();
        }

        // until the change goes back; 0 when there's nothing to confirm
        function secondsLeft(): int {
            return Displays.pending ? Displays.secondsLeft : 0;
        }

        // why the last change failed; empty when it didn't
        function error(): string {
            return Displays.error;
        }
    }

    IpcHandler {
        target: "recording"

        // record.sh reports start and stop
        function setActive(active: bool): void {
            RecordingStatus.active = active;
        }
    }

    IpcHandler {
        target: "lock"

        function lock(): void {
            root.lockScreen.lock();
        }

        // true only once the compositor confirms every output is covered, so lock_cmd
        // can tell a lock that never happened from one that did
        function isLocked(): bool {
            return root.lockScreen.secure;
        }

        // idle, awake, typing, typing capslock, checking, failed, or the session action it asks
        // about; empty when it isn't locked. Nothing here unlocks
        function state(): string {
            return root.lockScreen.phase;
        }

        // lock_cmd gave up waiting for the confirmation and is about to start hyprlock
        function abandon(): void {
            root.lockScreen.abandon();
        }
    }
}
