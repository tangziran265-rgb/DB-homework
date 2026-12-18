#!/usr/bin/env bash
set -euo pipefail
: "${BASE:?}" "${PGDATA:?}"
mode=${1:-PTRACK}
[[ $mode == FULL || $mode == PTRACK ]]
mkdir -p "$BASE/checkpoint_notes"
date -Is >"$BASE/checkpoint_notes/last_start"
gs_probackup backup -B "$BASE/backups" --instance=campus -p "$PGPORT" -d campus -b "$mode" -E "$BASE/checkpoint_notes" --stream -j 2
gs_probackup show -B "$BASE/backups" --instance=campus
# 归档保留 7 天，过期清单须与保留全备链及其起点核对。
find "$BASE/wal" -type f -mtime +7 -print > "$BASE/logs/expired_wal.list"
