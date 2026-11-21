export LC_ALL=C

nm_running=$(nmcli -g RUNNING general 2>/dev/null)
if [ "$nm_running" != "running" ]; then
    printf 'error|NetworkManager unavailable or stopped\n'
    exit 1
fi

wifi_radio=$(nmcli -g WIFI radio 2>/dev/null | head -n 1)
device_status=$(nmcli --terse --escape no --fields DEVICE,TYPE,STATE device status 2>/dev/null)
wifi_device=$(printf '%s\n' "$device_status" | awk -F: '$2 == "wifi" && $3 ~ /^connected/ { print $1; exit }')
if [ -z "$wifi_device" ]; then
    wifi_device=$(printf '%s\n' "$device_status" | awk -F: '$2 == "wifi" { print $1; exit }')
fi
ethernet_device=$(printf '%s\n' "$device_status" | awk -F: '$2 == "ethernet" && $3 ~ /^connected/ { print $1; exit }')
if [ -z "$ethernet_device" ]; then
    ethernet_device=$(printf '%s\n' "$device_status" | awk -F: '$2 == "ethernet" { print $1; exit }')
fi

wifi_state=""
wifi_connection=""
wifi_signal=""
wifi_ip=""
if [ -n "$wifi_device" ]; then
    wifi_state=$(printf '%s\n' "$device_status" | awk -F: -v dev="$wifi_device" '$1 == dev && $2 == "wifi" { print $3; exit }')
    wifi_connection=$(nmcli -g GENERAL.CONNECTION device show "$wifi_device" 2>/dev/null | head -n 1)
    wifi_signal=$(nmcli --terse --escape no --fields IN-USE,SIGNAL device wifi list --rescan no ifname "$wifi_device" 2>/dev/null | awk -F: '$1 == "*" { print $2; exit }')
    wifi_ip=$(nmcli -g IP4.ADDRESS device show "$wifi_device" 2>/dev/null | head -n 1 | cut -d/ -f1)
fi

ethernet_state=""
ethernet_connection=""
ethernet_ip=""
if [ -n "$ethernet_device" ]; then
    ethernet_state=$(printf '%s\n' "$device_status" | awk -F: -v dev="$ethernet_device" '$1 == dev && $2 == "ethernet" { print $3; exit }')
    ethernet_connection=$(nmcli -g GENERAL.CONNECTION device show "$ethernet_device" 2>/dev/null | head -n 1)
    ethernet_ip=$(nmcli -g IP4.ADDRESS device show "$ethernet_device" 2>/dev/null | head -n 1 | cut -d/ -f1)
fi

connectivity=$(nmcli -g CONNECTIVITY general 2>/dev/null | head -n 1)
saved_wifi=$(nmcli --terse --escape no --fields TYPE,NAME connection show 2>/dev/null | awk '/^802-11-wireless:/ { sub(/^[^:]*:/, ""); printf "%s\t", $0 }')
printf 'wifi_radio|%s\n' "${wifi_radio:-unknown}"
printf 'wifi_device|%s\n' "$wifi_device"
printf 'wifi_state|%s\n' "$wifi_state"
printf 'wifi_connection|%s\n' "$wifi_connection"
printf 'wifi_signal|%s\n' "$wifi_signal"
printf 'wifi_ip|%s\n' "$wifi_ip"
printf 'ethernet_device|%s\n' "$ethernet_device"
printf 'ethernet_state|%s\n' "$ethernet_state"
printf 'ethernet_connection|%s\n' "$ethernet_connection"
printf 'ethernet_ip|%s\n' "$ethernet_ip"
printf 'connectivity|%s\n' "${connectivity:-unknown}"
printf 'saved_wifi|%s\n' "$saved_wifi"
