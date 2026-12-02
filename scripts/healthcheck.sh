#!/usr/bin/env bash
# Checks disk, memory, load and required services; exits non-zero if anything is unhealthy.
set -uo pipefail

DISK_LIMIT="${DISK_LIMIT:-85}"
MEM_LIMIT="${MEM_LIMIT:-90}"
read -ra SERVICES <<< "${SERVICES:-ssh cron}"

status=0
report() { printf '%-8s %s\n' "$1" "$2"; [[ $1 == FAIL ]] && status=1; }

while read -r usage mount; do
  pct=${usage%\%}
  if (( pct >= DISK_LIMIT )); then report FAIL "disk $mount at $usage"; else report OK "disk $mount at $usage"; fi
done < <(df --output=pcent,target -x tmpfs -x devtmpfs -x squashfs -x overlay | tail -n +2)

mem=$(free | awk '/^Mem:/ { printf "%d", ($2 - $7) * 100 / $2 }')
if (( mem >= MEM_LIMIT )); then report FAIL "memory at ${mem}%"; else report OK "memory at ${mem}%"; fi

cores=$(nproc)
load=$(cut -d' ' -f1 /proc/loadavg)
if awk -v l="$load" -v c="$cores" 'BEGIN { exit !(l > c) }'; then
  report FAIL "load $load on $cores cores"
else
  report OK "load $load on $cores cores"
fi

if command -v systemctl &>/dev/null && [[ -d /run/systemd/system ]]; then
  for service in "${SERVICES[@]}"; do
    if systemctl is-active --quiet "$service"; then report OK "service $service"; else report FAIL "service $service"; fi
  done
fi

exit $status
