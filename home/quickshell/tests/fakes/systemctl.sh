# Stands in for systemctl and loginctl, so no test can suspend or power off the machine it runs
# on. $QS_FAKE_STATE/refuse makes the next call fail.
echo "$(basename "$0") $*" >> "$QS_FAKE_STATE/calls"
if [[ -e $QS_FAKE_STATE/refuse ]]; then
    rm "$QS_FAKE_STATE/refuse"
    echo "Call to $1 failed: not supported here" >&2
    exit 1
fi
