# wl-copy stays behind to serve the clipboard, so it must not hold these pipes open.
cliphist decode "$1" | wl-copy >/dev/null 2>&1
