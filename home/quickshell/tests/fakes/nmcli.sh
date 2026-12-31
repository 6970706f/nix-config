# A NetworkManager that only exists in $QS_FAKE_STATE, for qs-test: the shell's own scripts
# talk to it through this nmcli. State files (a missing one means the default):
#   nm        running, or anything else for a stopped service
#   wifi      present, or absent for a machine without a Wi-Fi card
#   radio     enabled or disabled
#   active    the SSID in use
#   cable     connected or disconnected
#   profiles  UUID<tab>AUTOCONNECT<tab>SSID<tab>PSK, one saved network per line
#   calls     every change that was asked for, without passwords
state=$QS_FAKE_STATE
get() { cat "$state/$1" 2>/dev/null || printf '%s\n' "$2"; }
put() { printf '%s\n' "$2" > "$state/$1"; }
changed() { printf '%s\n' "$*" >> "$state/calls"; }

fields=""
words=()
while (($#)); do
    case "$1" in
        --terse) ;;
        --escape | --wait) shift ;;
        --fields | -g) fields=$2; shift ;;
        *) words+=("$1") ;;
    esac
    shift
done
set -- "${words[@]}"

if [[ $(get nm running) != running ]]; then
    [[ ${1:-} == monitor ]] && exec sleep infinity
    echo "Error: NetworkManager is not running." >&2
    exit 8
fi

networks() {
    [[ $(get wifi present) == present && $(get radio enabled) == enabled ]] || return 0
    local active signal frequency security ssid mark
    active=$(get active "Home 5G")
    while IFS='|' read -r ssid signal frequency security; do
        mark=" "
        [[ $ssid == "$active" ]] && mark="*"
        case "$fields" in
            IN-USE,SIGNAL) printf '%s:%s\n' "$mark" "$signal" ;;
            *) printf '%s:AA\\:BB\\:CC\\:00\\:11\\:%s:%s:%s:%s MHz:%s\n' "$mark" "$signal" "$ssid" "$signal" "$frequency" "$security" ;;
        esac
    done <<< "Home 5G|92|5180|WPA3
Home|64|2437|WPA2
VIVO-7F2A|58|2412|WPA2
Corner Bakery|41|2462|
NET_301_5G|37|5745|WPA2
Apt 42|14|2437|WPA1 WPA2"
}

profiles() {
    get profiles $'11111111-1111-1111-1111-111111111111\tyes\tHome 5G\tsecret-one\n22222222-2222-2222-2222-222222222222\tno\tHome\tsecret-two' | grep . || true
}

profile() { # UUID COLUMN
    profiles | awk -F'\t' -v uuid="$1" -v column="$2" '$1 == uuid { print $column }'
}

rewrite() { # UUID COLUMN VALUE
    local next
    next=$(profiles | awk -F'\t' -v OFS='\t' -v uuid="$1" -v column="$2" -v value="$3" '$1 == uuid { $column = value } { print }')
    put profiles "$next"
}

wifi_state() {
    if [[ $(get radio enabled) != enabled ]]; then
        echo unavailable
    elif [[ -n $(get active "Home 5G") ]]; then
        echo connected
    else
        echo disconnected
    fi
}

case "$*" in
    general)
        case "$fields" in
            RUNNING) echo running ;;
            CONNECTIVITY) if [[ $(wifi_state) == connected || $(get cable disconnected) == connected ]]; then echo full; else echo none; fi ;;
        esac
        ;;
    radio) get radio enabled ;;
    "radio wifi "*)
        if [[ $3 == on ]]; then put radio enabled; else put radio disabled; fi
        changed "$*"
        ;;
    "device status")
        [[ $(get wifi present) == present ]] && echo "wlan0:wifi:$(wifi_state)"
        echo "eth0:ethernet:$(get cable disconnected)"
        echo "lo:loopback:connected (externally)"
        ;;
    "device show wlan0")
        active=$(get active "Home 5G")
        [[ $(wifi_state) == connected ]] || exit 0
        case "$fields" in
            GENERAL.CONNECTION) echo "$active" ;;
            GENERAL.CON-UUID) profiles | awk -F'\t' -v ssid="$active" '$3 == ssid { print $1; exit }' ;;
            IP4.ADDRESS) echo "192.168.0.24/24" ;;
            CAPABILITIES.SPEED) echo "866 Mb/s" ;;
        esac
        ;;
    "device show eth0")
        [[ $(get cable disconnected) == connected ]] || exit 0
        case "$fields" in
            GENERAL.CONNECTION) echo "Wired connection 1" ;;
            GENERAL.CON-UUID) echo "99999999-9999-9999-9999-999999999999" ;;
            IP4.ADDRESS) echo "192.168.0.30/24" ;;
            CAPABILITIES.SPEED) echo "1000 Mb/s" ;;
        esac
        ;;
    "device wifi list"*) networks ;;
    "device disconnect wlan0") put active ""; changed "$*" ;;
    "device disconnect eth0") put cable disconnected; changed "$*" ;;
    "device connect eth0") put cable connected; changed "$*" ;;
    "connection show") profiles | awk -F'\t' '{ print "802-11-wireless:" $1 }'; echo "802-3-ethernet:99999999-9999-9999-9999-999999999999" ;;
    "connection show "*)
        shift 2
        for uuid in "$@"; do
            printf '%s\n%s\n%s\n\n' "$uuid" "$(profile "$uuid" 2)" "$(profile "$uuid" 3)"
        done
        ;;
    "connection add "*)
        ssid=""
        while (($#)); do [[ $1 == ssid ]] && ssid=$2; shift; done
        uuid=$(printf '%08d-3333-3333-3333-333333333333' "$RANDOM")
        put profiles "$(profiles; printf '%s\tno\t%s\t' "$uuid" "$ssid")"
        changed "connection add $ssid"
        echo "Connection '$ssid' ($uuid) successfully added."
        ;;
    "connection modify uuid "*" wifi-sec.psk "*) rewrite "$4" 4 "$6"; changed "connection modify psk" ;;
    "connection modify uuid "*" connection.autoconnect "*) rewrite "$4" 2 "$6"; changed "connection modify autoconnect $6" ;;
    "connection up uuid "*)
        uuid=$4
        put active ""
        # long enough to see the shell say that it's connecting
        sleep "$(get delay 0.3)" &
        wait $!
        if [[ $(profile "$uuid" 4) == wrongpassword ]]; then
            echo "Error: Connection activation failed: Secrets were required, but not provided." >&2
            exit 4
        fi
        put active "$(profile "$uuid" 3)"
        changed "connection up $(profile "$uuid" 3)"
        ;;
    "connection down uuid "*) put active ""; changed "connection down" ;;
    "connection delete uuid "*)
        [[ $(get active "Home 5G") == "$(profile "$4" 3)" ]] && put active ""
        changed "connection delete $(profile "$4" 3)"
        put profiles "$(profiles | awk -F'\t' -v uuid="$4" '$1 != uuid')"
        ;;
    monitor) touch "$state/calls"; exec tail -n 0 -f "$state/calls" ;;
    *) echo "fake nmcli: not handled: $*" >&2; exit 2 ;;
esac
