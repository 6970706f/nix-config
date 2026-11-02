#!/usr/bin/env bash
set -Eeuo pipefail

SAVE_DIR="$HOME/Recordings"
mkdir -p "$SAVE_DIR"

OUTPUT="$SAVE_DIR/recording_$(date +%Y-%m-%d_%H-%M-%S).mp4"

RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
PID_FILE="$RUNTIME_DIR/wf-recorder.pid"
STATE_FILE="$RUNTIME_DIR/recording.state"

notify_error() {
    notify-send "⏹ recording error" "$1"
}

notify_shell() {
    qs ipc call recording setActive "$1" >/dev/null 2>&1 || true
}

is_wf_recorder() {
    local pid="$1"
    local process

    [[ "$pid" =~ ^[0-9]+$ ]] || return 1
    kill -0 "$pid" 2>/dev/null || return 1

    process="$(ps -p "$pid" -o comm= 2>/dev/null)" || return 1
    [[ "$process" == "wf-recorder" ]]
}

if [[ -f "$PID_FILE" ]]; then
    PID="$(cat "$PID_FILE")"

    if is_wf_recorder "$PID"; then
        SAVED_FILE="$(cat "$STATE_FILE" 2>/dev/null || true)"

        # The state file goes first: the starting instance reads it as a crash otherwise.
        rm -f "$PID_FILE" "$STATE_FILE"
        notify_shell false

        kill -SIGINT "$PID"

        sleep 1

        if [[ -n "$SAVED_FILE" ]]; then
            notify-send "⏹ recording saved" "$SAVED_FILE"
        fi
    else
        rm -f "$PID_FILE" "$STATE_FILE"
        notify_shell false
        notify_error "invalid PID or wf-recorder is not running"
    fi

else
    AUDIO_SOURCE="$(pactl get-default-sink).monitor" || {
        notify_error "could not find the audio source"
        exit 1
    }

    wf-recorder \
        --audio="$AUDIO_SOURCE" \
        -c h264_vaapi \
        -p qp=30 \
        -d /dev/dri/renderD128 \
        -f "$OUTPUT" &

    PID=$!
    echo "$PID" > "$PID_FILE"

    sleep 1

    if is_wf_recorder "$PID"; then
        printf '%s\n' "$OUTPUT" > "$STATE_FILE"
        notify_shell true
        notify-send "⏺ recording" "recording started"
    else
        rm -f "$PID_FILE" "$STATE_FILE"
        notify_shell false
        notify_error "could not start recording; check the terminal"
        exit 1
    fi

    # Stays until wf-recorder exits, so a crash can't leave the indicator stuck.
    wait "$PID" || true
    if [[ -f "$STATE_FILE" ]]; then
        rm -f "$PID_FILE" "$STATE_FILE"
        notify_shell false
        notify_error "wf-recorder stopped unexpectedly"
    fi
fi
