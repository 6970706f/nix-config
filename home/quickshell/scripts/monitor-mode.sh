if [ "$#" -eq 0 ]; then
  exec hyprctl reload
fi

output="$1"
mode="$2"
scale="$3"
exec hyprctl eval "hl.monitor({ output = \"$output\", mode = \"$mode\", position = \"auto\", scale = $scale })"
