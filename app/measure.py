"""仅在课程实验库运行。首次使用两个空白教学班，原有选退历史不删除。"""
import time, json, statistics, concurrent.futures as cf, threading, os
from collections import Counter
from .db import engine,pool,cache,cached,text,transaction,query
now=time.perf_counter
def batch(n,workers,fn):
    gate=threading.Event()
    def task(i):
        gate.wait()
        start=now()
        try: code=fn(i)
        except Exception as err:
            code=type(err).__name__
            if i==0:print(str(err)[:200])
        return code,round((now()-start)*1000,3)
    with cf.ThreadPoolExecutor(max_workers=workers) as ex:
        futures=[ex.submit(task,i) for i in range(n)]
        start=now();gate.set()
        rows=[f.result() for f in futures]
        sec=now()-start
    ms=sorted(t for _,t in rows)
    return dict(n=n,seconds=round(sec,4),qps=round(n/sec,2),p50=ms[n//2],p95=ms[int(n*.95)-1],maximum=max(ms),codes=dict(Counter(c for c,_ in rows)))
def select(e):
    with e.connect() as db:
        return db.execute(text("select id from course where id=1")).scalar()
@transaction
def readcourse():
    return query("select id,name,credits from course where id=1")
def timed(f,n):
    s=now()
    for _ in range(n): f()
    return round((now()-s)*1000/n,4)
@transaction
def fail(kind):
    assert query("select choose_course(3900,2) rc")[0]["rc"]==0
    if kind=='network':raise ConnectionError('断连注入')
    query('select 1/0')
@transaction
def state():
    return query("select seats,(select count(*) from enrollment where term_id=20271 and student_id=3900) n,(select count(*) from workload where student_id=3900) w from offering where id=2")
def run():
    out={}
    direct=engine(True)
    for label,eng in [('direct',direct),('pool',pool)]:
        select(eng)
        out[label]=batch(100,50,lambda i:select(eng))
    key='campus:course:1'
    cached(key,readcourse)
    out['read_ms']=[timed(readcourse,200),timed(lambda:cached(key,readcourse),200)]
    out['before']=state()
    for kind in ('network','database'):
        try:fail(kind)
        except Exception as err:out[kind]=[type(err).__name__,state()]
    # 基线在执行校验前抢班次锁。改进后仅在扣余量时获取。相同班次、相同学生、相同连接池。
    for mode in ['early','late']:
        with pool.begin() as db:
            base=db.execute(text('select seats from offering where id=2')).scalar()
            assert base==100
        def choose(i):
            with pool.begin() as db:
                if mode=='early':db.execute(text("select id from offering where id=2 for update"))
                return db.execute(text('select choose_course(:i,2)'),{'i':i+1}).scalar()
        out[mode]=batch(500,500,choose)
        with pool.begin() as db:
            count=db.execute(text("select count(*) from enrollment where term_id=20271 and offering_id=2 and state='选课'")).scalar()
            left=db.execute(text("select seats from offering where id=2")).scalar()
            out[mode]['audit']=[count,left,count+left==base and left>=0]
            db.execute(text("update enrollment set state='退课',dropped=current_timestamp where term_id=20271 and offering_id=2 and state='选课'"))
    out['improve_pct']=round((out['late']['qps']/out['early']['qps']-1)*100,2)
    print(json.dumps(out,ensure_ascii=False,indent=2,default=str))
if __name__=='__main__':run()
