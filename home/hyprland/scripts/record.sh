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

use_libx264() {
    CODEC="libx264"
    CODEC_ARGS=(-p preset=veryfast -p crf=23)
}

# RECORD_ENCODER / RECORD_DEVICE come from my.recording; sets CODEC and CODEC_ARGS
pick_codec() {
    local profile device
    local candidates=()

    CODEC="$RECORD_ENCODER"
    CODEC_ARGS=()

    case "$RECORD_ENCODER" in
        h264_vaapi) profile=H264 ;;
        hevc_vaapi) profile=HEVC ;;
        av1_vaapi) profile=AV1 ;;
        *) return 0 ;;
    esac

    if [[ -n "$RECORD_DEVICE" ]]; then
        # wf-recorder compares -d with the compositor's node by name, so a by-path
        # symlink counts as "another device": DMA-BUF gets disabled and hwupload fails
        device="$(readlink -f "$RECORD_DEVICE")" || device="$RECORD_DEVICE"
        candidates=("$device")
    else
        candidates=(/dev/dri/renderD*)
    fi

    for device in "${candidates[@]}"; do
        [[ -r "$device" && -w "$device" ]] || continue
        if vainfo --display drm --device "$device" 2>/dev/null \
            | grep -Eq "VAProfile${profile}[A-Za-z0-9]*[[:space:]]*:[[:space:]]*VAEntrypointEncSlice"; then
            # without -d, wf-recorder asks the compositor which GPU it renders on
            if [[ -n "$RECORD_DEVICE" ]]; then
                CODEC_ARGS=(-d "$device" -p qp=30)
            else
                CODEC_ARGS=(-p qp=30)
            fi
            return 0
        fi
    done

    use_libx264
    notify-send "⏺ recording" "VA-API cannot encode ${profile} on ${RECORD_DEVICE:-any render node}; using libx264"
}

# starts wf-recorder in the background (PID) and reports whether it survived its first second
start_recorder() {
    wf-recorder \
        --audio="$AUDIO_SOURCE" \
        -c "$CODEC" \
        "${CODEC_ARGS[@]}" \
        -f "$OUTPUT" &

    PID=$!
    echo "$PID" > "$PID_FILE"

    sleep 1

    is_wf_recorder "$PID"
}

if [[ -f "$PID_FILE" ]]; then
    PID="$(cat "$PID_FILE")"

    if is_wf_recorder "$PID"; then
        SAVED_FILE="$(cat "$STATE_FILE" 2>/dev/null || true)"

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

    pick_codec

    PID=""
    # if this script is killed, stop the recorder too instead of leaving stale state
    trap 'kill -INT "$PID" 2>/dev/null; rm -f "$PID_FILE" "$STATE_FILE"; notify_shell false; exit 130' INT TERM

    started=false
    if start_recorder; then
        started=true
    elif [[ "$CODEC" == *_vaapi ]]; then
        # vainfo can pass while wf-recorder's VA-API pipeline still fails to build
        wait "$PID" || true
        rm -f "$OUTPUT"
        notify-send "⏺ recording" "wf-recorder failed with $CODEC; retrying with libx264"
        use_libx264
        start_recorder && started=true
    fi

    if [[ "$started" == true ]]; then
        printf '%s\n' "$OUTPUT" > "$STATE_FILE"
        notify_shell true
        notify-send "⏺ recording" "recording started"
    else
        rm -f "$PID_FILE" "$STATE_FILE"
        notify_shell false
        notify_error "could not start wf-recorder with $CODEC"
        exit 1
    fi

    wait "$PID" || true
    trap - INT TERM
    if [[ -f "$STATE_FILE" ]]; then
        rm -f "$PID_FILE" "$STATE_FILE"
        notify_shell false
        notify_error "wf-recorder stopped unexpectedly"
    fi
fi
