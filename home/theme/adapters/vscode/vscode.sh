# theme adapter for VS Code: sets the keys VSCODE_THEMES has for the mode in the user
# settings.json, leaving every other setting alone. VS Code reloads that file by itself,
# so an open window switches right away; a closed one picks the theme up when it starts.

mode=$1
settings=$VSCODE_SETTINGS

if ! wanted=$(jq -e --arg mode "$mode" '.[$mode]' "$VSCODE_THEMES"); then
    echo "no VS Code theme for $mode"
    exit 1
fi
theme=$(jq -r '."workbench.colorTheme"' <<< "$wanted")

# still the read-only link from before home/vscode made the file writable
if [[ -L $settings ]]; then
    echo "settings.json is a read-only link; run a rebuild first"
    exit 1
fi

current='{}'
if [[ -s $settings ]]; then
    current=$(< "$settings")
fi
if ! merged=$(jq --argjson wanted "$wanted" '. + $wanted' <<< "$current"); then
    echo "settings.json is not plain JSON (comments?); not touching it"
    exit 1
fi

if [[ $(jq -S . <<< "$current") == "$(jq -S . <<< "$merged")" ]]; then
    echo "$theme"
    exit 10
fi

mkdir -p "$(dirname "$settings")"
tmp=$(mktemp "$settings.XXXXXX")
if ! { printf '%s\n' "$merged" > "$tmp" && mv -f "$tmp" "$settings"; }; then
    rm -f "$tmp"
    echo "cannot write $settings"
    exit 1
fi

if pgrep -u "$(id -u)" -x code > /dev/null; then
    echo "$theme"
    exit 0
fi
echo "$theme, once VS Code starts"
exit 11
