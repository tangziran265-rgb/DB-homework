#!/usr/bin/env bash
# 在独立实验库初始化业务及测试身份，应用口令只写入本机。
set -euo pipefail
umask 077
: "${BASE:?}" "${PGPORT:?}"
gs=(gsql -p "$PGPORT" -v ON_ERROR_STOP=1)
"${gs[@]}" -d postgres -f sql/00_database.sql
gs+=(-d campus)
for f in sql/0[1-5]*sql;do "${gs[@]}" -1 -v students=4000 -v sessions=5 -f "$f";done
for f in sql/06*sql sql/07*sql sql/10*sql;do "${gs[@]}" -f "$f";done
echo "Ba7_$(openssl rand -hex 12)" >"$BASE/.bench"
echo "CREATE USER labrunner WITH PASSWORD '$(cat "$BASE/.bench")';" | "${gs[@]}"
"${gs[@]}" -c 'GRANT USAGE ON SCHEMA registry,teaching,affairs,public TO labrunner;GRANT SELECT,UPDATE,INSERT,DELETE ON ALL TABLES IN SCHEMA registry,teaching,affairs,public TO labrunner;GRANT INDEX ON teaching.attendance TO labrunner;GRANT CREATE ON SCHEMA teaching TO labrunner;'
python ops/roles.py
"${gs[@]}" -f sql/11_grant_service.sql
sed -i -E '/^host .*127.0.0.1/s/trust$/md5/; /^host .*::1/s/trust$/reject/' "$PGDATA/pg_hba.conf"
gs_ctl reload -D "$PGDATA"
