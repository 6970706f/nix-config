# What wallpaper-gray and wallpaper-thumbnails share; default.nix puts it at the top of both.
# Copies of the wallpapers, in $cache. The copy of /a/b.jpg is <cache>/<variant>/a/b.jpg.<extension>,
# with the date of the original: another date means it has changed. They don't expire.

up_to_date() { # COPY IMAGE
  [[ -f $1 && -f $2 && ! $1 -nt $2 && ! $1 -ot $2 ]]
}

# COMMAND makes the copy from stdin to stdout. Not from the path, because ImageMagick gives some
# characters in file names a meaning
make_copy() { # COPY IMAGE COMMAND…
  local copy="$1" image="$2" date new
  shift 2
  mkdir -p "$(dirname "$copy")"
  new=$(mktemp "$cache/.new.XXXXXX") || return 1
  date=$(stat -L -c %y "$image" 2> /dev/null)
  if ! { "$@" < "$image" > "$new" && touch -d "$date" "$new" && mv "$new" "$copy"; } 2> /dev/null; then
    rm -f "$new"
    return 1
  fi
}

# deletes the copies whose picture is gone or has changed, and those of any other VARIANT
clean() { # VARIANT…
  local folder copy image
  [[ -d $cache ]] || return 0
  for folder in "$cache"/*/; do
    [[ " $* " == *" $(basename "$folder") "* ]] || rm -rf "$folder"
  done
  while IFS= read -r -d '' copy; do
    image="${copy#"$cache"/*/}"
    up_to_date "$copy" "/${image%.*}" || rm -f "$copy"
  done < <(find "$cache" -mindepth 2 -type f -print0)
  # what an interrupted run left
  find "$cache" -maxdepth 1 -name '.new.*' -mmin +10 -delete
}

