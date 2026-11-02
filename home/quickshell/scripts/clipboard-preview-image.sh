umask 077
mkdir -p "$2" && cliphist decode "$1" > "$3"
