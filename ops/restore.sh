#!/usr/bin/env bash
# 只允许空的新目录，三个表空间全部映射到副本。参数为备份号、副本名、端口和可选目标时间。
set -euo pipefail
: "${BASE:?}" "${PGDATA:?}"
id=$1; label=$2; port=$3; target=${4:-}
[[ $label =~ ^trial[a-z0-9]+$ && $port =~ ^15[7-9][0-9]{2}$ ]]
dst="$BASE/$label"
mkdir -m 700 "$dst"
mkdir -m 700 "$dst/notes"
maps=("--external-mapping=$BASE/checkpoint_notes=$dst/notes")
for sp in campus_online campus_normal campus_archive; do
  mkdir -m 700 "$dst/$sp"
  maps+=(-T "$PGDATA/pg_location/$sp=$dst/$sp")
done
start=$(date +%s%3N)
gs_probackup restore -B "$BASE/backups" --instance=campus -i "$id" -D "$dst/db" "${maps[@]}" -j 2
for link in "$dst"/db/pg_tblspc/*; do
  [[ $(readlink -f "$link") == "$dst/"* ]] || exit 4
  sp=$(basename "$(readlink -f "$link")")
  [[ -d "$dst/db/pg_location/$sp" && -L $link ]]
  ln -sfn "$dst/db/pg_location/$sp" "$link"
done
sed -i "s/^port=.*/port=$port/" "$dst/db/postgresql.conf"
cat >> "$dst/db/postgresql.conf" <<EOF
port=$port
archive_mode=off
archive_command=''
enable_cbm_tracking=off
listen_addresses='127.0.0.1'
EOF
if [[ -n $target ]]; then
cat >"$dst/db/recovery.conf" <<EOF
restore_command = 'cp $BASE/wal/%f %p'
recovery_target_time = '$target'
recovery_target_inclusive = true
EOF
fi
gs_ctl start -D "$dst/db" -Z single_node -l "$dst/start.log"
gsql -d campus -p "$port" -v ON_ERROR_STOP=1 -c "select count(*) as active_rows,sum(student_id) as student_sum from teaching.enrollment where term_id=20271 and state='选课';"
gsql -d campus -p "$port" -v ON_ERROR_STOP=1 -c 'select * from public.pitr_marker order by id;'
echo "restore_ms=$(($(date +%s%3N)-start))"
