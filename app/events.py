"""事务发件箱和 Redis Streams。按消费组独立确认，崩溃遗留消息超过 60 秒自动接管。"""
from .db import cache,query,transaction,redis
import json,sys,time,socket,os
stream="campus:changes"
targets={'teaching':'teaching.study_copy','affairs':'affairs.affairs_copy'}
@transaction
def send():
    rows=query('select id,payload from outbox where sent is null order by id limit 20 for update')
    for r in rows:
        cache.xadd(stream,{'id':r['id'],'body':json.dumps(r['payload'])})
        query('update outbox set sent=current_timestamp where id=:i',i=r['id'])
    return len(rows)

@transaction
def consume(group,msg):
    dest=targets[group]
    body=msg['body'];s=json.loads(body)['student_id'];i=int(msg['id'])
    query('select id from student where id=:s for update',s=s)
    if query('select 1 from inbox where consumer_name=:c and event_id=:i',c=group,i=i):return 'duplicate'
    query('insert into inbox values(:c,:i,current_timestamp)',c=group,i=i)
    rows=query(f'select event_id from {dest} where student_id=:s',s=s)
    if not rows:query(f'insert into {dest} values(:s,:i,cast(:b as jsonb))',s=s,i=i,b=body)
    elif rows[0]['event_id']<i:query(f'update {dest} set event_id=:i,payload=cast(:b as jsonb) where student_id=:s',s=s,i=i,b=body)
    return 'processed'

def worker(group):
    if group not in targets:raise ValueError(group)
    name=socket.gethostname()+str(os.getpid())
    try:cache.xgroup_create(stream,group,id='0',mkstream=True)
    except redis.ResponseError as e:
        if 'BUSYGROUP' not in str(e):raise
    while True:
        rows=cache.xautoclaim(stream,group,name,60000,'0-0',count=10)[1]
        if not rows:
            batch=cache.xreadgroup(group,name,{stream:'>'},count=10,block=2000)
            if not batch:continue
            rows=batch[0][1]
        for key,msg in rows:
            try:
                consume(group,msg)
                cache.xack(stream,group,key)
            except Exception as err: print(key,type(err).__name__,flush=True)
if __name__=='__main__':
    if sys.argv[1]=='send':
        while True:
            if not send():time.sleep(1)
    else:worker(sys.argv[1])
