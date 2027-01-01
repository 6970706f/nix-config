# shellcheck shell=bash
# See default.nix for usage. Never touches the live session: everything runs under a fresh
# XDG_RUNTIME_DIR, HOME and session bus, with the system bus pointed at nothing (so
# BlueZ and UPower read as unavailable, the same on every run). What would reach the machine
# itself (theme-core, NetworkManager, Hyprland, awww, logind) is replaced by a stand-in.

set -euo pipefail

output=1920x1080
config=$QS_TEST_CONFIG

usage() {
    echo "usage: qs-test [--config DIR] verify [PART...] | shoot OUTDIR [MODE...] | compare DIR_A DIR_B" >&2
    echo "parts: ${parts[*]}" >&2
    exit 64
}

# what verify checks; each part starts from a fresh session, so they run at the same time and
# none sees what another left behind
parts=(surfaces launcher wallpaper thumbnails clipboard settings displays notifications notch media lock screens)

# --- environment ----------------------------------------------------------------------------

password="open sesame" # what unlocks inside the sandbox

setup() {
    # short on purpose: sway refuses wayland socket paths that are too long
    work=$(mktemp -d /tmp/qst.XXXXXX)
    mkdir -p "$work"/{run,home,config,cache,state,data/applications} "$work/home/Pictures/Wallpapers"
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

    # the lock asks a script about the password, never the real account
    local lockScreen=$shell/modules/lock/LockScreen.qml
    mkdir -p "$work/pam"
    sed -i "s#^\( *\)config: \"quickshell\"\$#&\n\1configDirectory: \"$work/pam\"#" "$lockScreen"
    grep -q "configDirectory: \"$work/pam\"" "$lockScreen" || { echo "qs-test: the lock would ask the real account" >&2; exit 1; }
    cat > "$work/pam/quickshell" <<EOF
auth sufficient $QS_TEST_PAM/pam_exec.so quiet expose_authtok $work/pam/check
auth required $QS_TEST_PAM/pam_deny.so
account required $QS_TEST_PAM/pam_permit.so
EOF
    cat > "$work/pam/check" <<EOF
#!$BASH
$(command -v sleep) 0.8
IFS= read -r -d '' password
[[ \$password == "$password" ]]
EOF
    chmod +x "$work/pam/check"

    # a PipeWire of its own, with virtual devices only
    mkdir -p "$work"/config/pipewire/pipewire.conf.d "$work"/config/wireplumber/wireplumber.conf.d
    cp "$QS_TEST_AUDIO/pipewire.conf" "$work/config/pipewire/pipewire.conf.d/test.conf"
    cp "$QS_TEST_AUDIO/wireplumber.conf" "$work/config/wireplumber/wireplumber.conf.d/test.conf"

    # deterministic wallpapers for the carousel
    local i=0
    for color in "#2e3440" "#5e81ac" "#a3be8c"; do
        i=$((i + 1))
        magick -size 320x180 "xc:$color" "$work/home/Pictures/Wallpapers/wall-$i.png"
    done

    # something for the launcher to find
    mkdir -p "$work/home/Documents/projects/shell"
    touch "$work"/home/Documents/{budget.ods,notes.md} "$work"/home/Documents/projects/shell/{shell.qml,README.md,shell-plan.pdf}

    # gray, so the surfaces in both themes stand out and any color in a shot is the shell's
    magick -size "$output" "gradient:#b8b8b8-#4a4a4a" "$work/background.png"

    cat > "$work/sway.conf" <<EOF
output HEADLESS-1 resolution $output bg $work/background.png fill
default_border none
xwayland disable
# as Hyprland's rule places it
for_window [title="^Shell settings$"] floating enable, resize set 1120 760, move absolute position 400 px 160 px
EOF
}

