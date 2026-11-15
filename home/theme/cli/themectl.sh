# themectl: terminal front end of the theme manager. It only parses arguments and
# formats theme-core's report; the mode and the adapters belong to theme-core.

usage() {
    cat << 'EOF'
Usage: themectl <command>

  light    switch every app to the light theme
  dark     switch every app to the dark theme
  toggle   switch to the other theme
  status   print the current theme

Log: ~/.local/state/theme-manager/log
EOF
}

# turns theme-core's tab-separated report into one line per adapter
report() {
    local name status detail adapters=0
    while IFS=$'\t' read -r name status detail; do
        if [[ $name == mode ]]; then
            echo "Theme: $status"
            continue
        fi
        adapters=$((adapters + 1))
        printf '  %-12s %-10s %s\n' "$name" "$status" "$detail"
    done
    if ((adapters == 0)); then
        echo "  no adapters registered"
    fi
}

change() {
    theme-core "$@" | report
    local code=${PIPESTATUS[0]}
    if ((code == 2)); then
        echo "Some adapters failed; see the log for details." >&2
    fi
    return "$code"
}

case ${1:-} in
    light | dark)
        change set "$1"
        ;;
    toggle)
        change toggle
        ;;
    status)
        theme-core get
        ;;
    -h | --help | help)
        usage
        ;;
    *)
        usage >&2
        exit 64
        ;;
esac
