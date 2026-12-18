"""同一班次的批量入口。按学号排序，减少连接往返和交叉锁定。"""
from .db import pool,text
def batch_enroll(offer,students):
    if len(students)>20 or len(students)!=len(set(students)):raise ValueError("每批至多20个独立请求")
    if not students:return {}
    params={'o':offer}
    placeholders=[]
    for k,s in enumerate(sorted(students)):
        name='id'+str(k)
        params[name]=s
        placeholders.append('(cast(:'+name+' as bigint))')
    sql='select sid,choose_course(sid,:o) from (select sid from (values '+','.join(placeholders)+') a(sid) order by sid) b'
    with pool.begin() as c:
        return dict(c.execute(text(sql),params).fetchall())
