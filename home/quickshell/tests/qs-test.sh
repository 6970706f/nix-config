# shellcheck shell=bash
# See default.nix for usage. Never touches the live session: everything runs under a fresh
# XDG_RUNTIME_DIR, HOME and session bus, with the system bus pointed at nothing (so
# BlueZ and UPower read as unavailable, the same on every run). What would reach the machine
# itself (theme-core, NetworkManager, Hyprland, awww, logind) is replaced by a stand-in.

set -euo pipefail

output=1920x1080
config=$QS_TEST_CONFIG

usage() {
    echo "usage: qs-test [--config DIR] verify | shoot OUTDIR [MODE...] | compare DIR_A DIR_B" >&2
    exit 64
}

# --- environment ----------------------------------------------------------------------------

setup() {
    # short on purpose: sway refuses wayland socket paths that are too long
    work=$(mktemp -d /tmp/qst.XXXXXX)
    mkdir -p "$work"/{run,home,config,cache,state,data} "$work/home/Pictures/Wallpapers"
    chmod 700 "$work/run"

    shell=$work/shell
    cp -rL "$config" "$shell"
    chmod -R u+w "$shell"

    # Host.qml bakes real paths under the home directory in (the theme state file, the
    # settings file); point every one of them at the sandbox's home
    local host realHome=${HOME:?}
    for host in "$shell"/*/Host.qml; do
        sed -i "s#\"$realHome/#\"$work/home/#g" "$host"
        if grep -q "\"$realHome/" "$host"; then
            echo "qs-test: couldn't redirect the paths in $host" >&2
            exit 1
        fi
    done
    themeState=$(grep -o "\"stateFile\":\"[^\"]*\"" "$shell"/*/Host.qml | sed 's/.*:"//; s/"$//')
    settingsFile=$(grep -o 'settingsFile: "[^"]*"' "$shell"/*/Host.qml | sed 's/.*: "//; s/"$//')
    [[ $themeState == "$work"/* && $settingsFile == "$work"/* ]] || { echo "qs-test: unexpected Host paths" >&2; exit 1; }
    mkdir -p "$(dirname "$themeState")" "$(dirname "$settingsFile")"

    # the real theme-core writes the real state file and restyles real apps
    rm -f "$shell/scripts/theme-core"
    cat > "$shell/scripts/theme-core" <<EOF
#!/bin/sh
case "\$1" in
    set) printf '%s\n' "\$2" > "$themeState" ;;
    toggle) [ "\$(cat "$themeState")" = dark ] && echo light > "$themeState" || echo dark > "$themeState" ;;
    get) cat "$themeState" ;;
esac
EOF
    chmod +x "$shell/scripts/theme-core"

    # the shell runs these from scripts/, and its own scripts find them on a PATH fixed at build time
    local tool script
    for tool in "$QS_TEST_FAKES"/bin/*; do
        rm -f "$shell/scripts/${tool##*/}"
        ln -s "$tool" "$shell/scripts/${tool##*/}"
    done
    for script in network-status network-connect monitor-mode wallpaper-apply; do
        sed -i "s#^export PATH=\"#&$QS_TEST_FAKES/bin:#" "$shell/scripts/$script"
        grep -q "^export PATH=\"$QS_TEST_FAKES" "$shell/scripts/$script" || { echo "qs-test: $script would run the real tools" >&2; exit 1; }
    done

    # deterministic wallpapers for the carousel
    local i=0
    for color in "#2e3440" "#5e81ac" "#a3be8c"; do
        i=$((i + 1))
        magick -size 320x180 "xc:$color" "$work/home/Pictures/Wallpapers/wall-$i.png"
    done

    cat > "$work/sway.conf" <<EOF
output HEADLESS-1 resolution $output bg #000000 solid_color
default_border none
xwayland disable
EOF
}

cleanup() {
    if [[ -n ${QS_TEST_KEEP:-} ]]; then
        echo "qs-test: kept $work" >&2
        pkill -KILL -f "$work" 2>/dev/null || true
    elif [[ -n ${work:-} ]]; then
        pkill -KILL -f "$work" 2>/dev/null || true
        rm -rf "$work"
    fi
}

