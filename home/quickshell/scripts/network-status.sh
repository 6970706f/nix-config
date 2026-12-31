# One `key|value` line per fact about NetworkManager, for services/Network.
export LC_ALL=C

nm_running=$(nmcli -g RUNNING general 2>/dev/null)
if [ "$nm_running" != "running" ]; then
    printf 'error|NetworkManager unavailable or stopped\n'
    exit 1
fi

wifi_radio=$(nmcli -g WIFI radio 2>/dev/null | head -n 1)
device_status=$(nmcli --terse --escape no --fields DEVICE,TYPE,STATE device status 2>/dev/null)

# the connected device of a type, or else any device of it
device_of() {
    printf '%s\n' "$device_status" | awk -F: -v type="$1" '
        $2 == type && $3 ~ /^connected/ { print $1; found = 1; exit }
        $2 == type && first == "" { first = $1 }
        END { if (!found && first != "") print first }'
}
state_of() {
    printf '%s\n' "$device_status" | awk -F: -v dev="$1" '$1 == dev { print $3; exit }'
}
device_field() {
    nmcli -g "$2" device show "$1" 2>/dev/null | head -n 1
}

wifi_device=$(device_of wifi)
ethernet_device=$(device_of ethernet)

wifi_state=""
wifi_connection=""
wifi_uuid=""
wifi_signal=""
wifi_ip=""
wifi_speed=""
if [ -n "$wifi_device" ]; then
    wifi_state=$(state_of "$wifi_device")
    wifi_connection=$(device_field "$wifi_device" GENERAL.CONNECTION)
    wifi_uuid=$(device_field "$wifi_device" GENERAL.CON-UUID)
    wifi_signal=$(nmcli --terse --escape no --fields IN-USE,SIGNAL device wifi list --rescan no ifname "$wifi_device" 2>/dev/null | awk -F: '$1 == "*" { print $2; exit }')
    wifi_ip=$(device_field "$wifi_device" IP4.ADDRESS | cut -d/ -f1)
    wifi_speed=$(device_field "$wifi_device" CAPABILITIES.SPEED)
fi

ethernet_state=""
ethernet_connection=""
ethernet_ip=""
ethernet_speed=""
if [ -n "$ethernet_device" ]; then
    ethernet_state=$(state_of "$ethernet_device")
    ethernet_connection=$(device_field "$ethernet_device" GENERAL.CONNECTION)
    ethernet_ip=$(device_field "$ethernet_device" IP4.ADDRESS | cut -d/ -f1)
    ethernet_speed=$(device_field "$ethernet_device" CAPABILITIES.SPEED)
fi

connectivity=$(nmcli -g CONNECTIVITY general 2>/dev/null | head -n 1)
printf 'wifi_radio|%s\n' "${wifi_radio:-unknown}"
printf 'wifi_device|%s\n' "$wifi_device"
printf 'wifi_state|%s\n' "$wifi_state"
printf 'wifi_connection|%s\n' "$wifi_connection"
printf 'wifi_uuid|%s\n' "$wifi_uuid"
printf 'wifi_signal|%s\n' "$wifi_signal"
printf 'wifi_ip|%s\n' "$wifi_ip"
printf 'wifi_speed|%s\n' "$wifi_speed"
printf 'ethernet_device|%s\n' "$ethernet_device"
printf 'ethernet_state|%s\n' "$ethernet_state"
printf 'ethernet_connection|%s\n' "$ethernet_connection"
printf 'ethernet_ip|%s\n' "$ethernet_ip"
printf 'ethernet_speed|%s\n' "$ethernet_speed"
printf 'connectivity|%s\n' "${connectivity:-unknown}"

# saved Wi-Fi profiles, one `saved|UUID<tab>AUTOCONNECT<tab>SSID` line each. A profile's name is
# usually its SSID but doesn't have to be, so the SSID is read from the profile itself. nmcli
# separates the profiles with an empty line.
mapfile -t wifi_profiles < <(nmcli --terse --escape no --fields TYPE,UUID connection show 2>/dev/null | awk -F: '$1 == "802-11-wireless" { print $2 }')
if [ "${#wifi_profiles[@]}" -gt 0 ]; then
    nmcli --escape no -g connection.uuid,connection.autoconnect,802-11-wireless.ssid connection show "${wifi_profiles[@]}" 2>/dev/null |
        awk -v RS= -F'\n' '{ printf "saved|%s\t%s\t%s\n", $1, $2, $3 }'
fi
