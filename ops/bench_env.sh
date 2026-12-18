# 从仓库根目录运行。实验用户需具备独立实验表和索引的创建权。
set -eu
mkdir -p results
export PYTHONPATH=.
python -m app.measure >results/throughput.json
python -m ops.compare >results/queries.json
python -m ops.isolation >results/isolation.json
python -m kernel.mvcc >results/mvcc.json