# re-runs this script inside a clean environment with its own session bus
run_isolated() {
    setup
    trap cleanup EXIT
    env -i \
        PATH="$PATH" \
        HOME="$work/home" USER="${USER:-user}" \
        XDG_RUNTIME_DIR="$work/run" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" \
        XDG_STATE_HOME="$work/state" XDG_DATA_HOME="$work/data" XDG_DATA_DIRS="$QS_TEST_DATA" \
        DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/no-system-bus" \
        FONTCONFIG_FILE="$QS_TEST_FONTS" QS_ICON_THEME="$QS_TEST_ICON_THEME" \
        http_proxy=http://127.0.0.1:9 https_proxy=http://127.0.0.1:9 \
        LANG=C.UTF-8 TZ=UTC \
        QS_FAKE_STATE="$work/fake" QS_TEST_NOMASK="${QS_TEST_NOMASK:-}" QS_TEST_SCENES="${QS_TEST_SCENES:-}" \
        work="$work" shell="$shell" themeState="$themeState" settingsFile="$settingsFile" \
        dbus-run-session -- "$0" __inner "$@"
}

start_session() {
    local mode=$1
    printf '%s\n' "$mode" > "$themeState"
    rm -rf "$QS_FAKE_STATE"
    mkdir -p "$QS_FAKE_STATE"
    # the launcher searches only the sandbox home: the default list includes /etc/nixos, whose
    # files would otherwise show up in (and change) the scenes
    printf '{"version": 1, "values": {"launcher.searchDirectories": ["~/Documents", "~/Pictures"]}}\n' > "$settingsFile"

    WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 \
        sway -c "$work/sway.conf" > "$work/sway.log" 2>&1 &
    sway_pid=$!
    for _ in $(seq 100); do
        socket=$(find "$work/run" -maxdepth 1 -name 'wayland-*' ! -name '*.lock' -print -quit)
        [[ -n $socket ]] && break
        sleep 0.1
    done
    [[ -n ${socket:-} ]] || { cat "$work/sway.log" >&2; echo "qs-test: sway didn't start" >&2; exit 1; }
    export WAYLAND_DISPLAY=${socket##*/}
    SWAYSOCK=$(find "$work/run" -maxdepth 1 -name 'sway-ipc.*.sock' -print -quit)
    export SWAYSOCK

    start_shell "$mode"
}

start_shell() {
    local mode=$1

    # no fake clock: libfaketime hangs quickshell, so time-dependent regions are masked instead
    shells=$((${shells:-0} + 1))
    log=$work/qs-$mode-$shells.log
    QT_QPA_PLATFORM=wayland qs -p "$shell" > "$log" 2>&1 &
    qs_pid=$!
    for _ in $(seq 200); do
        grep -q "Configuration Loaded" "$log" && break
        sleep 0.1
    done
    grep -q "Configuration Loaded" "$log" || { cat "$log" >&2; echo "qs-test: shell didn't load" >&2; exit 1; }
    sleep 1
}

stop_shell() {
    kill "$qs_pid" 2>/dev/null || true
    wait "$qs_pid" 2>/dev/null || true
}

stop_session() {
    stop_shell
    kill "$sway_pid" 2>/dev/null || true
    wait "$sway_pid" 2>/dev/null || true
    rm -f "$work"/run/wayland-* "$work/run/quickshell-lock-state"
}

ipc() {
    qs ipc -p "$shell" call "$@" > /dev/null
}

# --- scenes ---------------------------------------------------------------------------------

# regions that change between runs are blacked out ("x0,y0 x1,y1", output pixels at 1920x1080):
# the clocks and the calendar (no fake clock), live CPU/memory/disk/uptime numbers, the
# blinking text cursor and the sandbox's random temp path
masks_for() {
    local clock="887,0 1032,29 1780,0 1832,29"
    case "$1" in
        calendar) echo "$clock" "790,32 1129,484" ;;
        cc-home*) echo "$clock" "1548,64 1780,84" "1516,364 1904,418" ;;
        cc-system*) echo "$clock" "1500,30 1920,600" ;;
        launcher-wall | launcher-clip) echo "$clock" "436,187 1484,225" "1100,588 1480,606" ;;
        launcher-*) echo "$clock" "650,326 1270,364" ;;
        lock) echo "780,320 1140,490" ;;
        *) echo "$clock" ;;
    esac
}

