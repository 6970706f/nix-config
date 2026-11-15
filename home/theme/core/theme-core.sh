# theme-core: the theme manager's controller. It alone writes the global mode and runs the
# adapters; front ends (themectl, quickshell) only call it.
#
#   theme-core get            print the current mode
#   theme-core set <mode>     store <mode>, then apply it through every adapter
#   theme-core toggle         same as set, with the opposite of the current mode
#   theme-core apply          run every adapter again with the current mode (after a rebuild)
#
# set/toggle/apply print "mode<TAB><mode>", then one "<adapter><TAB><status><TAB><detail>" line
# per adapter. Exit status: 0 when no adapter failed, 2 when one did, 1 when nothing was changed.
#
# From Nix: THEME_STATE_DIR, THEME_DEFAULT, THEME_PALETTES (dir of <mode>.json) and
# THEME_ADAPTERS (registry, one "<name><TAB><timeout><TAB><command>" line per adapter).

modes=(dark light)
state_file=$THEME_STATE_DIR/current
lock_file=$THEME_STATE_DIR/lock
log_file=$THEME_STATE_DIR/log
log_keep=500
errors=""

# a reader that goes away (closed terminal, `| head`) must not stop the adapters halfway
trap '' PIPE
trap 'rm -f "$errors"' EXIT

log() {
    { printf '%s [%s] %s\n' "$(date '+%F %T')" "$$" "$*" >> "$log_file"; } 2> /dev/null
}

# one line of the report on stdout
emit() {
    local IFS=$'\t'
    printf '%s\n' "$*" 2> /dev/null
}

fail() {
    echo "theme-core: $*" >&2
    log "error: $*"
    exit 1
}

is_mode() {
    local mode
    for mode in "${modes[@]}"; do
        [[ $1 == "$mode" ]] && return 0
    done
    return 1
}

stored_mode() {
    local mode=""
    if [[ -r $state_file ]]; then
        read -r mode < "$state_file"
    fi
    echo "$mode"
}

current_mode() {
    local mode
    mode=$(stored_mode)
    if is_mode "$mode"; then
        echo "$mode"
    else
        echo "$THEME_DEFAULT"
    fi
}

# rename over the old file, so readers never see a half-written mode
store_mode() {
    local tmp
    tmp=$(mktemp "$state_file.XXXXXX") || fail "cannot write in $THEME_STATE_DIR"
    if ! { printf '%s\n' "$1" > "$tmp" && mv -f "$tmp" "$state_file"; }; then
        rm -f "$tmp"
        fail "cannot save the mode to $state_file"
    fi
}

# adapter exit codes, see README.md
status_name() {
    case $1 in
        0) echo applied ;;
        10) echo unchanged ;;
        11) echo pending ;;
        12) echo skipped ;;
        *) echo failed ;;
    esac
}

# each adapter runs on its own, with a time limit: one failing never stops the others
run_adapters() {
    local mode=$1 palette=$THEME_PALETTES/$1.json failures=0
    local name limit command output code status detail

    errors=$(mktemp "$THEME_STATE_DIR/stderr.XXXXXX") || fail "cannot write in $THEME_STATE_DIR"
    while IFS=$'\t' read -r name limit command; do
        [[ -n $name ]] || continue
        code=0
        output=$(THEME_MODE=$mode THEME_PALETTE=$palette timeout "$limit" "$command" "$mode" 2> "$errors") || code=$?
        status=$(status_name "$code")
        detail=$(tail -n 1 <<< "$output")
        if [[ $code -eq 124 ]]; then
            detail="timed out after ${limit}s"
        elif [[ $status == failed && -z $detail ]]; then
            detail="exit code $code"
        fi
        [[ $status == failed ]] && failures=$((failures + 1))

        log "adapter $name: $status${detail:+ ($detail)}"
        if [[ -s $errors ]]; then
            sed "s/^/    $name: /" "$errors" >> "$log_file"
        fi
        emit "$name" "$status" "$detail"
    done < "$THEME_ADAPTERS"

    return $((failures > 0 ? 2 : 0))
}

trim_log() {
    local lines
    lines=$(wc -l < "$log_file")
    if ((lines > log_keep * 2)); then
        tail -n "$log_keep" "$log_file" > "$log_file.tmp" && mv -f "$log_file.tmp" "$log_file"
    fi
}

# set, toggle and apply hold the lock from reading the mode to the last adapter, so two
# requests close together run one after the other and the last one wins everywhere
change_mode() {
    local request=$1 mode

    mkdir -p "$THEME_STATE_DIR" || fail "cannot create $THEME_STATE_DIR"
    exec {lock}> "$lock_file" || fail "cannot open $lock_file"
    flock -w 120 "$lock" || fail "another theme change is still running"

    case $request in
        toggle)
            if [[ $(current_mode) == dark ]]; then mode=light; else mode=dark; fi
            ;;
        apply)
            mode=$(current_mode)
            ;;
        *)
            mode=$request
            ;;
    esac

    # rewritten only when it differs, so watchers (quickshell) aren't woken for nothing
    if [[ $(stored_mode) != "$mode" ]]; then
        store_mode "$mode"
    fi
    log "$request: $mode"
    emit mode "$mode"

    run_adapters "$mode"
    local result=$?
    trim_log
    return "$result"
}

case ${1:-} in
    get)
        current_mode
        ;;
    set)
        is_mode "${2:-}" || fail "unknown mode '${2:-}' (expected: ${modes[*]})"
        change_mode "$2"
        ;;
    toggle | apply)
        change_mode "$1"
        ;;
    *)
        fail "usage: theme-core get | set <dark|light> | toggle | apply"
        ;;
esac
