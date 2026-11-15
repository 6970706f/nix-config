# theme adapter for GTK: puts the mode's Flat-Remix variant and light/dark preference in
# dconf, which running GTK3 apps follow at once, and in the files apps read when they start:
# gtk-3.0 and gtk-4.0 settings.ini, .gtkrc-2.0 and the gtk-4.0 stylesheet links that make
# GTK4/libadwaita apps use the theme. The files are Home Manager's version plus the theme.

mode=$1

if ! wanted=$(jq -e --arg mode "$mode" '.[$mode]' "$GTK_THEMES"); then
    echo "no GTK theme for $mode"
    exit 1
fi
theme=$(jq -r .theme <<< "$wanted")
scheme=$(jq -r .colorScheme <<< "$wanted")
source=$GTK_THEME_DIR/$theme
if [[ ! -d $source/gtk-3.0 ]]; then
    echo "$theme is not installed"
    exit 1
fi

changed=false

# rewrites $1 with stdin when the content differs, replacing it in one rename
write_file() {
    local content tmp
    content=$(cat)
    if [[ -f $1 && ! -L $1 && $(< "$1") == "$content" ]]; then
        return 0
    fi
    mkdir -p "$(dirname "$1")" || return 1
    tmp=$(mktemp "$1.XXXXXX") || return 1
    if ! { printf '%s\n' "$content" > "$tmp" && mv -f "$tmp" "$1"; }; then
        rm -f "$tmp"
        return 1
    fi
    changed=true
}

link() {
    local tmp
    if [[ $(readlink "$2") == "$1" ]]; then
        return 0
    fi
    mkdir -p "$(dirname "$2")" || return 1
    tmp=$2.theme-manager.$$
    ln -sfn "$1" "$tmp" && mv -fT "$tmp" "$2" || return 1
    changed=true
}

# Home Manager's file, then the theme lines (both settings.ini have a single [Settings])
with_theme() {
    cat "$1"
    shift
    printf '%s\n' "$@"
}

# The files carry no light/dark preference: GTK reads it from them only at startup, so an
# app opened in dark mode would keep it and switch to the light theme's dark variant. Each
# variant is light or dark by itself; the preference lives in dconf's color-scheme.
# Process substitution, not a pipe: write_file and link must run in this shell to set $changed.
if ! {
    write_file "$GTK_CONFIG/gtk-3.0/settings.ini" < <(with_theme "$GTK3_BASE" "gtk-theme-name=$theme") \
        && write_file "$GTK_CONFIG/gtk-4.0/settings.ini" < <(with_theme "$GTK4_BASE" "gtk-theme-name=$theme") \
        && write_file "$GTK2_RC" < <(with_theme "$GTK2_BASE" "gtk-theme-name = \"$theme\"") \
        && link "$source/gtk-4.0/gtk.css" "$GTK_CONFIG/gtk-4.0/gtk.css" \
        && link "$source/gtk-4.0/gtk-dark.css" "$GTK_CONFIG/gtk-4.0/gtk-dark.css" \
        && link "$source/gtk-4.0/assets" "$GTK_CONFIG/gtk-4.0/assets"
}; then
    echo "cannot write the GTK settings in $GTK_CONFIG"
    exit 1
fi

# dconf goes through the session bus; activation at boot can run before there is one
bus=/run/user/$(id -u)/bus
if [[ -z ${DBUS_SESSION_BUS_ADDRESS:-} && -S $bus ]]; then
    export DBUS_SESSION_BUS_ADDRESS=unix:path=$bus
fi
interface=/org/gnome/desktop/interface
live=true
if [[ $(dconf read "$interface/gtk-theme") != "'$theme'" || $(dconf read "$interface/color-scheme") != "'$scheme'" ]]; then
    if dconf write "$interface/gtk-theme" "'$theme'" && dconf write "$interface/color-scheme" "'$scheme'"; then
        changed=true
    else
        live=false
    fi
fi

if [[ $changed == false ]]; then
    echo "$theme"
    exit 10
fi
# open GTK3 apps restyle from dconf; GTK4/libadwaita ones read their stylesheet and, with
# no settings portal running, the preference only when they start
if [[ $live == true ]]; then
    echo "$theme; open GTK4 apps once reopened"
    exit 0
fi
echo "$theme, for GTK apps started from now on"
exit 11
