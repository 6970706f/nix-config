# theme adapter for Fluxer: keeps one theme in a folder that Fluxer's theme library
# watches, holding the mode's CSS. Switching modes only rewrites the file; Fluxer reloads a
# watched folder's files on change, so an open window restyles at once. Importing the
# folder and enabling the theme is done once in Fluxer; its library is not edited here.

mode=$1
themes=$FLUXER_CONFIG/themes
file=$themes/$FLUXER_THEME_FILE

# Fluxer creates its config folder on first start
if [[ ! -d $FLUXER_CONFIG ]]; then
    echo "Fluxer not installed"
    exit 12
fi

wanted=$FLUXER_THEMES/$mode.css
if [[ ! -f $wanted ]]; then
    echo "no Fluxer theme for $mode"
    exit 1
fi

# atomic replace, in the same folder: Fluxer must never load half a stylesheet
write_atomic() {
    local tmp
    tmp=$(mktemp "$1.XXXXXX") || return 1
    if ! { cat > "$tmp" && mv -f "$tmp" "$1"; }; then
        rm -f "$tmp"
        return 1
    fi
}

# Chromium's SingletonLock names the running instance as <host>-<pid>
running() {
    local lock pid
    lock=$(readlink "$FLUXER_CONFIG/SingletonLock" 2> /dev/null) || return 1
    pid=${lock##*-}
    [[ $pid =~ ^[0-9]+$ ]] && tr '\0' ' ' < "/proc/$pid/cmdline" 2> /dev/null | grep -qi fluxer
}

if cmp -s "$wanted" "$file"; then
    echo "$mode theme"
    exit 10
fi

first=false
[[ -e $file ]] || first=true
if ! mkdir -p "$themes" || ! write_atomic "$file" < "$wanted"; then
    echo "cannot write $file"
    exit 1
fi

if [[ $first == true ]]; then
    echo "$mode theme; import $themes once in Fluxer (Settings > Appearance > Themes) and enable \"Theme Manager\""
    exit 11
fi
if running; then
    echo "$mode theme"
    exit 0
fi
echo "$mode theme, once Fluxer starts"
exit 11
