"""分别启动 app.api:registry_api、app.api:teaching_api、app.api:affairs_api。令牌映射只保存在服务端。"""
from fastapi import FastAPI, Depends, Header, HTTPException
from decimal import Decimal
import json, os, hmac
from .db import transaction, query, cached, cache, redis

registry_api=FastAPI(title="学籍")
teaching_api=FastAPI(title="教务")
affairs_api=FastAPI(title="学工")

def actor(authorization:str=Header(...)):
    for key,identity in json.loads(os.environ.get("CAMPUS_TOKENS","{}")).items():
        if key and hmac.compare_digest("Bearer "+key,authorization):
            return identity
    raise HTTPException(401,"登录无效")

def require(u,key):
    if key not in u:raise HTTPException(403,"没有此项授权")
    return u[key]

def student(u=Depends(actor)):return require(u,"student")
def teacher(u=Depends(actor)):return require(u,"staff")
def guard(ok):
    if not ok: raise HTTPException(403,"不在可操作范围内")

@registry_api.get("/me")
@transaction
def me(s=Depends(student)):
    return query("select id,name,phone,entered,state,cohort_id from student where id=:s",s=s)

@registry_api.patch("/me")
@transaction
def edit(phone:str,s=Depends(student)):
    if not phone.isdigit() or len(phone)!=11:raise HTTPException(422,"手机号应为11位数字")
    return query("update student set phone=:p where id=:s",s=s,p=phone)

@registry_api.post("/changes")
@transaction
def move(reason:str,target:int,s=Depends(student)):
    return query("""insert into movement select nextval('campus_seq'),'转专业',current_timestamp,:r,a.state,'在读','待审',null,
    a.id,u.id,a.cohort_id,h.id,p.id,f.id from student a join study u on a.id=u.student_id and u.kind='主修' and u.state='在读'
    join cohort h on h.id=:t join plan p on p.major_id=h.major_id and p.entry_year=h.entry_year
    join fee f on f.major_id=h.major_id and f.entry_year=h.entry_year where a.id=:s order by p.version_no desc,f.starts desc limit 1 returning id""",s=s,t=target,r=reason)

@registry_api.post("/changes/{mid}/decision")
@transaction
def decision(mid:int,yes:bool,note:str,u=Depends(actor)):
    guard(require(u,'registrar') is True)
    return query('call sp_change(:m,:a,:y,:n)',m=mid,a=require(u,'staff'),y=yes,n=note)

@registry_api.get("/changes")
@transaction
def changes(s=Depends(student)):
    return query("select id,kind,applied,review,effective from movement where student_id=:s order by applied desc",s=s)

@transaction
def catalog(kind,i):
    return query({'course':'select id,name,credits,intro from course where id=:i',
    'plan':'select id,name,required,version_no from plan where id=:i','major':'select id,name,degree from major where id=:i'}[kind],i=i)
@teaching_api.get("/catalog/{kind}/{i}")
def lookup(kind:str,i:int,u=Depends(actor)):
    if kind not in ('course','plan','major'): raise HTTPException(404)
    return cached(f'campus:{kind}:{i}',lambda:catalog(kind,i))

@transaction
def rename_row(kind,i,name,unit):
    return query({'course':'update course set name=:n where id=:i and college_id=:c',
        'major':'update major set name=:n where id=:i and college_id=:c',
        'plan':'update plan set name=:n where id=:i and major_id in(select id from major where college_id=:c)'}[kind],i=i,n=name,c=unit)

@teaching_api.patch("/catalog/{kind}/{i}")
def rename(kind:str,i:int,name:str,u=Depends(actor)):
    if kind not in ('course','plan','major'):raise HTTPException(404)
    guard(rename_row(kind,i,name,require(u,'office')))
    try:cache.delete(f'campus:{kind}:{i}')
    except redis.RedisError:return {"updated":True,"invalidated":False}
    return {"updated":True,"invalidated":True}

@transaction
def reserve(s,o):
    return query("select choose_course(:s,:o) rc",s=s,o=o)[0]["rc"]

@teaching_api.post("/enroll/{o}")
@transaction
def enroll(o:int,s=Depends(student)):
    rc=reserve(s,o)
    if rc:raise HTTPException(409,rc)
    return query("select w.credits from workload w join offering o on w.term_id=o.term_id where o.id=:o and w.student_id=:s",o=o,s=s)

@teaching_api.delete("/enroll/{o}")
@transaction
def drop(o:int,s=Depends(student)):
    query("select id from student where id=:s for update",s=s)
    return query("""update enrollment set dropped=current_timestamp,state='退课' where student_id=:s and offering_id=:o and state='选课'
    and term_id in (select id from term where current_timestamp between opens and closes)""",s=s,o=o)

@teaching_api.get("/history/{term}")
@transaction
def history(term:int,s=Depends(student)):
    return query("select id,offering_id,state,chosen,dropped from enrollment where term_id=:t and student_id=:s",s=s,t=term)

@teaching_api.get("/plans")
@transaction
def plans(s=Depends(student)):
    return dict(courses=query('select * from v_plan_detail where student_id=:s order by study_id,semester',s=s),
                progress=query('select * from v_progress where student_id=:s',s=s))

@teaching_api.get("/transcript")
@transaction
def transcript(s=Depends(student)):
    return query("select * from v_transcript where student_id=:s order by term_id",s=s)

@teaching_api.get("/ranking/{term}")
@transaction
def ranking(term:int,s=Depends(student)):
    return query("select b.gpa,b.class_rank,b.major_rank from standing b join study u on u.id=b.study_id where u.student_id=:s and term_id=:t",s=s,t=term)

