IFS= read -r password

# Profiles are named after the SSID, as NetworkManager names its own.
# shellcheck disable=SC2153  # NetworkPanel.qml sets NETWORK_SSID in the environment.
connection_uuid=$(nmcli -g connection.uuid connection show "$NETWORK_SSID" 2>/dev/null | head -n 1)
created=false
if [ -z "$connection_uuid" ]; then
    nmcli connection add type wifi con-name "$NETWORK_SSID" ifname "$NETWORK_IFACE" ssid "$NETWORK_SSID" wifi-sec.key-mgmt "$NETWORK_KEY_MGMT" >/dev/null
    connection_uuid=$(nmcli -g connection.uuid connection show "$NETWORK_SSID" 2>/dev/null | head -n 1)
    created=true
fi
if [ -z "$connection_uuid" ]; then
    printf 'Could not prepare the Wi-Fi profile.\n' >&2
    exit 1
fi

# Through stdin, so the password never appears on a command line. A known network that
# still has its password arrives here without one.
if [ -n "$password" ]; then
    printf 'set wifi-sec.psk %s\nsave persistent\nquit\n' "$password" | nmcli connection edit uuid "$connection_uuid" >/dev/null 2>&1
fi
unset password

status=0
if [ -n "$NETWORK_BSSID" ]; then
    nmcli --wait 25 connection up uuid "$connection_uuid" ifname "$NETWORK_IFACE" ap "$NETWORK_BSSID" || status=$?
else
    nmcli --wait 25 connection up uuid "$connection_uuid" ifname "$NETWORK_IFACE" || status=$?
fi

# Don't keep a profile, and possibly a mistyped password, for a network that never connected.
if [ "$status" -ne 0 ] && [ "$created" = true ]; then
    nmcli connection delete uuid "$connection_uuid" >/dev/null 2>&1 || true
fi
exit "$status"
