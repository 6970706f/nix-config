# Connects to a Wi-Fi network. The password comes on stdin (one line, empty when there is
# none); everything else in the environment:
#   NETWORK_IFACE, NETWORK_SSID
#   NETWORK_UUID         the saved profile to use; empty creates one
#   NETWORK_BSSID        a specific access point, may be empty
#   NETWORK_KEY_MGMT     wpa-psk, sae, or empty for an open network
#   NETWORK_HIDDEN       yes when the network doesn't announce its name
#   NETWORK_AUTOCONNECT  yes or no; empty keeps what the profile has
# A profile created here is deleted again when it doesn't connect. SIGTERM cancels.
IFS= read -r password || true

uuid="$NETWORK_UUID"
created=false
if [ -z "$uuid" ]; then
    settings=(802-11-wireless.hidden "${NETWORK_HIDDEN:-no}" connection.autoconnect no)
    [ -n "$NETWORK_KEY_MGMT" ] && settings+=(wifi-sec.key-mgmt "$NETWORK_KEY_MGMT")
    # "Connection 'NAME' (UUID) successfully added."; NAME can hold parentheses too
    # shellcheck disable=SC2153
    added=$(nmcli connection add type wifi con-name "$NETWORK_SSID" ifname "$NETWORK_IFACE" ssid "$NETWORK_SSID" "${settings[@]}")
    uuid=$(printf '%s\n' "$added" | sed -n 's/.*(\([0-9a-f]\{8\}-[0-9a-f-]\{27\}\)) successfully added.*/\1/p')
    created=true
fi
if [ -z "$uuid" ]; then
    printf 'Could not prepare the Wi-Fi profile.\n' >&2
    exit 1
fi

discard() {
    if [ "$created" = true ]; then
        nmcli connection delete uuid "$uuid" >/dev/null 2>&1 || true
    fi
}

# the PSK goes in as one argument: `nmcli connection edit` would read it as editor
# commands, where a newline in the password starts a new command. It is briefly
# visible in this process's argv, which only matters with other local users.
if [ -n "$password" ]; then
    status=0
    nmcli connection modify uuid "$uuid" wifi-sec.psk "$password" >/dev/null 2>&1 || status=$?
    if [ "$status" -ne 0 ]; then
        unset password
        discard
        printf 'Could not save the Wi-Fi password.\n' >&2
        exit "$status"
    fi
fi
unset password

target=(uuid "$uuid" ifname "$NETWORK_IFACE")
[ -n "$NETWORK_BSSID" ] && target+=(ap "$NETWORK_BSSID")

# in the background, so the trap runs while nmcli waits
cancelled=false
nmcli --wait 25 connection up "${target[@]}" &
up=$!
trap 'cancelled=true; kill "$up" 2>/dev/null || true' TERM
status=0
wait "$up" || status=$?
trap - TERM

if [ "$cancelled" = true ]; then
    nmcli connection down uuid "$uuid" >/dev/null 2>&1 || true
    discard
    exit 143
fi
if [ "$status" -ne 0 ]; then
    discard
    exit "$status"
fi

if [ -n "$NETWORK_AUTOCONNECT" ]; then
    nmcli connection modify uuid "$uuid" connection.autoconnect "$NETWORK_AUTOCONNECT" >/dev/null 2>&1 || true
fi
