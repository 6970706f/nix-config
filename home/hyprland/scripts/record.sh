set -Eeuo pipefail

SAVE_DIR="$HOME/Recordings"
mkdir -p "$SAVE_DIR"

OUTPUT="$SAVE_DIR/recording_$(date +%Y-%m-%d_%H-%M-%S).mp4"

RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
PID_FILE="$RUNTIME_DIR/wf-recorder.pid"
STATE_FILE="$RUNTIME_DIR/recording.state"

# one start or stop at a time: a second press while the recorder is still starting (or
# stopping) is ignored instead of racing it. Released once the recording is running.
exec 9> "$RUNTIME_DIR/record.lock"
flock -n 9 || exit 0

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

# the encoder is the shell's recording.encoder setting, or my.recording.encoder (RECORD_ENCODER)
# when the shell doesn't answer; RECORD_DEVICE comes from my.recording. Sets CODEC and CODEC_ARGS
pick_codec() {
    local profile device encoder
    local candidates=()

    encoder="$(qs ipc call settings get recording.encoder 2>/dev/null | jq -r 'strings' 2>/dev/null || true)"
    [[ -n "$encoder" ]] || encoder="$RECORD_ENCODER"

    CODEC="$encoder"
    CODEC_ARGS=()

    case "$encoder" in
        h264_vaapi) profile=H264 ;;
        hevc_vaapi) profile=HEVC ;;
        av1_vaapi) profile=AV1 ;;
        libx264) use_libx264; return 0 ;;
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
        "${OUTPUT_ARGS[@]}" \
        -c "$CODEC" \
        "${CODEC_ARGS[@]}" \
        -f "$OUTPUT" 9>&- &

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

        # the file is only complete once wf-recorder has finished writing it
        timeout 10 tail --pid="$PID" -s 0.2 -f /dev/null || true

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

    # with several monitors wf-recorder would ask which one; record the focused one
    OUTPUT_ARGS=()
    focused="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused) | .name' 2>/dev/null || true)"
    [[ -n "$focused" ]] && OUTPUT_ARGS=(-o "$focused")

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

    flock -u 9
    exec 9>&-

    wait "$PID" || true
    trap - INT TERM
    if [[ -f "$STATE_FILE" ]]; then
        rm -f "$PID_FILE" "$STATE_FILE"
        notify_shell false
        notify_error "wf-recorder stopped unexpectedly"
    fi
fi
