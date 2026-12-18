"""Astore 行存，比较语句快照、事务快照、长读和版本积累。"""
from app.db import pool
import json,time,statistics
conn=[pool.raw_connection() for _ in range(2)]
for c in conn:c.connection.autocommit=True
a,b=[c.cursor() for c in conn]
def read(c,q):
    c.execute(q);return c.fetchall()
def timed(c,q):
    start=time.perf_counter();res=read(c,q)
    return [round((time.perf_counter()-start)*1000,3),res[0][0]]
def cost():
    return [timed(b,"select sum(v) from teaching.version_lab")[0] for _ in range(5)]
q='select v,ctid::text,xmin::text,xmax::text from teaching.version_lab where id=1'
b.execute('create table teaching.version_lab(id int primary key,v int) with (orientation=row,storage_type=astore)')
b.execute('insert into teaching.version_lab select i,0 from generate_series(1,20000) g(i)')
data={}
for mode in ['read committed','repeatable read']:
    a.execute('begin isolation level '+mode)
    initial=read(a,q)
    b.execute('update teaching.version_lab set v=v+1 where id=1')
    later=read(a,q)
    a.execute('commit')
    data[mode]=[initial,later,read(a,q)]
for n in [0,4,12]:
    a.execute('begin isolation level repeatable read')
    first=timed(a,'select sum(v) from teaching.version_lab')
    for _ in range(n):b.execute('update teaching.version_lab set v=v+1')
    data['versions_'+str(n)]=dict(snapshot=first,after=timed(a,'select sum(v) from teaching.version_lab'),fresh=timed(b,'select sum(v) from teaching.version_lab'),ms=cost(),bytes=read(b,"select pg_relation_size('teaching.version_lab')")[0][0])
    b.execute('vacuum teaching.version_lab')
    data['versions_'+str(n)]['held_vacuum_ms']=cost()
    a.execute('commit')
    b.execute('vacuum teaching.version_lab')
    data['versions_'+str(n)]['released_vacuum_ms']=cost()
print(json.dumps(data,default=str,indent=2))
