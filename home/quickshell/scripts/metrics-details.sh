export LC_ALL=C

awk -F: '/^model name/ { sub(/^[[:space:]]+/, "", $2); print "cpu_model|" $2; exit }' /proc/cpuinfo
awk '/^cpu MHz/ { total += $4; count++ } END { if (count > 0) printf "cpu_mhz|%.0f\n", total/count }' /proc/cpuinfo
printf 'cores|%s\n' "$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)"
awk '{ printf "load|%s|%s|%s\n", $1,$2,$3 }' /proc/loadavg
awk '{ printf "uptime|%.0f\n", $1 }' /proc/uptime
ps -e --no-headers 2>/dev/null | wc -l | awk '{ printf "processes|%s\n", $1 }'

df -Pk / 2>/dev/null | awk 'NR == 2 { printf "disk|%s|%s|%s\n", $2,$3,$5 }'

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
