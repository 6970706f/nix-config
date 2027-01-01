# Black and white copies of the wallpapers, for awww. The originals are only read.
#   wallpaper-gray make IMAGE LOOK      prints the path of IMAGE's copy, making it first if needed
#   wallpaper-gray update IMAGE LOOK…   makes IMAGE's copies (none if it's empty), then deletes the
#                                       copies whose picture is gone or has changed, and those of
#                                       any other LOOK
# A LOOK is "brightness,contrast,size", from config/style/WallpaperFilter.qml, and is the variant
# of the copies (see wallpaper-copies).

cache="${XDG_CACHE_HOME:-$HOME/.cache}/quickshell-desktop/black-and-white"

make() { # IMAGE LOOK
  local image="$1" copy="$cache/$2$1.png" brightness contrast size
  IFS=, read -r brightness contrast size <<< "$2"
  # the arithmetic of Qt's MultiEffect. Only the first frame, and no larger than the monitor
  # needs, which awww loads faster
  if ! up_to_date "$copy" "$image" &&
    ! make_copy "$copy" "$image" magick "-[0]" -resize "$size^>" -grayscale Rec601Luma -channel RGB \
      -function Polynomial "%[fx:1+($contrast)],%[fx:($brightness)-($contrast)/2]" +channel \
      -strip -depth 8 -define png:compression-level=1 png:-; then
    printf '%s\n' "The black and white copy of $(basename "$image") couldn't be made" >&2
    return 1
  fi
  printf '%s\n' "$copy"
}

command="$1"
image="$2"
shift 2
case "$command" in
  make) make "$image" "$1" ;;
  update)
    if [[ -n $image ]]; then
      for look in "$@"; do
        make "$image" "$look" > /dev/null
      done
    fi
    clean "$@"
    ;;
esac
