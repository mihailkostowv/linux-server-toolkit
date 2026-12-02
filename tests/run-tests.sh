#!/usr/bin/env bash
# Runs backup.sh and healthcheck.sh in a temporary directory and checks their behaviour.
# Assertions are passed as strings and evaluated later by check().
# shellcheck disable=SC2016,SC2034
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

passed=0
failed=0
pass() { printf 'PASS  %s\n' "$1"; passed=$((passed + 1)); }
fail() { printf 'FAIL  %s\n' "$1"; failed=$((failed + 1)); }
check() { if eval "$2"; then pass "$1"; else fail "$1"; fi; }

mkdir -p "$WORK/source/nested"
echo "config" > "$WORK/source/app.conf"
echo "data" > "$WORK/source/nested/data.txt"

BACKUP_DIR="$WORK/backups" "$ROOT/scripts/backup.sh" "$WORK/source" > "$WORK/backup.log" 2>&1
check "backup exits successfully" '[[ $? -eq 0 ]]'
archive=$(find "$WORK/backups" -name 'backup-*.tar.gz' | head -n 1)
check "backup creates an archive" '[[ -n "$archive" ]]'
check "archive contains the source files" 'tar -tzf "$archive" 2>/dev/null | grep -q "nested/data.txt"'

touch -d '10 days ago' "$WORK/backups/backup-old-20000101-000000.tar.gz"
BACKUP_DIR="$WORK/backups" KEEP_DAYS=7 "$ROOT/scripts/backup.sh" "$WORK/source" > "$WORK/backup.log" 2>&1
check "backups older than KEEP_DAYS are deleted" '[[ ! -e "$WORK/backups/backup-old-20000101-000000.tar.gz" ]]'
check "recent backups are kept" '[[ $(find "$WORK/backups" -name "backup-*.tar.gz" | wc -l) -eq 2 ]]'

BACKUP_DIR="$WORK/backups" "$ROOT/scripts/backup.sh" "$WORK/missing" > "$WORK/backup.log" 2>&1
check "backup fails when a source is missing" '[[ $? -ne 0 ]]'
check "failed backup leaves no partial archive" '[[ $(find "$WORK/backups" -name "backup-*.tar.gz" | wc -l) -eq 2 ]]'

DISK_LIMIT=101 MEM_LIMIT=101 SERVICES="" "$ROOT/scripts/healthcheck.sh" > "$WORK/health.log"
check "health check reports disk and memory" 'grep -q "disk" "$WORK/health.log" && grep -q "memory" "$WORK/health.log"'
check "health check passes disk and memory under the limits" '! grep -E "FAIL +(disk|memory)" "$WORK/health.log"'

DISK_LIMIT=0 MEM_LIMIT=0 SERVICES="" "$ROOT/scripts/healthcheck.sh" > "$WORK/health.log"
check "health check exits non-zero when limits are exceeded" '[[ $? -ne 0 ]]'
check "health check marks exceeded limits as FAIL" 'grep -q "FAIL" "$WORK/health.log"'

printf '\n%d passed, %d failed\n' "$passed" "$failed"
[[ $failed -eq 0 ]]