cleanup() {
    [[ -n ${work:-} ]] || return 0
    # everything started inside, also when a check failed halfway: found by the runtime directory
    # it was given, since not all of it has the sandbox's path on its command line
    local file pid
    while read -r file; do
        pid=${file#/proc/}
        kill -KILL "${pid%/environ}" 2>/dev/null || true
    done < <(grep -lsaF "XDG_RUNTIME_DIR=$work/run" /proc/[0-9]*/environ)
    if [[ -n ${QS_TEST_KEEP:-} ]]; then
        echo "qs-test: kept $work" >&2
    else
        rm -rf "$work"
    fi
}

# re-runs this script inside a clean environment with its own session bus
run_isolated() {
    setup
    trap cleanup EXIT
    env -i \
        PATH="$QS_TEST_FAKES/bin:$PATH" \
        HOME="$work/home" USER="${USER:-user}" \
        XDG_RUNTIME_DIR="$work/run" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" \
        XDG_STATE_HOME="$work/state" XDG_DATA_HOME="$work/data" XDG_DATA_DIRS="$QS_TEST_DATA" \
        DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/no-system-bus" \
        FONTCONFIG_FILE="$QS_TEST_FONTS" QS_ICON_THEME="$QS_TEST_ICON_THEME" \
        http_proxy=http://127.0.0.1:9 https_proxy=http://127.0.0.1:9 \
        LANG=C.UTF-8 TZ=UTC PIPEWIRE_DEBUG=0 WIREPLUMBER_DEBUG=0 \
        QS_TEST_EDITOR="$QS_TEST_EDITOR" QS_TEST_FILE_MANAGER="$QS_TEST_FILE_MANAGER" \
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
    cat > "$settingsFile" <<EOF
{"version": 1, "values": {
  "launcher.searchDirectories": ["~/Documents", "~/Pictures"]
}}
EOF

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

    # a keyboard that stays connected, as on a real machine: those of press() go away with each
    # call, and the focus with them
    wtype -s 3600000 &
    keyboard_pid=$!
    # and a mouse, out of the way of everything
    rm -f "$work/pointer"
    mkfifo "$work/pointer"
    exec 9<> "$work/pointer"
    qs-test-pointer "${output%x*}" "${output#*x}" < "$work/pointer" &
    pointer_pid=$!
    point 0 540

    start_audio
    start_clipboard
    start_shell "$mode"
}

# what was copied before the shell started, the last one first in the list; the history is
# cliphist's own, in the sandbox's cache
start_clipboard() {
    local text
    rm -rf "$work/cache/cliphist"
    magick -size 320x180 "gradient:#5e81ac-#a3be8c" png:- | "$shell/scripts/cliphist" store
    for text in "nix flake check" "https://quickshell.outfoxxed.me/docs" $'A note\nof two lines' "Lexend"; do
        printf '%s' "$text" | "$shell/scripts/cliphist" store
    done
}

# the default devices and levels are the ones of the prototype the design comes from
start_audio() {
    local application
    pipewire > "$work/pipewire.log" 2>&1 &
    audio_pids=($!)
    for _ in $(seq 50); do
        [[ -S $work/run/pipewire-0 ]] && break
        sleep 0.1
    done
    wireplumber > "$work/wireplumber.log" 2>&1 &
    audio_pids+=($!)
    for _ in $(seq 50); do
        wpctl inspect @DEFAULT_AUDIO_SINK@ > /dev/null 2>&1 && break
        sleep 0.1
    done
    for application in Firefox Music; do
        pw-cat --playback --raw -P "{ application.name = $application }" - < /dev/zero > /dev/null 2>&1 &
        audio_pids+=($!)
    done
    sleep 0.3
    set_level headset 62%
    set_level speakers 45%
    set_level hdmi 80%
    set_level microphone 78%
    set_level Music 70%
    wpctl set-default "$(audio_id headset)"
    wpctl set-default "$(audio_id microphone)"
}

# the PipeWire id of a device or, by its application's name, of a stream
audio_id() {
    wpctl status --name | sed -nE "s/^[^0-9]*([0-9]+)\. $1( .*|\$)/\1/p" | head -n 1
}

set_level() { # NAME LEVEL
    wpctl set-volume "$(audio_id "$1")" "$2"
}

# a media player (player.py) on the session's bus, which does what player() tells it
start_player() { # NAME
    mkfifo "$work/player-$1"
    qs-test-player "$1" <> "$work/player-$1" > "$work/player-$1.log" 2>&1 &
    for _ in $(seq 50); do
        grep -q "^ready$" "$work/player-$1.log" && return 0
        sleep 0.1
    done
    cat "$work/player-$1.log" >&2
    echo "qs-test: the player $1 didn't start" >&2
    exit 1
}

player() { # NAME COMMAND…
    echo "${*:2}" 1<> "$work/player-$1" # opened both ways, or it would wait for a player that is gone
    sleep 0.3
}

start_shell() {
    local mode=$1

    # no fake clock: libfaketime hangs quickshell, so time-dependent regions are masked instead
    shells=$((${shells:-0} + 1))
    log=$work/qs-$mode-$shells.log
    : > "$log"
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
    kill "$keyboard_pid" "$pointer_pid" 2>/dev/null || true
    wait "$keyboard_pid" "$pointer_pid" 2>/dev/null || true
    kill "${audio_pids[@]}" 2>/dev/null || true
    wait "${audio_pids[@]}" 2>/dev/null || true
    kill "$sway_pid" 2>/dev/null || true
    wait "$sway_pid" 2>/dev/null || true
    rm -f "$work"/run/pipewire-* "$work"/run/wayland-* "$work/run/quickshell-lock-state"
}

ipc() {
    qs ipc -p "$shell" call "$@" > /dev/null
}

# --- scenes ---------------------------------------------------------------------------------

# regions that change between runs are blacked out ("x0,y0 x1,y1", output pixels at 1920x1080):
# the clocks and the calendar (no fake clock), live CPU/memory/disk/uptime numbers, blinking
# text cursors and the icon that turns while networks are searched
masks_for() {
    local clock="930,4 990,30 1800,4 1904,30"
    case "$1" in
        calendar) echo "$clock" "600,42 1320,600" ;;
        cc-home* | cc-drawer-*) echo "$clock" "1530,42 1760,108" ;;
        cc-network-password) echo "$clock" "1811,167 1835,191" "1590,382 1600,406" ;;
        cc-network-hidden) echo "$clock" "1811,167 1835,191" "1590,586 1600,612" ;;
        cc-network*) echo "$clock" "1811,167 1835,191" ;;
        settings-network) echo "$clock" "1390,307 1420,337" ;;
        cc-system*) echo "$clock" "1520,34 1920,1080" ;;
        clipboard) echo "$clock" "518,236 526,276" ;; # the cursor
        launcher*) echo "$clock" "664,230 1290,280" ;;
        notch-panel | notch-notifications) echo "$clock" "570,0 1350,190" ;;
        media-rest*) echo "$clock" "1006,8 1025,26" ;; # the bars
        media-playing) echo "$clock" "728,128 1318,152" ;; # the progress
        lock-password) echo "780,310 1140,500" "1034,570 1048,606" ;;
        lock-failed) echo "780,310 1140,500" "838,570 850,606" ;;
        lock) echo "780,310 1140,500" ;;
        *) echo "$clock" ;;
    esac
}

# QS_TEST_SCENES limits shoot to the scenes whose name matches that extended regex
wanted() {
    [[ -z ${QS_TEST_SCENES:-} || $1 =~ ^($QS_TEST_SCENES)$ ]]
}

# waits until nothing moves, then saves the masked frame
capture() {
    wanted "$1" || return 0
    local name=$1 dir=$2 a=$work/a.ppm b=$work/b.ppm c=$work/c.ppm same=0
    rm -f "$c"
    # pages fill in asynchronously (process output, icons), so wait for 1 s without changes
    sleep 0.5
    # uncompressed: the frames are only compared here, and png takes longer than the wait
    grim -t ppm "$a"
    for _ in $(seq 40); do
        sleep 0.25
        grim -t ppm "$b"
        # or one of the last two: a blinking text cursor never settles
        if cmp -s "$a" "$b" || cmp -s "$c" "$b"; then
            same=$((same + 1))
            ((same >= 4)) && break
        else
            same=0
            mv "$a" "$c"
            mv "$b" "$a"
        fi
    done
    save "$a" "$name" "$dir"
}

