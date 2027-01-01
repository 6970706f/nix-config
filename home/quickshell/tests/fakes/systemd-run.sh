# Stands in for systemd-run, as there's no user manager in the sandbox: it runs the command
# itself and notes it in $QS_FAKE_STATE/apart, if it was asked for the way the launcher has to.
options=" "
while [[ $# -gt 0 && $1 != -- ]]; do
    options+="$1 "
    shift
done
shift
for option in --user --scope --expand-environment=no; do
    [[ $options == *" $option "* ]] || { echo "systemd-run: $option is missing" >&2; exit 1; }
done
echo "$(basename "$1") ${*:2}" >> "$QS_FAKE_STATE/apart"
exec "$@"