# QS_TEST_SCENES limits shoot to the scenes whose name matches that extended regex
wanted() {
    [[ -z ${QS_TEST_SCENES:-} || $1 =~ ^($QS_TEST_SCENES)$ ]]
}

# waits until two consecutive frames match, then saves the masked frame
capture() {
    wanted "$1" || return 0
    local name=$1 dir=$2 a=$work/a.ppm b=$work/b.ppm same=0
    # pages fill in asynchronously (process output, icons), so wait for 1 s without changes
    sleep 0.5
    # uncompressed: the frames are only compared here, and png takes longer than the wait
    grim -t ppm "$a"
    for _ in $(seq 40); do
        sleep 0.25
        grim -t ppm "$b"
        if cmp -s "$a" "$b"; then
            same=$((same + 1))
            ((same >= 4)) && break
        else
            same=0
            mv "$b" "$a"
        fi
    done
    local args=()
    local region
    while read -r region; do
        [[ -n $region ]] && args+=(-draw "rectangle $region")
    done < <([[ -n ${QS_TEST_NOMASK:-} ]] || masks_for "$name" | tr ' ' '\n' | paste -d' ' - -)
    magick "$a" -fill black "${args[@]}" "$dir/$name.png"
}

scene() {
    local name=$1 dir=$2
    shift 2
    wanted "$name" || return 0
    local call parts
    for call in "$@"; do
        # split on spaces without globbing (queries like 2+3*4)
        read -ra parts <<< "$call"
        ipc "${parts[@]}"
    done
    capture "$name" "$dir"
    ipc shell closePopups
    sleep 0.3
}

pages=(home network bluetooth sound system battery power notifications)

run_scenes() {
    local dir=$1 page
    capture bar "$dir"
    for page in "${pages[@]}"; do
        scene "cc-$page" "$dir" "controlCenter togglePage $page"
    done
    for page in cpu memory disk; do
        scene "cc-system-$page" "$dir" "controlCenter openTab system $page"
    done
    scene calendar "$dir" "calendar toggle"
    scene launcher-apps "$dir" "appLauncher toggle"
    scene launcher-query "$dir" "appLauncher open term"
    scene launcher-calc "$dir" "appLauncher open 2+3*4"
    scene launcher-command "$dir" "appLauncher open >true"
    scene launcher-web "$dir" "appLauncher open ?hello"
    scene launcher-wall "$dir" "appLauncher open wall"
    scene launcher-clip "$dir" "appLauncher open clip"

    ipc settings open
    capture settings "$dir"
    ipc settings close
    sleep 0.3

    notify-send -a Fixture -t 0 -u low "Low priority" "Body text of the first notification"
    notify-send -a Fixture -t 0 "Normal" "Second notification, a little longer to wrap onto a second line"
    notify-send -a Fixture -t 0 -u critical "Critical" "Third"
    capture notification-popups "$dir"
    scene cc-home-notifications "$dir" "controlCenter togglePage home"
    scene cc-notifications-list "$dir" "controlCenter togglePage notifications"

    ipc lock lock
    capture lock "$dir"
}

# --- settings -------------------------------------------------------------------------------

call() {
    qs ipc -p "$shell" call "$@"
}

expect() {
    local what=$1 got=$2 want=$3
    [[ $got == "$want" ]] || { echo "qs-test: settings: $what: got '$got', want '$want'" >&2; exit 1; }
}

