# wallpaper-thumbnails HEIGHT IMAGE…: small copies for the carousel, which would take seconds to open
# the originals. Makes the ones that are missing, deletes the outdated ones of any picture and prints
# the path of each IMAGE's thumbnail and when it was made, both ending in a null byte.
# The variant (see wallpaper-copies) is the height.

cache="${XDG_CACHE_HOME:-$HOME/.cache}/quickshell-desktop/wallpaper-thumbnails"
height="$1"
shift

# a few at a time and one thread for each, so the rest of the desktop doesn't notice
workers=4
export MAGICK_THREAD_LIMIT=1

running=0
for image in "$@"; do
  copy="$cache/$height$image.jpg"
  if ! up_to_date "$copy" "$image"; then
    ((++running > workers)) && wait -n
    # only the first frame; with jpeg:size, a large JPEG is already read at a fraction of its size
    make_copy "$copy" "$image" magick -define "jpeg:size=$((height * 4))x$((height * 2))" "-[0]" \
      -resize "x$height>" -background black -alpha remove -strip -quality 90 jpg:- &
  fi
done
wait

clean "$height"
copies=()
for image in "$@"; do
  copy="$cache/$height$image.jpg"
  [[ -f $copy ]] && copies+=("$copy")
done
if ((${#copies[@]})); then
  stat --printf '%n\0%Z\0' "${copies[@]}"
fi
