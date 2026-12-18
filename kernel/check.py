from engine import Store,Busy
from time import perf_counter
from concurrent.futures import ThreadPoolExecutor
import json
db=Store()
t=perf_counter()
with db.transaction() as tx:
    for i in range(10000):tx.insert(i,{'points':i})
ms=(perf_counter()-t)*1000
try:
    with db.transaction() as tx:
        tx.update(1,{'points':99})
        tx.delete(1)
        tx.insert(1,0)
        raise ValueError('rollback')
except ValueError:pass
def reader(key):
    try:
        with db.transaction() as r:return r.get(key)['points']
    except Busy:return 'blocked'
with db.transaction() as tx:
    assert tx.get(1)=={'points':1}
    with ThreadPoolExecutor(2) as ex:
        results=list(ex.map(reader,[1,2]))
    assert results==['blocked',2]
    tx.update(1,{'points':77})
    tx.delete(3)
assert reader(1)==77
try:reader(3)
except KeyError:pass
else:raise AssertionError()
print(json.dumps(dict(rows=10000,pages=len(db.pages),insert_ms=ms,concurrency=results,rollback=True,update=True,delete=True)))