# the Settings contract: validation, only differences stored, reset, the file watched,
# and a file it can't trust left alone
verify_settings() {
    local defaultLatitude
    defaultLatitude=$(call settings get weather.latitude)
    expect "default" "$(call settings get launcher.fileIndex.maxDepth)" 4
    expect "out of range" "$(call settings set launcher.fileIndex.maxDepth 99)" "must be at most 16"
    expect "wrong type" "$(call settings set notifications.persistHistory '"yes"')" "expected true or false"
    expect "unknown key" "$(call settings set no.such.key 1)" "unknown setting no.such.key"
    expect "set" "$(call settings set launcher.fileIndex.maxDepth 6)" ""
    expect "get after set" "$(call settings get launcher.fileIndex.maxDepth)" 6
    sleep 0.6
    grep -q '"launcher.fileIndex.maxDepth": 6' "$settingsFile" || { echo "qs-test: settings: not saved" >&2; exit 1; }
    expect "set to default" "$(call settings set launcher.fileIndex.maxDepth 4)" ""
    sleep 0.6
    ! grep -q maxDepth "$settingsFile" || { echo "qs-test: settings: a default was stored" >&2; exit 1; }

    # edited by hand: picked up live; unknown keys survive our writes
    printf '{"version": 1, "values": {"wallpaper.directory": "~/Wallpapers", "future.key": 1}}\n' > "$settingsFile"
    sleep 1
    expect "file watched" "$(call settings get wallpaper.directory)" '"~/Wallpapers"'
    expect "set keeps others" "$(call settings set weather.latitude -20)" ""
    sleep 0.6
    grep -q '"future.key": 1' "$settingsFile" || { echo "qs-test: settings: an unknown key was dropped" >&2; exit 1; }

    # broken by hand: defaults, read-only, the file untouched
    printf '{ not json\n' > "$settingsFile"
    sleep 1
    expect "invalid file" "$(call settings get wallpaper.directory)" '"~/Pictures/Wallpapers"'
    [[ $(call settings set weather.latitude 0) == "settings are read-only"* ]] || { echo "qs-test: settings: wrote over an invalid file" >&2; exit 1; }
    expect "invalid file kept" "$(cat "$settingsFile")" "{ not json"

    # from a newer build (after a rollback): values that still fit are used, nothing is written
    printf '{"version": 99, "values": {"weather.latitude": 10}}\n' > "$settingsFile"
    sleep 1
    expect "newer file read" "$(call settings get weather.latitude)" 10
    [[ $(call settings set weather.latitude 0) == "settings are read-only"* ]] || { echo "qs-test: settings: wrote over a newer file" >&2; exit 1; }

    rm -f "$settingsFile"
    sleep 2.5
    expect "file removed" "$(call settings get weather.latitude)" "$defaultLatitude"
}

# waits up to SECONDS for a command to succeed
eventually() { # WHAT SECONDS COMMAND…
    local what=$1 tries=$(($2 * 5))
    shift 2
    for _ in $(seq "$tries"); do
        "$@" && return 0
        sleep 0.2
    done
    echo "qs-test: $what" >&2
    exit 1
}

monitor_is() { # "WIDTH HEIGHT REFRESH SCALE"
    [[ $(cat "$QS_FAKE_STATE/monitor" 2>/dev/null) == "$1" ]]
}

# a resolution nobody confirms goes back by itself, one that is confirmed stays, and what
# Hyprland refuses is reported. The first half starts the wait; the second one ends it, so the
# rest of verify runs meanwhile
verify_displays_start() {
    eventually "no monitors" 5 has_monitors
    expect "display change" "$(call displays apply HEADLESS-1 1280x720@60 1)" ""
    eventually "the resolution wasn't applied" 3 monitor_is "1280 720 60.00 1"
    displaysStarted=$SECONDS
}

has_monitors() {
    [[ $(call displays list) == *HEADLESS-1* ]]
}

verify_displays_end() {
    ((SECONDS - displaysStarted < 14)) && { monitor_is "1280 720 60.00 1" || { echo "qs-test: the resolution went back too soon" >&2; exit 1; }; }
    eventually "the resolution didn't go back" 17 monitor_is "1920 1080 144.00 1"
    # not `hyprctl reload`, which would drop everything else set in the session
    ! grep -q reload "$QS_FAKE_STATE/calls" || { echo "qs-test: Hyprland was reloaded" >&2; exit 1; }

    call displays apply HEADLESS-1 1600x900@60 1 > /dev/null
    eventually "the resolution wasn't applied" 3 monitor_is "1600 900 60.00 1"
    eventually "no confirmation to answer" 3 is_waiting
    call displays keep
    expect "nothing left to confirm" "$(call displays secondsLeft)" 0
    touch "$QS_FAKE_STATE/refuse"
    call displays apply HEADLESS-1 1024x768@60 1 > /dev/null
    sleep 0.8
    expect "refused change" "$(call displays error)" "error: invalid mode"
    monitor_is "1600 900 60.00 1" || { echo "qs-test: a refused resolution changed the monitor" >&2; exit 1; }
}

