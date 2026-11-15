# theme adapter for Vesktop: keeps one Vencord theme in its themes folder holding the
# mode's CSS, and has that theme enabled. Switching modes only rewrites the file; Vencord
# watches the folder, so an open window restyles at once.

mode=$1
themes=$VESKTOP_CONFIG/themes
file=$themes/$VESKTOP_THEME_FILE
settings=$VESKTOP_CONFIG/settings/settings.json

wanted=$VESKTOP_THEMES/$mode.css
if [[ ! -f $wanted ]]; then
    echo "no Vesktop theme for $mode"
    exit 1
fi

# atomic replace, in the same folder: Vencord must never load half a stylesheet
write_atomic() {
    local tmp
    tmp=$(mktemp "$1.XXXXXX") || return 1
    if ! { cat > "$tmp" && mv -f "$tmp" "$1"; }; then
        rm -f "$tmp"
        return 1
    fi
}

changed=false
if ! cmp -s "$wanted" "$file"; then
    mkdir -p "$themes"
    if ! write_atomic "$file" < "$wanted"; then
        echo "cannot write $file"
        exit 1
    fi
    changed=true
fi

# Chromium's SingletonLock names the running instance as <host>-<pid>
running() {
    local lock pid
    lock=$(readlink "$VESKTOP_CONFIG/SingletonLock" 2> /dev/null) || return 1
    pid=${lock##*-}
    [[ $pid =~ ^[0-9]+$ ]] && tr '\0' ' ' < "/proc/$pid/cmdline" 2> /dev/null | grep -q Vesktop
}

# Vencord fills in whatever settings a partial file leaves out, so a missing one is {}
saved='{}'
if [[ -s $settings ]]; then
    saved=$(< "$settings")
fi
if ! enabled=$(jq --arg file "$VESKTOP_THEME_FILE" '.enabledThemes // [] | index($file) != null' <<< "$saved"); then
    echo "Vencord's settings.json is not valid JSON; not touching it"
    exit 1
fi

if [[ $enabled != true ]]; then
    # an open Vesktop keeps its settings in memory and would write over an edit
    if running; then
        echo "enable \"Theme Manager\" once in Settings > Vencord > Themes (or close Vesktop and run themectl again)"
        exit 1
    fi
    if ! updated=$(jq --arg file "$VESKTOP_THEME_FILE" '.enabledThemes = ((.enabledThemes // []) + [$file])' <<< "$saved") \
        || ! mkdir -p "$(dirname "$settings")" \
        || ! printf '%s\n' "$updated" | write_atomic "$settings"; then
        echo "cannot enable the theme in $settings"
        exit 1
    fi
    echo "$mode theme, once Vesktop starts"
    exit 11
fi

if [[ $changed == false ]]; then
    echo "$mode theme"
    exit 10
fi
if running; then
    echo "$mode theme"
    exit 0
fi
echo "$mode theme, once Vesktop starts"
exit 11
