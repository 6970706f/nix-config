path="$1"
index="$2"
total="$3"
name=$(basename -- "$path")
fps=$(hyprctl -j monitors | jq '[.[] | select(.focused)][0].refreshRate // 60 | round')
transition_pos="0.$(shuf -i 10-99 -n 1),0.$(shuf -i 10-99 -n 1)"
if ! awww img "$path" --transition-type grow --transition-fps "${fps:-60}" --transition-pos "$transition_pos"; then
  printf '%s\n' "awww could not apply the wallpaper" >&2
  exit 1
fi
notify-send "⏺ wallpaper" "$name ($index/$total)" || true
