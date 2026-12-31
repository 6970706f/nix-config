# wallpaper-apply PATH: what the wallpaper carousel runs; the notch says it worked
if ! awww img "$1" --transition-type none; then
  printf '%s\n' "awww could not apply the wallpaper" >&2
  exit 1
fi
