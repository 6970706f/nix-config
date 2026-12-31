# The part of hyprctl the shell runs, over one monitor kept in $QS_FAKE_STATE/monitor
# ("WIDTH HEIGHT REFRESH SCALE"). $QS_FAKE_STATE/refuse makes the next change fail.
state=$QS_FAKE_STATE
native="1920 1080 144.00 1"
read -r width height refresh scale < <(cat "$state/monitor" 2>/dev/null || echo "$native")

case "$*" in
    "monitors -j")
        cat <<JSON
[{ "id": 0, "name": "HEADLESS-1", "description": "Sandbox monitor", "width": $width, "height": $height,
   "refreshRate": $refresh, "x": 0, "y": 0, "scale": $scale, "focused": true, "disabled": false,
   "availableModes": ["1920x1080@144.00Hz", "1920x1080@120.00Hz", "1920x1080@60.00Hz", "1920x1080@59.94Hz",
     "1680x1050@60.00Hz", "1600x900@60.00Hz", "1440x900@60.00Hz", "1280x1024@75.00Hz", "1280x1024@60.00Hz",
     "1280x720@60.00Hz", "1024x768@60.00Hz"] }]
JSON
        ;;
    "eval hl.monitor("*)
        printf '%s\n' "$2" >> "$state/calls"
        if [[ -e $state/refuse ]]; then
            rm "$state/refuse"
            echo "error: invalid mode"
            exit 0
        fi
        sed -E 's/.*mode = "([0-9]+)x([0-9]+)@([0-9.]+)".*scale = ([0-9.]+).*/\1 \2 \3 \4/' <<< "$2" > "$state/monitor"
        echo ok
        ;;
    reload)
        echo reload >> "$state/calls"
        rm -f "$state/monitor"
        echo ok
        ;;
    dispatch*)
        echo "$*" >> "$state/calls"
        echo ok
        ;;
    *) echo "fake hyprctl: not handled: $*" >&2; exit 2 ;;
esac