# writes a frame with its changing regions masked
save() {
    local frame=$1 name=$2 dir=$3 args=() region
    while read -r region; do
        [[ -n $region ]] && args+=(-draw "rectangle $region")
    done < <([[ -n ${QS_TEST_NOMASK:-} ]] || masks_for "$name" | tr ' ' '\n' | paste -d' ' - -)
    magick "$frame" -fill black "${args[@]}" "$dir/$name.png"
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

# for what doesn't stay on screen: one frame, once the opening has finished
snapshot() {
    local name=$1 dir=$2 parts
    wanted "$name" || return 0
    read -ra parts <<< "$3"
    ipc "${parts[@]}"
    sleep 0.5
    grim -t ppm "$work/snapshot.ppm"
    save "$work/snapshot.ppm" "$name" "$dir"
}

pages=(home network bluetooth sound system battery power notifications)

# each of these starts from a fresh session, so they run at the same time
scene_groups=(panels launcher settings notch media)

scenes_panels() {
    local dir=$1 page
    capture bar "$dir"
    for page in home network bluetooth sound system battery; do
        scene "cc-$page" "$dir" "controlCenter togglePage $page"
    done
    for page in network silence display sound; do
        scene "cc-drawer-$page" "$dir" "controlCenter openTab home $page"
    done
    ipc controlCenter openTab network "Home 5G"
    capture cc-network-connected "$dir"
    ipc shell closePopups
    scene cc-network-password "$dir" "controlCenter openTab network VIVO-7F2A"
    scene cc-network-hidden "$dir" "controlCenter openTab network +"
    ipc power open shutdown
    capture power "$dir"
    ipc power close
    ipc displays apply HEADLESS-1 1280x720@60 1
    snapshot displays-confirm "$dir" "shell closePopups"
    ipc displays revert
    sleep 3
    for page in cpu memory disk; do
        scene "cc-system-$page" "$dir" "controlCenter openTab system $page"
    done
    scene calendar "$dir" "calendar toggle"
}

scenes_launcher() {
    local dir=$1
    scene launcher "$dir" "appLauncher toggle"
    ipc appLauncher open " "
    capture launcher-apps "$dir"
    scene launcher-files "$dir" "appLauncher open /shell"
    scene launcher-folder "$dir" "appLauncher open /Documents/projects/shell/"
    ipc appLauncher open ">sudo ls"
    press -k Return
    capture launcher-confirm "$dir"
    ipc shell closePopups
    scene launcher-query "$dir" "appLauncher open term"
    scene launcher-calc "$dir" "appLauncher open 2+3*4"
    scene launcher-command "$dir" "appLauncher open >true"
    scene launcher-web "$dir" "appLauncher open ?hello"
    scene launcher-wall "$dir" "appLauncher open wallp"
    ipc wallpaper toggle
    sleep 0.6
    ipc wallpaper next
    capture wallpaper "$dir"
    ipc wallpaper toggle
    ipc clipboard toggle
    sleep 0.4
    capture clipboard "$dir"
    ipc clipboard toggle
}

scenes_settings() {
    local dir=$1 page
    for page in network sound notifications appearance displays launcher; do
        wanted "settings-$page" || continue
        ipc settings openPage "$page"
        sleep 0.5
        capture "settings-$page" "$dir"
        ipc settings close
    done
    if wanted settings-choices; then
        ipc settings openPage displays
        sleep 0.8
        press -k Tab
        press -k Return
        press -k Down
        press -k Down
        capture settings-choices "$dir"
        press -k Return
        capture settings-changed "$dir"
        ipc settings close
    fi
}

scenes_notch() {
    local dir=$1
    sleep 0.3

    # the notch: open on each tab, a level, a notice and a notification. Notices only stay a
    # moment, so these two are shot at once instead of waiting for the picture to settle
    scene notch-panel "$dir" "notch open panel"
    snapshot notch-level "$dir" "notch showVolume"
    snapshot notch-notice "$dir" "notifications toggleDoNotDisturb"
    ipc notifications toggleDoNotDisturb
    sleep 2.6

    notify-send -a Fixture -t 0 -u low "Low priority" "Body text of the first notification"
    notify-send -a Fixture -t 0 "Normal" "Second notification, a little longer to wrap onto a second line"
    notify-send -a Fixture -t 0 -u critical "Critical" "Third"
    capture notch-toast "$dir"
    scene notch-notifications "$dir" "notch open notifications"
    ipc settings set notifications.position '"corner"'
    capture notification-popups "$dir"
    ipc settings set notifications.position '"notch"'
    scene cc-home-notifications "$dir" "controlCenter togglePage home"

    ipc lock lock
    capture lock "$dir"
    # too long for the field, so the oldest marks fade out at its left edge
    wtype "a rather long password"
    capture lock-password "$dir"
    if wanted lock-failed; then
        press -k Return
        sleep 1
        snapshot lock-failed "$dir" "lock state"
    fi
    if wanted lock-power; then
        point 960 500
        click 1020 980
        capture lock-power "$dir"
    fi
}

scenes_media() {
    local dir=$1 cover=$work/cover.png
    magick -size 320x180 "gradient:#e4572e-#17bebb" "$cover"
    song() { # what differs from the usual one, as JSON fields
        player fixture track "{\"title\": \"Fixture song\", \"artist\": \"Fixture artist\", \"position\": 83, $1}"
    }

    start_player fixture
    song "\"art\": \"file://$cover\", \"length\": 253"
    player fixture play
    sleep 1
    snapshot media-rest "$dir" "shell closePopups"
    snapshot media-playing "$dir" "notch open media"
    ipc notch close
    # what waits takes the place of the bars
    notify-send -a Fixture -t 500 "Unread" "Body"
    sleep 1.5
    snapshot media-rest-unread "$dir" "shell closePopups"
    ipc notifications toggleDoNotDisturb
    sleep 2.6
    snapshot media-rest-silenced "$dir" "shell closePopups"
    ipc notifications toggleDoNotDisturb
    ipc notifications clearAll

    # paused, so the position holds still
    player fixture pause
    song "\"art\": \"file://$cover\", \"length\": 253"
    scene media-paused "$dir" "notch open media"
    song "\"length\": 253"
    scene media-no-cover "$dir" "notch open media"
    song "\"art\": \"file://$cover\""
    scene media-no-length "$dir" "notch open media"
    song "\"art\": \"file://$cover\", \"length\": 4000, \"title\": \"A title so long that it has to end before it gets to the buttons on the other side of the notch\", \"artist\": \"An artist with a name that is just as long, featuring another one whose name doesn't fit either\""
    player fixture can '{"GoNext": false, "GoPrevious": false, "Seek": false}'
    scene media-long "$dir" "notch open media"
    ipc notch open media
    player fixture quit
    capture media-closed "$dir"
    ipc notch close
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
# every surface opens
verify_surfaces() {
    local page query
    for page in "${pages[@]}"; do
        ipc controlCenter togglePage "$page"
        sleep 0.2
    done
    for page in cpu memory disk; do
        ipc controlCenter openTab system "$page"
        sleep 0.3
    done
    for page in network silence display sound; do
        ipc controlCenter openTab home "$page"
        sleep 0.2
    done
    ipc shell closePopups
    # the dialog asks; nothing runs until it's answered
    for page in shutdown hibernate logout; do
        ipc power open "$page"
        sleep 0.3
        expect "the answer focused for $page" "$(call power focused)" cancel
        ipc power close
        sleep 0.1
    done
    ipc power close
    ! grep -q "systemctl" "$QS_FAKE_STATE/calls" 2>/dev/null || { echo "qs-test: the power dialog ran something by itself" >&2; exit 1; }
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
    expect "theme" "$(call theme get)" light
    ipc settings open
    sleep 0.5
    ipc settings close
    ipc lock lock
    sleep 0.5
    expect "locked" "$(call lock isLocked)" true
}

press() { # as wtype takes them
    wtype -s 100 "$@"
    sleep 0.3
}

contains() { # WHAT TEXT WANTED
    [[ $2 == *"$3"* ]] || { printf 'qs-test: %s: %s isn'"'"'t in:\n%s\n' "$1" "$3" "$2" >&2; exit 1; }
}

called() { # WHAT CALL: the last thing that was run
    expect "$1" "$(tail -n 1 "$QS_FAKE_STATE/calls" 2>/dev/null)" "$2"
}

opened() { # WHAT CALL: the last thing that was run, and outside the shell's service
    called "$1" "$2"
    expect "$1, apart from the shell" "$(tail -n 1 "$QS_FAKE_STATE/apart" 2>/dev/null)" "$2"
}

# typed on a virtual keyboard, so the focus and the keys are tested too
verify_launcher() {
    local documents=$work/home/Documents
    launcher() { ipc appLauncher open "$1"; sleep 0.4; call appLauncher results; }

    ipc appLauncher toggle
    sleep 0.6
    expect "nothing typed" "$(call appLauncher results)" ""
    press -k Down
    contains "every application" "$(call appLauncher results)" "Apps|app|Calculator"
    press -k Escape
    press -k Escape
    expect "after Escape" "$(call appLauncher results)" ""

    # searches leave no rows behind: the list looks the same after a few of them
    applications() { # FILE: the list, without the field and its cursor
        ipc appLauncher toggle
        sleep 0.4
        press -k Down
        sleep 0.4
        grim -t ppm -g "620,293 680x280" "$1"
        press -k Escape
        sleep 0.4
    }
    applications "$work/before.ppm"
    for query in wallp term settings; do
        ipc appLauncher toggle
        sleep 0.4
        wtype "$query"
        sleep 0.4
        press -k Escape
        sleep 0.4
    done
    applications "$work/after.ppm"
    cmp -s "$work/before.ppm" "$work/after.ppm" || { echo "qs-test: rows of earlier searches stay in the list" >&2; exit 1; }

    contains "an application first" "$(launcher term | head -n 1)" "Top hit|app|Terminal"
    contains "a file search last" "$(launcher term | tail -n 1)" "Files|find|"
    contains "wall" "$(ipc appLauncher open wal; sleep 0.3; call appLauncher results | head -n 1)" "action|Wallpaper"
    expect "settings first" "$(launcher settings | head -n 1)" "Top hit|action|Shell settings"
    contains "calculator" "$(launcher 2+3)" "calculator|5"
    [[ $(launcher res) != *×* ]] || { echo "qs-test: \"res\" lists resolutions" >&2; exit 1; }

    # inside a folder: with the path typed, or Tab on it
    contains "folder first" "$(launcher /projects | head -n 1)" "Top hit|directory|projects"
    press -k Tab
    expect "inside with Tab" "$(call appLauncher query)" "/Documents/projects/"
    expect "listing" "$(call appLauncher results)" "Folders|directory|shell"
    press -k Tab
    expect "listing deeper" "$(call appLauncher results)" "Files|file|README.md
Files|file|shell-plan.pdf
Files|file|shell.qml"
    # Enter and Shift+Enter, on a file and on a folder
    press -k Return
    opened "Enter on a file" "xdg-open $documents/projects/shell/README.md"
    launcher /Documents/projects/shell/shell.q > /dev/null
    press -M shift -k Return -m shift
    opened "Shift+Enter on a file" "$QS_TEST_FILE_MANAGER $documents/projects/shell"
    launcher /projects > /dev/null
    press -k Return
    opened "Enter on a folder" "$QS_TEST_EDITOR $documents/projects"
    launcher /projects > /dev/null
    press -M shift -k Return -m shift
    opened "Shift+Enter on a folder" "$QS_TEST_FILE_MANAGER $documents/projects"

    # what ends the session asks first, and Enter answers no
    expect "ending the session" "$(launcher "power off" | head -n 1)" "Top hit|action|Power off"
    press -k Return
    eventually "no question before powering off" 3 answers cancel
    press -k Return
    eventually "Cancel left the question open" 3 answers ""
    ! grep -q "systemctl" "$QS_FAKE_STATE/calls" || { echo "qs-test: Enter twice ended the session" >&2; exit 1; }
    launcher restart > /dev/null
    press -k Return
    eventually "no question before restarting" 3 answers cancel
    press -k Tab
    eventually "Tab doesn't reach the other answer" 3 answers accept
    press -k Return
    called "Restart, confirmed" "systemctl reboot"

    # the carousel starts on the wallpaper in use and only changes it when told to
    ipc appLauncher open wall
    sleep 0.8
    expect "the wallpaper in use" "$(call wallpaper selected)" wall-3.png
    press -k Right
    expect "past the last one" "$(call wallpaper selected)" wall-1.png
    press -k Escape
    expect "after Escape" "$(call wallpaper selected)" ""
    ! grep -q "awww img" "$QS_FAKE_STATE/calls" || { echo "qs-test: browsing changed the wallpaper" >&2; exit 1; }
    ipc wallpaper toggle
    sleep 0.8
    press -k Left
    press -k Return
    called "Enter" "awww img $work/home/Pictures/Wallpapers/wall-2.png"
    eventually "the carousel stayed open" 2 carousel_closed
    expect "the notice" "$(call notch state)" notice

    # with the mouse: a picture at the side comes to the middle, the middle one is applied
    ipc wallpaper toggle
    sleep 0.8
    click 1300 540
    expect "a click at the side" "$(call wallpaper selected)" wall-3.png
    echo "scroll -1" >&9
    sleep 0.3
    expect "the wheel" "$(call wallpaper selected)" wall-2.png
    click 620 540
    expect "a click on the other side" "$(call wallpaper selected)" wall-1.png
    click 960 540
    called "a click in the middle" "awww img $work/home/Pictures/Wallpapers/wall-1.png"
    eventually "the carousel stayed open" 2 carousel_closed

    # and in the launcher: the button for all the applications, then the first of them
    ipc appLauncher toggle
    sleep 0.4
    click 960 255
    contains "the applications" "$(call appLauncher results)" "Apps|app|Calculator"
    click 960 365
    opened "a click on a result" "started calculator"
}

clipboard_is() { # true or false: whether it's open
    [[ $(call clipboard isOpen) == "$1" ]]
}

copied_is() {
    [[ $(timeout 2 wl-paste --no-newline 2>/dev/null) == "$1" ]]
}

history_has() { # how many
    (( $("$shell/scripts/cliphist" list | wc -l) == $1 ))
}

# opened from the launcher like the wallpapers, searched, copied from and closed
verify_clipboard() {
    ipc appLauncher toggle
    sleep 0.4
    wtype clip
    sleep 0.4
    expect "the first result" "$(call appLauncher results | head -n 1)" "Top hit|action|Clipboard"
    press -k Return
    eventually "Enter doesn't open the clipboard" 2 clipboard_is true
    expect "the launcher behind it" "$(call appLauncher query)" ""
    sleep 0.6

    # what's typed searches, and Enter copies the one found
    wtype flake
    sleep 0.4
    press -k Return
    eventually "Enter doesn't copy" 3 copied_is "nix flake check"
    eventually "the clipboard stayed open" 2 clipboard_is false

    # down the list, and with the mouse
    ipc clipboard toggle
    sleep 0.8
    press -k Down
    press -k Return
    eventually "Down and Enter don't copy the second one" 3 copied_is $'A note\nof two lines'
    ipc clipboard toggle
    sleep 0.8
    click 700 370
    eventually "a click doesn't copy" 3 copied_is Lexend
    eventually "the clipboard stayed open after a click" 2 clipboard_is false

    # Delete takes one out of the history and stays open
    history_has 5 || { echo "qs-test: the history isn't the one it started with" >&2; exit 1; }
    ipc clipboard toggle
    sleep 0.8
    press -k Delete
    eventually "Delete doesn't remove" 3 history_has 4
    expect "after Delete" "$(call clipboard isOpen)" true

    # Escape, a click outside and anything else that opens close it
    press -k Escape
    eventually "Escape doesn't close the clipboard" 2 clipboard_is false
    ipc appLauncher open clip
    sleep 0.6
    expect "asked for through the launcher" "$(call clipboard isOpen)" true
    click 100 900
    eventually "a click outside doesn't close the clipboard" 2 clipboard_is false
    for surface in "appLauncher toggle" "wallpaper toggle" "calendar toggle" "power toggle" "settings open"; do
        ipc clipboard toggle
        sleep 0.4
        expect "before $surface" "$(call clipboard isOpen)" true
        # shellcheck disable=SC2086
        ipc $surface
        eventually "$surface leaves the clipboard open" 2 clipboard_is false
        ipc shell closePopups
        ipc power close
        ipc settings close
        sleep 0.2
    done
    # and it takes the carousel's place
    ipc wallpaper toggle
    sleep 0.6
    ipc clipboard toggle
    eventually "the carousel stayed under the clipboard" 2 carousel_closed
    expect "over the carousel" "$(call clipboard isOpen)" true
    ipc shell closePopups
    eventually "closePopups leaves the clipboard open" 2 clipboard_is false
}

point() { # X Y: moves the pointer there
    echo "move $1 $2" >&9
}

click() { # X Y
    point "$1" "$2"
    sleep 0.2
    echo click >&9
    sleep 0.3
}

theme_is() {
    [[ $(call theme get) == "$1" ]]
}

settings_closed() {
    [[ $(swaymsg -t get_tree) != *"Shell settings"* ]]
}

lock_is() {
    [[ $(call lock state) == "$1" ]]
}

unlocked() {
    [[ $(call lock isLocked) == false ]]
}

verify_lock() {
    expect "before locking" "$(call lock state)" ""
    ipc lock lock
    sleep 0.6
    expect "locked" "$(call lock isLocked)" true
    expect "at rest" "$(call lock state)" idle

    # the first key counts, although the field isn't in sight yet
    press a
    expect "after a letter" "$(call lock state)" typing
    press -k Escape
    expect "after Escape" "$(call lock state)" awake
    eventually "the field stays in sight" 6 lock_is idle
    point 900 500
    point 910 500
    eventually "the mouse doesn't bring the field" 2 lock_is awake

    # a capital letter without Shift
    press A
    expect "with Caps Lock" "$(call lock state)" "typing capslock"
    press b
    expect "without Caps Lock" "$(call lock state)" typing
    press -k Escape

    press wrong
    wtype -k Return
    eventually "the password isn't checked" 1 lock_is checking
    eventually "a wrong password isn't refused" 4 lock_is failed
    expect "after a wrong password" "$(call lock isLocked)" true
    press -k Return
    expect "Enter without a password" "$(call lock state)" failed

    # suspending, restarting and powering off ask first, and Enter answers no
    click 960 980
    eventually "no question before restarting" 2 lock_is reboot
    press x
    expect "typing with the question open" "$(call lock state)" reboot
    press -k Return
    eventually "Enter doesn't cancel" 2 lock_is failed
    ! grep -q "systemctl" "$QS_FAKE_STATE/calls" 2>/dev/null || { echo "qs-test: Enter on the question ran something" >&2; exit 1; }
    click 1020 980
    eventually "no question before powering off" 2 lock_is shutdown
    press -k Escape
    eventually "Escape doesn't cancel" 2 lock_is failed
    click 900 980
    eventually "no question before suspending" 2 lock_is suspend
    press -k Tab
    press -k Return
    called "Sleep, confirmed" "systemctl suspend"
    eventually "the question stays after suspending" 2 lock_is failed
    expect "after suspending" "$(call lock isLocked)" true

    # the focus is back on the field; the button sends it too
    press "$password"
    expect "after the question" "$(call lock state)" typing
    click 1101 588
    eventually "the right password doesn't unlock" 4 unlocked
    expect "unlocked" "$(call lock state)" ""

    # without a wallpaper it locks just the same, and starts from nothing
    echo /nothing/here.png > "$QS_FAKE_STATE/wallpaper"
    ipc lock lock
    sleep 0.6
    expect "locked without a wallpaper" "$(call lock isLocked)" true
    expect "at rest again" "$(call lock state)" idle
    press "$password"
    press -k Return
    eventually "the right password doesn't unlock without a wallpaper" 4 unlocked

    # a monitor plugged in halfway through is covered too and goes on with what's typed
    ipc lock lock
    sleep 0.6
    press "${password:0:5}"
    swaymsg -q create_output
    sleep 1
    expect "locked with another monitor" "$(call lock isLocked)" true
    expect "with another monitor" "$(call lock state)" typing
    press "${password:5}"
    press -k Return
    eventually "the right password doesn't unlock with another monitor" 4 unlocked

    # when the shell dies the session stays locked, and the next one takes the lock back
    ipc lock lock
    sleep 0.6
    kill -9 "$qs_pid"
    wait "$qs_pid" 2>/dev/null || true
    start_shell dark
    expect "locked after a crash" "$(call lock isLocked)" true
    press "$password"
    press -k Return
    eventually "the right password doesn't unlock after a crash" 4 unlocked
}

shown() { # what awww has
    "$QS_TEST_FAKES/bin/awww" query | sed 's/.*image: //'
}

shows() { # PATH
    [[ $(shown) == "$1" ]]
}

shows_copy() { # NAME [OTHER]: a black and white copy of that wallpaper, and not OTHER
    [[ $(shown) == "$work/cache/"*"/$1.png" && -s $(shown) && $(shown) != "${2:-}" ]]
}

has_copies() { # NAME COUNT
    (($(find "$work/cache/quickshell-desktop/black-and-white" -path "*/$1.png" | wc -l) == $2))
}

thumbnail() { # NAME: the path of its small copy, if there is one
    find "$work/cache/quickshell-desktop/wallpaper-thumbnails" -path "*/$1.jpg" 2>/dev/null
}

has_thumbnail() { # NAME: one that is good
    local copy picture=$work/home/Pictures/Wallpapers/$1
    copy=$(thumbnail "$1")
    [[ -s $copy && ! $copy -nt $picture && ! $copy -ot $picture ]]
}

has_no_thumbnail() { # NAME
    [[ -z $(thumbnail "$1") ]]
}

middle_is() { # COLOR: of the picture in the middle of the carousel, as near as a JPEG gets
    local color i
    grim -t ppm -g "960,450 1x1" "$work/middle.ppm"
    color=$(magick "$work/middle.ppm" -depth 8 -format "%[hex:p{0,0}]" info:)
    for i in 0 2 4; do
        ((16#${color:i:2} - 16#${1:i:2} <= 3 && 16#${1:i:2} - 16#${color:i:2} <= 3)) || return 1
    done
}

# the carousel shows small copies, made before it opens and again when their picture changes
verify_thumbnails() {
    local pictures=$work/home/Pictures/Wallpapers name copy made

    for name in wall-1.png wall-2.png wall-3.png; do
        eventually "no thumbnail of $name at the start" 5 has_thumbnail "$name"
    done

    # another color in the copy, to know which of the two is on screen
    copy=$(thumbnail wall-3.png)
    magick -size 775x436 "xc:#ff0000" -quality 100 "$copy"
    touch -r "$pictures/wall-3.png" "$copy"
    ipc wallpaper toggle
    sleep 0.8
    expect "the wallpaper in use" "$(call wallpaper selected)" wall-3.png
    eventually "the carousel doesn't show the thumbnail" 2 middle_is FF0000

    # emptying the cache with the shell running: made again on opening, and shown without closing
    ipc wallpaper toggle
    rm -r "$work/cache/quickshell-desktop/wallpaper-thumbnails"
    ipc wallpaper toggle
    eventually "the thumbnails aren't made again" 4 has_thumbnail wall-3.png
    eventually "a thumbnail made again isn't shown" 2 middle_is A3BE8C
    ipc wallpaper toggle

    # a picture that changes, one that goes and one that arrives; the others stay as they are
    eventually "the thumbnails aren't made again" 4 has_thumbnail wall-2.png
    made=$(stat -c %i "$(thumbnail wall-2.png)")
    magick -size 320x180 "xc:#bf616a" "$pictures/wall-3.png"
    touch -d 2020-01-01 "$pictures/wall-3.png"
    rm "$pictures/wall-1.png"
    magick -size 320x180 "xc:#ebcb8b" "$pictures/wall 4 #'%.png"
    ipc wallpaper toggle
    eventually "the thumbnail of a picture that changed" 4 has_thumbnail wall-3.png
    eventually "the picture that changed isn't shown" 2 middle_is BF616A
    eventually "the thumbnail of a picture that is gone" 4 has_no_thumbnail wall-1.png
    eventually "no thumbnail of a new picture" 4 has_thumbnail "wall 4 #'%.png"
    press -k Right # past the last one
    expect "the new one" "$(call wallpaper selected)" "wall 4 #'%.png"
    eventually "the new picture isn't shown" 2 middle_is EBCB8B
    expect "the thumbnail that was good" "$(stat -c %i "$(thumbnail wall-2.png)")" "$made"
}

# the black and white wallpaper: awww gets a gray copy and never the original, the rest of the
# shell still talks about the original, and the copies last as long as they're good
verify_wallpaper() {
    local pictures=$work/home/Pictures/Wallpapers before dark light made

    before=$(sha256sum "$pictures"/*)
    shows "$pictures/wall-3.png" || { echo "qs-test: the filter isn't off at first" >&2; exit 1; }
    call settings openPage appearance > /dev/null
    eventually "the copies aren't made ahead" 5 has_copies wall-3.png 2
    sleep 0.5
    click 1457 533
    eventually "a click on the switch doesn't filter the wallpaper" 3 shows_copy wall-3.png
    expect "the switch" "$(call settings get wallpaper.blackAndWhite)" true
    [[ $(call notch state) != notice ]] || { echo "qs-test: the filter announces a new wallpaper" >&2; exit 1; }
    ipc settings close
    dark=$(shown)
    expect "color in the copy" "$(magick "$dark" -colorspace HCL -channel G -separate -format '%[fx:maxima]' info:)" 0
    ipc theme set light
    eventually "the filter doesn't follow the theme" 3 shows_copy wall-3.png "$dark"
    light=$(shown)

    # another wallpaper, and back: the first one's copies are still there
    made=$(stat -c %i "$light")
    ipc wallpaper toggle
    sleep 0.8
    expect "the wallpaper in use" "$(call wallpaper selected)" wall-3.png
    press -k Right
    press -k Return
    eventually "the new wallpaper isn't filtered" 4 shows_copy wall-1.png
    eventually "the other theme's copy isn't made" 4 has_copies wall-1.png 2
    has_copies wall-3.png 2 || { echo "qs-test: changing the wallpaper deleted copies" >&2; exit 1; }
    eventually "the carousel stayed open" 2 carousel_closed
    ipc wallpaper toggle
    sleep 0.8
    press -k Left
    press -k Return
    eventually "the first wallpaper isn't filtered again" 3 shows_copy wall-3.png
    expect "the copy made before" "$(stat -c %i "$light")" "$made"

    # with the shell restarted and the theme changed meanwhile
    sleep 0.5
    stop_shell
    echo dark > "$themeState"
    start_shell dark
    expect "after a restart" "$(call settings get wallpaper.blackAndWhite)" true
    eventually "the theme of before the restart" 3 shows "$dark"
    ! grep -q "awww img $pictures" "$QS_FAKE_STATE/calls" || { echo "qs-test: awww got a picture with its colors" >&2; exit 1; }

    call settings set wallpaper.blackAndWhite false > /dev/null
    eventually "the original doesn't come back" 3 shows "$pictures/wall-3.png"
    expect "the pictures" "$(sha256sum "$pictures"/*)" "$before"

    # a copy goes when its picture changes or is gone, and only then
    touch -d 2020-01-01 "$pictures/wall-1.png"
    ipc wallpaper toggle
    eventually "copies of a picture that changed" 3 has_copies wall-1.png 0
    ipc wallpaper toggle
    has_copies wall-3.png 2 || { echo "qs-test: good copies were deleted" >&2; exit 1; }
    rm "$pictures/wall-3.png"
    sleep 0.5
    ipc wallpaper toggle
    eventually "copies of a picture that is gone" 3 has_copies wall-3.png 0
}

answers() { # what Enter answers in the power dialog now
    [[ $(call power focused) == "$1" ]]
}

carousel_closed() {
    [[ -z $(call wallpaper selected) ]]
}

verify_settings() {
    local defaultLatitude page
    for page in network sound notifications appearance displays launcher recording wallpaper weather; do
        expect "the page $page" "$(call settings openPage "$page")" ""
        sleep 0.3
    done
    contains "an unknown page" "$(call settings openPage nothing)" "no such page; one of: network sound"

    # with the mouse: Appearance on the menu, then White
    call settings openPage network > /dev/null
    sleep 0.6
    click 510 366
    click 905 338
    eventually "a click on White doesn't change the theme" 3 theme_is light
    ipc theme set dark
    # Displays, 60 Hz from the list of refresh rates, Apply
    click 510 407
    sleep 0.3
    click 1431 586
    click 1400 704
    click 1448 724
    eventually "a click on Apply doesn't change the monitor" 3 monitor_is "1920 1080 60.00 1"
    ipc displays revert
    eventually "the refresh rate didn't go back" 3 monitor_is "1920 1080 144.00 1"
    ipc settings close
    sleep 0.3
    # Escape closes the list of choices first, then the window
    call settings openPage displays > /dev/null
    sleep 0.6
    press -k Tab
    press -k Return
    press -k Escape
    ! settings_closed || { echo "qs-test: Escape on a list closed the settings" >&2; exit 1; }
    press -k Escape
    eventually "Escape doesn't close the settings" 2 settings_closed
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

has_monitors() {
    [[ $(call displays list) == *HEADLESS-1* ]]
}

verify_displays() {
    verify_network
    eventually "no monitors" 5 has_monitors
    expect "display change" "$(call displays apply HEADLESS-1 1280x720@60 1)" ""
    eventually "the resolution wasn't applied" 3 monitor_is "1280 720 60.00 1"
    sleep 12
    monitor_is "1280 720 60.00 1" || { echo "qs-test: the resolution went back too soon" >&2; exit 1; }
    eventually "the resolution didn't go back" 6 monitor_is "1920 1080 144.00 1"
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
verify_network() {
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

notch_is() {
    [[ $(call notch state) == "$1" ]]
}

# the volume bar follows changes from outside (the volume keys run wpctl) and nothing else;
# notifications wait for each other; a fullscreen application only gives way to those two
verify_notch() {
    # what's found out on startup (the output, its level, the network) isn't news; only what
    # changes after that is
    for _ in $(seq 12); do
        expect "notch while starting" "$(call notch state)" idle
        sleep 0.25
    done
    wpctl set-volume @DEFAULT_AUDIO_SINK@ 50%
    eventually "no volume bar" 2 notch_is level
    eventually "the volume bar stayed" 4 notch_is idle
    # another output has another volume, which nobody changed
    wpctl set-default "$(audio_id speakers)"
    eventually "no notice of the new output" 3 notch_is notice
    sleep 0.6
    notch_is notice || { echo "qs-test: switching outputs showed the volume" >&2; exit 1; }
    wpctl set-default "$(audio_id headset)"
    sleep 3.2

    notify-send -a Fixture -t 1500 First body
    notify-send -a Fixture -t 1500 Second body
    eventually "no notification" 2 notch_is toast
    sleep 1.8
    notch_is toast || { echo "qs-test: the second notification didn't wait for the first" >&2; exit 1; }
    eventually "notifications stayed" 4 notch_is idle

    # the pointer opens it and, leaving, closes it
    point 960 10
    eventually "the notch doesn't open under the pointer" 2 notch_is open
    point 960 100
    sleep 0.4
    expect "with the pointer on it" "$(call notch state)" open
    point 0 540
    eventually "the notch stays open" 2 notch_is idle
    # a click on a notification only dismisses it
    notify-send -a Fixture -t 0 Third body
    eventually "no notification" 2 notch_is toast
    click 960 40
    eventually "a click doesn't dismiss a notification" 2 notch_is idle
    point 0 540

    call settings open
    sleep 0.6
    swaymsg -q fullscreen enable
    eventually "the notch shows over a fullscreen window" 3 notch_is hidden
    wpctl set-volume @DEFAULT_AUDIO_SINK@ 62%
    eventually "no volume bar over a fullscreen window" 2 notch_is level
    eventually "the notch came back over a fullscreen window" 4 notch_is hidden
    call settings close
    eventually "the notch is gone after the fullscreen window" 3 notch_is idle
}

cover_is() { # HEX: the cover at rest, at its edge, where the note doesn't reach
    [[ $(grim -t ppm -g "893,17 1x1" - | magick - -format "%[hex:p{0,0}]" info:) == "$1" ]]
}

tab_is() { # asking for the tab that's open closes the notch
    call notch toggle "$1"
    notch_is idle
}

# the player that's shown, its cover beside the time and the Media tab, with a fake player
verify_media() {
    local calls=$QS_FAKE_STATE/calls none=2C2C2C color before
    for color in CC2222 2222CC; do
        magick -size 64x64 "xc:#$color" "$work/$color.png"
    done
    song() { # NAME FIELDS
        player "$1" track "{\"title\": \"Song\", \"artist\": \"Artist\", \"length\": 200, $2}"
    }

    call notch open media
    tab_is panel || { echo "qs-test: a Media tab without a player" >&2; exit 1; }

    start_player first
    sleep 1
    cover_is 000000 || { echo "qs-test: a stopped player is shown" >&2; exit 1; }
    song first "\"art\": \"file://$work/CC2222.png\""
    player first play
    eventually "no cover while playing" 3 cover_is CC2222

    # another track: its cover isn't there yet, then it is
    song first "\"position\": 0"
    cover_is "$none" || { echo "qs-test: the cover of the track before is still shown" >&2; exit 1; }
    song first "\"art\": \"file://$work/missing.png\""
    cover_is "$none" || { echo "qs-test: no note for a cover that can't be loaded" >&2; exit 1; }
    song first "\"art\": \"file://$work/2222CC.png\""
    eventually "the cover that came later isn't shown" 2 cover_is 2222CC
    expect "a notice for another track" "$(call notch state)" idle
    # a track that says nothing about itself
    player first track "{}"
    player first can '{"GoNext": true}'
    song first "\"art\": \"file://$work/2222CC.png\""

    # on the cover the notch waits for a click; beside it, it opens as always
    point 902 17
    sleep 0.6
    expect "with the pointer on the cover" "$(call notch state)" idle
    click 902 17
    eventually "a click on the cover doesn't open the notch" 2 notch_is open
    click 1254 84
    called "the middle button" "first Pause"
    click 1254 84
    called "the middle button again" "first Play"
    click 1300 84
    called "the button on the right" "first Next"
    click 1208 84
    called "the button on the left" "first Previous"
    click 1023 140
    [[ $(tail -n 1 "$calls") =~ ^first\ SetPosition\ (99|100|101)$ ]] || { echo "qs-test: a click on the progress: $(tail -n 1 "$calls")" >&2; exit 1; }
    # what the player doesn't offer does nothing
    player first can '{"GoNext": false, "GoPrevious": false, "Seek": false, "Pause": false}'
    before=$(wc -l < "$calls")
    click 1254 84
    click 1300 84
    click 1208 84
    click 1100 140
    call media toggle
    call media next
    call media previous
    expect "calls the player doesn't take" "$(wc -l < "$calls")" "$before"
    player first can '{"GoNext": true, "GoPrevious": true, "Seek": true, "Pause": true}'
    point 0 540
    eventually "the notch stays open" 2 notch_is idle
    point 940 17
    eventually "the notch doesn't open beside the cover" 2 notch_is open
    tab_is panel || { echo "qs-test: the notch opens on Media by itself" >&2; exit 1; }
    point 0 540

    # the one that started last; with none playing, the one paused last
    start_player second
    start_player playerctld
    sleep 1
    song second "\"art\": \"file://$work/CC2222.png\""
    player second play
    player playerctld play
    call media next
    called "the one that started last" "second Next"
    call media toggle
    called "the one that started last" "second Pause"
    sleep 0.3
    call media next
    called "the one still playing" "first Next"
    call media toggle
    sleep 0.3
    call media toggle
    called "the one paused last" "first Play"
    call media previous
    called "IPC" "first Previous"

    # paused, it stays for a moment
    player first pause
    sleep 5
    cover_is 2222CC || { echo "qs-test: the cover leaves as soon as it's paused" >&2; exit 1; }
    eventually "the cover stays when paused" 8 cover_is 000000

    # a player that goes away with its tab open: the other one, then Panel
    call notch open media
    player first quit
    notch_is open || { echo "qs-test: the notch closed with a player" >&2; exit 1; }
    tab_is media || { echo "qs-test: the Media tab left with a player still there" >&2; exit 1; }
    call notch open media
    player second quit
    notch_is open || { echo "qs-test: the notch closed with the last player" >&2; exit 1; }
    tab_is panel || { echo "qs-test: the Media tab outlives the player" >&2; exit 1; }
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
            "verify_$1"
            stop_session
            local problems
            problems=$(grep -h -E "ReferenceError|TypeError|is not a type|is not defined|Cannot assign|Unable to assign|Cannot read property|Type error|module .* is not installed|Failed to load" "$work"/qs-*.log || true)
            if [[ -n $problems ]]; then
                echo "$problems" >&2
                echo "qs-test: QML errors (full logs in $work/qs-*.log with QS_TEST_KEEP=1)" >&2
                exit 1
            fi
            echo "qs-test: $1: ok"
            ;;
        shoot)
            local out=$1 mode=$2 group=$3
            start_session "$mode"
            "scenes_$group" "$out/$mode"
            cp "$log" "$out/$mode/qs-$group.log"
            stop_session
            ;;
        *) usage ;;
    esac
}

verify_parts() {
    local logs part failed=0
    local -A running
    logs=$(mktemp -d)
    for part in "$@"; do
        [[ " ${parts[*]} " == *" $part "* ]] || usage
        "$0" --config "$config" verify "$part" > "$logs/$part" 2>&1 &
        running[$part]=$!
    done
    for part in "$@"; do
        wait "${running[$part]}" || { failed=1; echo "qs-test: $part: failed"; }
        cat "$logs/$part"
    done
    rm -rf "$logs"
    return "$failed"
}

shoot() {
    local out=$1 mode group failed=0 shooting=() pid
    shift
    (($#)) || set -- dark light
    for mode in "$@"; do
        mkdir -p "$out/$mode"
        for group in "${scene_groups[@]}"; do
            "$0" --config "$config" shoot-group "$out" "$mode" "$group" &
            shooting+=($!)
        done
    done
    for pid in "${shooting[@]}"; do
        wait "$pid" || failed=1
    done
    echo "qs-test: $(find "$out" -name '*.png' | wc -l) shots in $out"
    return "$failed"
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
    verify)
        shift
        if (($# == 1)) && [[ " ${parts[*]} " == *" $1 "* ]]; then
            run_isolated verify "$1"
        else
            (($#)) || set -- "${parts[@]}"
            verify_parts "$@"
        fi
        ;;
    shoot)
        [[ $# -ge 2 ]] || usage
        out=$(realpath -m "$2")
        shift 2
        shoot "$out" "$@"
        ;;
    shoot-group) # OUTDIR MODE GROUP, by shoot
        run_isolated shoot "$2" "$3" "$4"
        ;;
    compare)
        [[ $# -eq 3 ]] || usage
        compare "$(realpath "$2")" "$(realpath "$3")"
        ;;
    *) usage ;;
esac
