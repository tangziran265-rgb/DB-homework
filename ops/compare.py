"""采集业务查询及计划，记录目标时延、扫描节点和索引收益。"""
from app.db import pool,text
import time,json,pathlib
out=pathlib.Path('results')
sqls={
 'history':"select * from v_transcript where student_id=202 order by term_id",
 'class_rank':"select s.id,b.gpa,rank() over(order by b.gpa desc) from student s join study u on s.id=u.student_id join standing b on b.study_id=u.id where s.cohort_id=1 and b.term_id=20262",
 'graduation':"select m.college_id,avg(g.qualified::int) from graduation g join study s on g.study_id=s.id join major m on m.id=s.major_id group by 1",
 'prune_old':"select count(*) from attendance where term_id::varchar='20262' and state='迟到'",
 'prune_new':"select count(*) from attendance where term_id=20262 and state='迟到'",
 'rewrite_old':"select s.id,(select count(*) from attendance a join enrollment e on e.term_id=a.term_id and a.enrollment_id=e.id where e.student_id=s.id and a.state='缺勤') from student s where s.id<=100 order by s.id",
 'rewrite_new':"select s.id,count(a.id) from student s left join enrollment e on e.student_id=s.id left join attendance a on a.term_id=e.term_id and a.enrollment_id=e.id and a.state='缺勤' where s.id<=100 group by s.id order by s.id",
 'index_old':"select count(*) from attendance where state='缺勤' and occurs>=date '2026-02-20' and occurs<date '2026-03-20'",
 'index_new':"select count(*) from attendance where state='缺勤' and occurs>=date '2026-02-20' and occurs<date '2026-03-20'"}
data={};answers={}
with pool.begin() as c:
    for k,sql in sqls.items():
        if k=='index_new':c.execute(text("create index ix_absent_date on teaching.attendance(state,occurs)"))
        start=time.perf_counter()
        r=c.execute(text(sql)).fetchall()
        data[k]=[round((time.perf_counter()-start)*1000,3),len(r)]
        answers[k]=r
        plan=c.execute(text("explain analyze "+sql))
        (out/(k+'.txt')).write_text(sql+'\n'+'\n'.join(str(row[0]) for row in plan)+'\n')
    for k in ['index','prune','rewrite']:
        assert answers[k+'_old']==answers[k+'_new']
    print(json.dumps(data))
