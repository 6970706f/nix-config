export LC_ALL=C

awk -F: '/^model name/ { sub(/^[[:space:]]+/, "", $2); print "cpu_model|" $2; exit }' /proc/cpuinfo
awk '/^cpu MHz/ { total += $4; count++ } END { if (count > 0) printf "cpu_mhz|%.0f\n", total/count }' /proc/cpuinfo
printf 'cores|%s\n' "$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)"
awk '{ printf "load|%s|%s|%s\n", $1,$2,$3 }' /proc/loadavg
awk '{ printf "uptime|%.0f\n", $1 }' /proc/uptime
ps -e --no-headers 2>/dev/null | wc -l | awk '{ printf "processes|%s\n", $1 }'

df -Pk / 2>/dev/null | awk 'NR == 2 { printf "disk|%s|%s|%s|%s\n", $2,$3,$5,$4 }'

# filesystems on real block devices; df already folds bind mounts such as /nix/store into
# their source. mount|device|type|total|used|available|use%|mountpoint (which may have spaces)
df -PkT -x tmpfs -x devtmpfs -x efivarfs -x squashfs -x overlay -x ramfs 2>/dev/null |
awk 'NR > 1 && $1 ~ /^\/dev\// && !seen[$1]++ {
    mount=$7; for (i=8; i<=NF; i++) mount=mount " " $i;
    printf "mount|%s|%s|%s|%s|%s|%s|%s\n", $1,$2,$3,$4,$5,$6,mount
}'

# bytes read and written so far by every whole disk (partitions, loop, ram and zram devices
# left out so nothing is counted twice); the shell turns two readings into a rate
total_read=0
total_written=0
for stat in /sys/block/*/stat; do
    device=${stat%/stat}
    device=${device##*/}
    case "$device" in loop* | ram* | zram* | dm-* | md*) continue ;; esac
    read -r _ _ sectors_read _ _ _ sectors_written _ < "$stat" || continue
    total_read=$((total_read + sectors_read * 512))
    total_written=$((total_written + sectors_written * 512))
done
printf 'diskio|%s|%s\n' "$total_read" "$total_written"

ps -eo pid=,comm=,%cpu=,%mem=,rss= --sort=-pcpu 2>/dev/null |
awk 'NR <= 5 {
    pid=$1; cpu=$(NF-2); mem=$(NF-1); rss=$NF; name="";
    for (i=2; i<=NF-3; i++) name=name (name == "" ? "" : " ") $i;
    printf "cpu_proc|%s|%s|%s|%s|%s\n", pid,name,cpu,mem,rss
}'

ps -eo pid=,comm=,%cpu=,%mem=,rss= --sort=-pmem 2>/dev/null |
awk 'NR <= 5 {
    pid=$1; cpu=$(NF-2); mem=$(NF-1); rss=$NF; name="";
    for (i=2; i<=NF-3; i++) name=name (name == "" ? "" : " ") $i;
    printf "mem_proc|%s|%s|%s|%s|%s\n", pid,name,cpu,mem,rss
}'