@teaching_api.get("/calendar/{term}")
@transaction
def calendar(term:int,s=Depends(student)):
    return dict(classes=query("""select t.* from timetable t join enrollment e on e.offering_id=t.offering_id
    where e.student_id=:s and e.term_id=:t and e.state='选课' and t.state='已发布'""",s=s,t=term),
    exams=query("""select x.*,a.seat_no from seat a join exam x on x.id=a.exam_id join enrollment e on e.term_id=a.term_id and e.id=a.enrollment_id
    where e.student_id=:s and a.term_id=:t and a.state='有效' and x.state='已发布' and e.state='选课'""",s=s,t=term),
    attendance=query("""select a.occurs,a.state,e.offering_id from attendance a join enrollment e on a.term_id=e.term_id and a.enrollment_id=e.id
    where e.student_id=:s and a.term_id=:t""",s=s,t=term))

def check_teacher(t,e,a):
    guard(query("""select x.id from enrollment x join teaching.teaching y on y.offering_id=x.offering_id
    where x.id=:e and x.term_id=:t and y.staff_id=:a and x.state='选课' for update""",t=t,e=e,a=a))

@teaching_api.put("/grades/{term}/{eid}")
@transaction
def grade(term:int,eid:int,score:Decimal,a=Depends(teacher)):
    check_teacher(term,eid,a)
    if not 0<=score<=100:raise HTTPException(422)
    params=dict(e=eid,t=term,v=score,p=0 if score<60 else (score-50)/10)
    if not query("update grade set score=:v,points=:p,recorded=current_timestamp,state='已发布' where term_id=:t and enrollment_id=:e",**params):
        query("insert into grade values(nextval('campus_seq'),null,null,:v,:p,current_timestamp,'正常','已发布',:e,:t)",**params)
    return {"published":True}

@teaching_api.post("/attendance/{term}/{eid}")
@transaction
def mark(term:int,eid:int,slot:int,status:str,a=Depends(teacher)):
    check_teacher(term,eid,a)
    guard(query("select x.id from timetable x join enrollment e on x.offering_id=e.offering_id where x.id=:i and e.term_id=:t and e.id=:e and x.state='已发布'",i=slot,t=term,e=eid))
    return query("insert into attendance values(nextval('campus_seq'),current_date,current_timestamp,:v,'点名',null,:e,:i,:t)",e=eid,t=term,i=slot,v=status)

@affairs_api.post("/claims")
@transaction
def submit(component:int,code:str,name:str,proof:str,points:Decimal,s=Depends(student)):
    guard(query("""select c.id from component c join evaluation e on e.id=c.evaluation_id join period p on p.id=e.period_id
    join indicator i on i.id=c.indicator_id where e.student_id=:s and c.id=:c and p.state='申报' and current_timestamp between p.opens and p.closes
    and i.source_name='活动' and :a>0 and :a<=i.maximum for update""",s=s,c=component,a=points))
    old=query("select version_no,state from claim where component_id=:c and activity_code=:k order by version_no desc limit 1",c=component,k=code)
    if old and old[0]['state']!='退回':raise HTTPException(409,'活动已申报')
    return query("insert into claim values(nextval('campus_seq'),:k,:n,current_date,:p,:a,:v,current_timestamp,'待审',:c) returning id",
        k=code,n=name,p=proof,a=points,v=old[0]['version_no']+1 if old else 1,c=component)

@affairs_api.put("/claims/{i}")
@transaction
def judge(i:int,action:str,points:Decimal,note:str,a=Depends(teacher)):
    row=query("""select z.asked from claim z join component c on c.id=z.component_id join evaluation e on e.id=c.evaluation_id
    join student s on e.student_id=s.id join review_scope r on r.cohort_id=s.cohort_id and r.period_id=e.period_id
    join period p on p.id=e.period_id where z.id=:i and r.staff_id=:a and z.state='待审' and p.state<>'已发布' for update""",i=i,a=a)
    guard(row)
    if action not in ('通过','退回','调分') or not 0<=points<=row[0]['asked'] or (action!='通过' and not note.strip()):raise HTTPException(422)
    v=None if action=='退回' else points if action=='调分' else row[0]['asked']
    query("insert into ruling values(nextval('campus_seq'),:k,:v,:n,current_timestamp,'审核人',:i,:a)",k=action,v=v,n=note,i=i,a=a)
    return query("update claim set state=:v where id=:i",i=i,v='退回' if v is None else '通过')

@affairs_api.post("/publish/{period}")
@transaction
def publish(period:int,u=Depends(actor)):
    guard(require(u,'publisher') is True)
    guard(query("select id from period where id=:p and state<>'已发布' for update",p=period))
    guard(not query("""select z.id from claim z join component c on z.component_id=c.id join evaluation e on e.id=c.evaluation_id
    left join ruling r on r.claim_id=z.id where e.period_id=:p and (z.state='待审' or r.staff_id=:a) limit 1""",p=period,a=require(u,'staff')))
    n=query("""update evaluation set total=v.total,rank_no=v.pos,state='已发布',assessed=current_timestamp
    from v_eval_scores v where evaluation.id=v.id and v.period_id=:p""",p=period)
    guard(n and n==query("select count(*) n from evaluation where period_id=:p",p=period)[0]['n'])
    return query("update period set state='已发布' where id=:p",p=period)

@affairs_api.get("/results")
@transaction
def results(s=Depends(student)):
    return query("select period_id,total,rank_no from evaluation where state='已发布' and student_id=:s",s=s)


from .extra import register
register(teaching_api,actor,require,guard)
