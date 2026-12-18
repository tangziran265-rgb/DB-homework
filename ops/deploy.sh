#!/usr/bin/env bash
# 在 openEuler aarch64 的独立 omm 账号下执行。新目录安装，已有实例不重复初始化。
set -euo pipefail
umask 077
export BASE=${BASE:-$HOME/campus96}
mkdir -p "$BASE"/{app,wal,logs,backups,compat}
cd "$BASE"
[[ ! -e data && ! -e app/bin/gaussdb ]]
curl -fsSL https://opengauss.obs.cn-south-1.myhuaweicloud.com/5.0.0/arm/openGauss-5.0.0-openEuler-64bit.tar.bz2 -o og.tar.bz2
echo 'b69e48577dda3f8edd97fd48f1562042ecee4c6b6c78388cdb27dcb0ce1b4c94  og.tar.bz2'|sha256sum -c -
tar -xjf og.tar.bz2 -C app
if [[ ! -e /usr/lib64/libreadline.so.7 ]];then ln -s /usr/lib64/libreadline.so.8 compat/libreadline.so.7;fi
echo "export BASE=$BASE" >env.sh
cat >>env.sh <<'EOF'
export GAUSSHOME=$BASE/app PGDATA=$BASE/data PGPORT=15696 PGDATABASE=campus
export PATH=$GAUSSHOME/bin:$BASE/venv/bin:$PATH
export LD_LIBRARY_PATH=$GAUSSHOME/lib:$GAUSSHOME/lib/postgresql:$GAUSSHOME/lib/krb5:$BASE/compat
export GAUSSLOG=$BASE/logs
EOF
source env.sh
echo "Ga5_$(openssl rand -hex 12)" >.admin
gs_initdb --nodename=campus96 -D "$PGDATA" --encoding=UTF8 --locale=C -w "Ga5_$(openssl rand -hex 12)"
cat >> data/postgresql.conf <<EOF
port=15696
listen_addresses='127.0.0.1'
max_connections=65
max_process_memory=2GB
shared_buffers=128MB
work_mem=4MB
maintenance_work_mem=32MB
cstore_buffers=16MB
wal_buffers=8MB
wal_level=hot_standby
enable_incremental_checkpoint=off
enable_cbm_tracking=on
archive_mode=on
archive_command='cp -n %p $BASE/wal/%f'
log_min_duration_statement=200
password_encryption_type=1
EOF
gs_ctl start -D "$PGDATA" -Z single_node -l "$BASE/logs/db"
echo "alter role omm password '$(cat .admin)';"|gsql -p "$PGPORT" -d postgres -v ON_ERROR_STOP=1
gs_probackup init -B "$BASE/backups"
gs_probackup add-instance -B "$BASE/backups" -D "$PGDATA" --instance=campus
