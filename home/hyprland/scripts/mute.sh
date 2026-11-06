MIC="@DEFAULT_AUDIO_SOURCE@"

wpctl set-mute "$MIC" toggle

if wpctl get-volume "$MIC" | grep -q MUTED; then
    paplay --volume=39321 "$SOUNDS"/mic-mute.mp3
    notify-send "⏹ microphone" "microphone muted"
else
    paplay --volume=39321 "$SOUNDS"/mic-unmute.mp3
    notify-send "⏺ microphone" "microphone unmuted"
fi