is_waiting() {
    (($(call displays secondsLeft) > 0))
}

# the script behind every Wi-Fi connection: what it leaves saved, and where the password goes
verify_network_scripts() {
    local before
    connect() { # SSID PASSWORD
        printf '%s\n' "$2" | NETWORK_IFACE=wlan0 NETWORK_SSID=$1 NETWORK_UUID="" NETWORK_BSSID="" NETWORK_KEY_MGMT=wpa-psk \
            NETWORK_HIDDEN=no NETWORK_AUTOCONNECT=yes "$shell/scripts/network-connect" > /dev/null 2>&1
    }
    saved() { "$shell/scripts/network-status" | grep "^saved"; }

    before=$(saved)
    if connect NET_301_5G wrongpassword; then
        echo "qs-test: connected with a wrong password" >&2
        exit 1
    fi
    expect "profiles after a wrong password" "$(saved)" "$before"
    connect "Cafe (5G)" correct-horse || { echo "qs-test: couldn't connect" >&2; exit 1; }
    grep -q $'\tyes\tCafe (5G)$' <(saved) || { echo "qs-test: the network wasn't saved" >&2; exit 1; }
    ! grep -rq correct-horse "$QS_FAKE_STATE/calls" "$log" || { echo "qs-test: a password was logged" >&2; exit 1; }
    # as nothing had happened, for the scenes after it
    rm -f "$QS_FAKE_STATE/profiles" "$QS_FAKE_STATE/active"
}

# notifications are read only, and do not disturb ends at its time whatever happens meanwhile
verify_notifications() {
    local capabilities until
    capabilities=$(dbus-send --session --print-reply --dest=org.freedesktop.Notifications \
        /org/freedesktop/Notifications org.freedesktop.Notifications.GetCapabilities)
    grep -q '"body"' <<< "$capabilities" || { echo "qs-test: no notification server" >&2; exit 1; }
    ! grep -q '"action' <<< "$capabilities" || { echo "qs-test: the server offers notification actions" >&2; exit 1; }

    call notifications silence 1
    until=$(call notifications silencedUntil)
    ((until > $(date +%s%3N) + 3500000)) || { echo "qs-test: do not disturb ends too soon: $until" >&2; exit 1; }
    sleep 0.6
    stop_shell
    start_shell dark
    expect "do not disturb after a restart" "$(call notifications silencedUntil)" "$until"
    # and one that ended while the shell was off
    sleep 0.6
    stop_shell
    find "$work/state" -name notifications.json -exec sed -i "s/\"doNotDisturbUntil\":[0-9]*/\"doNotDisturbUntil\":1000/" {} +
    start_shell dark
    expect "do not disturb that ran out" "$(call notifications isSilenced)" false
}

# a monitor plugged in and out: the new screen gets its bar and popups (registered with
# core/Screens), IPC still finds a surface, and removing it leaves no dangling one
verify_screens() {
    local page
    swaymsg -q create_output
    sleep 1.5
    (( $(swaymsg -t get_outputs | grep -c '"name": "HEADLESS-') == 2 )) || { echo "qs-test: no second output" >&2; exit 1; }
    for page in home network; do
        ipc controlCenter togglePage "$page"
        sleep 0.2
    done
    ipc shell closePopups
    ipc appLauncher toggle
    sleep 0.2
    ipc shell closePopups
    ipc calendar toggle
    sleep 0.2
    ipc shell closePopups
    swaymsg -q output HEADLESS-2 unplug
    sleep 1
    ipc appLauncher toggle
    sleep 0.2
    ipc shell closePopups
    ipc controlCenter toggle
    sleep 0.2
    ipc shell closePopups
    # one shell, however many screens
    (( $(qs list -p "$shell" 2>/dev/null | grep -c "^Instance") == 1 )) || { echo "qs-test: expected exactly one shell instance" >&2; exit 1; }
}

