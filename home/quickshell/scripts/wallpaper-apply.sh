# wallpaper-apply PATH FPS POSITION INDEX TOTAL
# FPS is the focused monitor's refresh rate and POSITION where the grow transition starts
# ("x,y" in 0..1); the selector passes both.
path="$1"
fps="$2"
position="$3"
index="$4"
total="$5"
name=$(basename -- "$path")
if ! awww img "$path" --transition-type grow --transition-fps "${fps:-60}" --transition-pos "${position:-0.5,0.5}"; then
  printf '%s\n' "awww could not apply the wallpaper" >&2
  exit 1
fi
notify-send "⏺ wallpaper" "$name ($index/$total)" || true
