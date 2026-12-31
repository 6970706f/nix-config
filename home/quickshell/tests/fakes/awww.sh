# awww without a daemon: remembers the image in $QS_FAKE_STATE/wallpaper
case "$1" in
    query)
        image=$(cat "$QS_FAKE_STATE/wallpaper" 2>/dev/null || echo "$HOME/Pictures/Wallpapers/wall-3.png")
        echo ": HEADLESS-1: 1920x1080, scale: 1, currently displaying: image: $image"
        ;;
    img)
        echo "$2" > "$QS_FAKE_STATE/wallpaper"
        echo "awww img $2" >> "$QS_FAKE_STATE/calls"
        ;;
esac
