# theme adapter for Spotifast: keeps one palette file in its themes folder holding the
# mode's colors, and has that file selected as Spotifast's theme. Switching modes only
# rewrites the file; `spotifast reload-themes` makes an open window take it at once,
# without stopping playback.

mode=$1
themes=$SPOTIFAST_CONFIG/themes
file=$themes/$SPOTIFAST_THEME_FILE
settings=$SPOTIFAST_CONFIG/settings.json

if ! wanted=$(jq -e --arg mode "$mode" '.[$mode]' "$SPOTIFAST_THEMES"); then
    echo "no Spotifast palette for $mode"
    exit 1
fi

# atomic replace: Spotifast watches the folder and must never read half a palette
write_atomic() {
    local tmp
    tmp=$(mktemp "$1.XXXXXX") || return 1
    if ! { printf '%s\n' "$2" > "$tmp" && mv -f "$tmp" "$1"; }; then
        rm -f "$tmp"
        return 1
    fi
}

changed=false
current=""
if [[ -s $file ]]; then
    current=$(jq -S . "$file" 2> /dev/null)
fi
if [[ $current != "$(jq -S . <<< "$wanted")" ]]; then
    mkdir -p "$themes"
    if ! write_atomic "$file" "$wanted"; then
        echo "cannot write $file"
        exit 1
    fi
    changed=true
fi

# true when a running Spotifast took the command; it never starts the app
reload() {
    spotifast reload-themes > /dev/null 2>&1
}

# Spotifast only writes settings.json once a setting changes, and fills in whatever a
# partial file leaves out, so a missing one is the same as {}
saved='{}'
if [[ -s $settings ]]; then
    saved=$(< "$settings")
fi
if ! selected=$(jq -r '.custom_theme // ""' <<< "$saved"); then
    echo "settings.json is not valid JSON; not touching it"
    exit 1
fi

if [[ $selected != "$SPOTIFAST_THEME_FILE" ]]; then
    # an open Spotifast keeps its settings in memory and would write over an edit
    if reload; then
        echo "choose \"${SPOTIFAST_THEME_FILE%.json}\" once in Settings > Appearance > Theme (or close Spotifast and run themectl again)"
        exit 1
    fi
    if ! updated=$(jq --arg file "$SPOTIFAST_THEME_FILE" '.custom_theme = $file' <<< "$saved") \
        || ! write_atomic "$settings" "$updated"; then
        echo "cannot select the theme in $settings"
        exit 1
    fi
    echo "$mode palette, once Spotifast starts"
    exit 11
fi

if [[ $changed == false ]]; then
    echo "$mode palette"
    exit 10
fi
if reload; then
    echo "$mode palette"
    exit 0
fi
echo "$mode palette, once Spotifast starts"
exit 11
