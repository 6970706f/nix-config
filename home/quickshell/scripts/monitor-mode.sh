# monitor-mode [OUTPUT MODE SCALE [POSITION]]
# Changes one monitor until the session ends; without arguments, back to the configured modes.
if [ "$#" -eq 0 ]; then
  exec hyprctl reload
fi

output="$1"
mode="$2"
scale="$3"
position="${4:-auto}"
exec hyprctl eval "hl.monitor({ output = \"$output\", mode = \"$mode\", position = \"$position\", scale = $scale })"
