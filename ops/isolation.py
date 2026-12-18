from app.db import pool
import threading,json,time
def conn():
    c=pool.raw_connection()
    c.connection.autocommit=True
    return c
A,B,C=conn(),conn(),conn()
a,b,c=A.cursor(),B.cursor(),C.cursor()
def read(cur,q):
    cur.execute(q);return cur.fetchall()
c.execute("create table if not exists teaching.lock_lab(id integer primary key,v integer)")
def reset():
    c.execute('delete from teaching.lock_lab')
    c.execute('insert into teaching.lock_lab values(1,1),(2,1)')
out={}
for level in ('read committed','repeatable read','serializable'):
    reset()
    start='begin isolation level '+level
    a.execute(start)
    info={'effective':read(a,'show transaction_isolation')[0][0]}
    b.execute('begin')
    b.execute("update teaching.lock_lab set v=2 where id=1")
    q="select sum(v),count(*) from teaching.lock_lab"
    info['uncommitted']=read(a,q)
    b.execute("insert into teaching.lock_lab values(3,1)")
    b.execute("commit")
    info['committed']=read(a,q)
    a.execute('rollback')
    a.execute(start);b.execute(start)
    q2='select v from teaching.lock_lab where id=2'
    read(a,q2);read(b,q2)
    a.execute("update teaching.lock_lab set v=v-1 where id=2");a.execute('commit')
    try:
        b.execute("update teaching.lock_lab set v=v-1 where id=2");b.execute("commit")
        info['unguarded']=read(c,q2)
    except Exception as e: info['unguarded']=e.pgcode;b.execute('rollback')
    out[level]=info
reset()
for cur,i in [(a,1),(b,2)]:
    cur.execute('begin')
    cur.execute(f'update teaching.lock_lab set v=v+1 where id={i}')
def wait(cur,i):
    try:cur.execute(f'update teaching.lock_lab set v=v+1 where id={i}');cur.execute('commit')
    except Exception as e:out['deadlock']=e.pgcode;cur.execute('rollback')
x=threading.Thread(target=wait,args=(a,2));x.start();time.sleep(.08)
out['locks']=read(c,"select pid,locktype,mode,granted,transactionid::text from pg_locks where locktype='transactionid' and pid is not null")
wait(b,1);x.join()
for cur in (a,b):
    cur.execute('begin');read(cur,'select id from teaching.lock_lab order by id for update');cur.execute('commit')
out['ordered']='both committed'
print(json.dumps(out,default=str))
