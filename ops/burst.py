from app.burst import batch_enroll,pool,text
from concurrent.futures import ThreadPoolExecutor
from time import perf_counter
from collections import Counter
from threading import Event
import json
gate=Event()
def run(i):
    gate.wait()
    results=batch_enroll(2,range(1001+i*20,1021+i*20))
    return results,round(1000*(perf_counter()-start),3)
with pool.connect() as c:assert c.execute(text('select seats from offering where id=2')).scalar()==100
with ThreadPoolExecutor(25) as ex:
    tasks=[ex.submit(run,i) for i in range(25)]
    start=perf_counter()
    gate.set()
    data=[f.result() for f in tasks]
    sec=perf_counter()-start
counts=Counter(v for d,_ in data for v in d.values())
latency=sorted(t for d,t in data for _ in d)
with pool.begin() as c:
    rows=c.execute(text("select count(*) from enrollment where term_id=20271 and offering_id=2 and state='选课'")).scalar()
    seats=c.execute(text("select seats from offering where id=2")).scalar()
    assert rows==counts[0] and rows+seats==100 and seats>=0
    c.execute(text("update enrollment set state='退课',dropped=current_timestamp where term_id=20271 and offering_id=2 and state='选课'"))
print(json.dumps(dict(n=len(latency),groups=25,qps=500/sec,p95=latency[474],maximum=max(latency),codes=counts,rows=rows,seats=seats)))
