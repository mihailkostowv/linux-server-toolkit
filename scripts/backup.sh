#!/usr/bin/env bash
# Creates compressed, dated backups of the given directories and deletes old ones.
set -euo pipefail

BACKUP_DIR="${BACKUP_DIR:-/var/backups/server}"
KEEP_DAYS="${KEEP_DAYS:-7}"
SOURCES=("$@")
[[ ${#SOURCES[@]} -gt 0 ]] || SOURCES=(/etc /home)

log() { printf '[%s] backup: %s\n' "$(date '+%F %T')" "$*"; }

mkdir -p "$BACKUP_DIR"
archive="$BACKUP_DIR/backup-$(hostname)-$(date '+%Y%m%d-%H%M%S')-$$.tar.gz"
trap 'rm -f "$archive"; log "failed, partial archive removed"' ERR

log "archiving ${SOURCES[*]} -> $archive"
tar --create --gzip --file "$archive" --absolute-names --warning=no-file-changed "${SOURCES[@]}"
tar --list --gzip --file "$archive" > /dev/null
trap - ERR
log "verified $(du -h "$archive" | cut -f1) archive"

deleted=$(find "$BACKUP_DIR" -name 'backup-*.tar.gz' -mtime +"$KEEP_DAYS" -print -delete | wc -l)
log "removed $deleted backups older than $KEEP_DAYS days"
