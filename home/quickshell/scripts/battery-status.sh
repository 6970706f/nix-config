for battery in /sys/class/power_supply/*; do
    [ -r "$battery/type" ] || continue
    [ "$(cat "$battery/type")" = "Battery" ] || continue
    capacity=$(cat "$battery/capacity" 2>/dev/null || printf 0)
    status=$(cat "$battery/status" 2>/dev/null || printf Unknown)
    model=$(cat "$battery/model_name" 2>/dev/null || basename "$battery")
    printf '%s|%s|%s\n' "$capacity" "$status" "$model"
    exit
done
