# wallpaper-apply IMAGE [LOOK [SECONDS CURVE]]: what the wallpaper carousel runs; the notch says it worked
# With a LOOK, awww gets IMAGE's black and white copy (see wallpaper-gray). It comes in as a tide, or,
# with SECONDS, only fades in: that's the same picture with the filter changed.
image="$1"
# without the copy nothing changes: the original has colors
if [ -n "${2:-}" ] && ! image=$(wallpaper-gray make "$1" "$2"); then
  exit 1
fi

if [ -n "${3:-}" ]; then
  transition=(--transition-type fade --transition-duration "$3" --transition-bezier "$4")
else
  # ADJUST HERE. A wavy front crosses the screen, leaning like the carousel's pictures (20.6°), from
  # the right or from the left, whichever comes up.
  # step: how much a color may change per frame. Low, so what the front has passed is still
  #   dissolving behind it, like wet paint; 255 is a hard edge
  # wave: the length (times 6.28) and the height of each wave, in pixels
  from=(339.4 159.4)
  transition=(--transition-type wave --transition-angle "${from[RANDOM % 2]}" --transition-wave "130,70"
    --transition-step 14 --transition-duration 1.1 --transition-bezier ".3,0,.2,1")
fi

if ! awww img "$image" "${transition[@]}" --transition-fps 144; then
  printf '%s\n' "awww could not apply the wallpaper" >&2
  exit 1
fi
