IFS= read -r password

# shellcheck disable=SC2153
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

# the PSK goes in as one argument: `nmcli connection edit` would read it as editor
# commands, where a newline in the password starts a new command. It is briefly
# visible in this process's argv, which only matters with other local users.
if [ -n "$password" ]; then
    nmcli connection modify uuid "$connection_uuid" wifi-sec.psk "$password" >/dev/null 2>&1 || status=$?
fi
unset password

if [ "${status:-0}" -ne 0 ]; then
    printf 'Could not save the Wi-Fi password.\n' >&2
    [ "$created" = true ] && nmcli connection delete uuid "$connection_uuid" >/dev/null 2>&1
    exit "$status"
fi

status=0
if [ -n "$NETWORK_BSSID" ]; then
    nmcli --wait 25 connection up uuid "$connection_uuid" ifname "$NETWORK_IFACE" ap "$NETWORK_BSSID" || status=$?
else
    nmcli --wait 25 connection up uuid "$connection_uuid" ifname "$NETWORK_IFACE" || status=$?
fi

if [ "$status" -ne 0 ] && [ "$created" = true ]; then
    nmcli connection delete uuid "$connection_uuid" >/dev/null 2>&1 || true
fi
exit "$status"