# --- commands -------------------------------------------------------------------------------

inner() {
    local command=$1
    shift
    case "$command" in
        verify)
            start_session dark
            verify_displays_start
            verify_network_scripts
            local page
            for page in "${pages[@]}"; do
                ipc controlCenter togglePage "$page"
                sleep 0.2
            done
            for page in cpu memory disk; do
                ipc controlCenter openTab system "$page"
                sleep 0.3
            done
            ipc shell closePopups
            ipc calendar toggle
            sleep 0.2
            for query in "" term 2+3 ">true" "?x" /x res wall clip; do
                ipc appLauncher open "$query"
                sleep 0.3
            done
            ipc shell closePopups
            ipc controlCenter toggle
            ipc controlCenter toggle
            notify-send -a Fixture "Verify" "Body"
            ipc notifications toggle
            ipc notifications markAllRead
            ipc notifications toggleDoNotDisturb
            ipc notifications toggleDoNotDisturb
            ipc notifications toggle
            ipc recording setActive true
            ipc recording setActive false
            ipc theme set light
            sleep 0.5
            [[ $(qs ipc -p "$shell" call theme get) == light ]] || { echo "qs-test: theme IPC didn't switch" >&2; exit 1; }
            verify_settings
            verify_screens
            verify_displays_end
            ipc settings open
            sleep 0.5
            ipc settings close
            ipc lock lock
            sleep 0.5
            [[ $(qs ipc -p "$shell" call lock isLocked) == true ]] || { echo "qs-test: lock isn't confirmed" >&2; exit 1; }
            stop_session
            local problems
            problems=$(grep -h -E "ReferenceError|TypeError|is not a type|is not defined|Cannot assign|Unable to assign|Cannot read property|Type error|module .* is not installed|Failed to load" "$work"/qs-*.log || true)
            if [[ -n $problems ]]; then
                echo "$problems" >&2
                echo "qs-test: QML errors (full logs in $work/qs-*.log with QS_TEST_KEEP=1)" >&2
                exit 1
            fi
            echo "qs-test: ok"
            ;;
        shoot)
            local out=$1
            shift
            local modes=("$@")
            ((${#modes[@]})) || modes=(dark light)
            local mode
            for mode in "${modes[@]}"; do
                mkdir -p "$out/$mode"
                start_session "$mode"
                run_scenes "$out/$mode"
                cp "$log" "$out/$mode/qs.log"
                stop_session
            done
            echo "qs-test: $(find "$out" -name '*.png' | wc -l) shots in $out"
            ;;
        *) usage ;;
    esac
}

compare() {
    local a=$1 b=$2 failed=0 file rel ae
    mkdir -p "$b/diff"
    while IFS= read -r file; do
        rel=${file#"$a"/}
        if [[ ! -f $b/$rel ]]; then
            printf '%-40s missing\n' "$rel"
            failed=1
            continue
        fi
        ae=$(magick compare -metric AE "$file" "$b/$rel" "$b/diff/${rel//\//_}" 2>&1 >/dev/null || true)
        ae=${ae%% *}
        if [[ $ae == 0 ]]; then
            rm -f "$b/diff/${rel//\//_}"
        else
            printf '%-40s %s px differ\n' "$rel" "$ae"
            failed=1
        fi
    done < <(find "$a" -name '*.png' ! -path '*/diff/*' | sort)
    if ((failed)); then
        echo "qs-test: differences found (diff images in $b/diff)"
        exit 1
    fi
    echo "qs-test: identical"
}

if [[ ${1:-} == __inner ]]; then
    shift
    inner "$@"
    exit
fi

if [[ ${1:-} == --config ]]; then
    config=$(realpath "$2")
    shift 2
fi

case "${1:-}" in
    verify) run_isolated verify ;;
    shoot)
        [[ $# -ge 2 ]] || usage
        out=$(realpath -m "$2")
        shift 2
        run_isolated shoot "$out" "$@"
        ;;
    compare)
        [[ $# -eq 3 ]] || usage
        compare "$(realpath "$2")" "$(realpath "$3")"
        ;;
    *) usage ;;
esac
