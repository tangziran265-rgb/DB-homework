"""供学院教务员和教师使用的查询与排课、排考调整接口。"""
from fastapi import Depends,HTTPException
from .db import transaction,query
def register(api,actor,require,guard):
    @api.get('/teacher/lessons/{term}')
    @transaction
    def lessons(term:int,u=Depends(actor)):
        return query("""select o.id,o.name,t.weekday,t.room_id,t.first_slot,t.last_slot,t.first_week,t.last_week,t.parity
            from teaching.teaching a join offering o on o.id=a.offering_id join timetable t on t.offering_id=o.id
            where a.staff_id=:a and o.term_id=:t and t.state='已发布'""",t=term,a=require(u,'staff'))

    @api.get('/teacher/class/{cohort}')
    @transaction
    def class_data(cohort:int,u=Depends(actor)):
        return query("""select s.id,s.name,s.state,s.cohort_id from student s join advisor d on s.cohort_id=d.cohort_id
            where d.cohort_id=:h and d.staff_id=:a and d.starts<=current_date and (d.ends is null or d.ends>=current_date)""",h=cohort,a=require(u,'staff'))

    @api.get('/office/{kind}/{term}')
    @transaction
    def records(kind:str,term:int,u=Depends(actor)):
        if kind not in ('exam','timetable','enrollment'):raise HTTPException(404)
        return query(f"""select x.* from {kind} x join offering o on o.id=x.offering_id
            join course c on o.course_id=c.id where o.term_id=:t and c.college_id=:d""",t=term,d=require(u,'office'))

    @api.put('/office/{kind}/{record}/room')
    @transaction
    def change_room(kind:str,record:int,room:int,u=Depends(actor)):
        if kind not in ('exam','timetable'):raise HTTPException(404)
        exam=kind=='exam'
        guard(query("select id from room where id=:r and state='开放' for update",r=room))
        guard(query(f"""select x.id from {kind} x join offering o on o.id=x.offering_id join course c on c.id=o.course_id
        join room r on r.id=:r where x.id=:i and x.state='已发布' and c.college_id=:d
        and r.capacity>={'x' if exam else 'o'}.capacity and x.room_id<>r.id for update""",i=record,r=room,d=require(u,'office')))
        if exam:
            clash="""select x.id from exam x join exam y on y.id=:i where x.room_id=:r and x.state='已发布'
                and x.starts<y.ends and x.ends>y.starts"""
            fields="series_id,version_no+1,kind,starts,ends,'已发布',capacity,offering_id,:r"
        else:
            clash="""select x.id from timetable x join timetable y on y.id=:i
                join offering p on x.offering_id=p.id join offering q on y.offering_id=q.id where p.term_id=q.term_id
                and x.room_id=:r and x.state='已发布' and x.weekday=y.weekday
                and x.first_slot<=y.last_slot and x.last_slot>=y.first_slot and x.first_week<=y.last_week and x.last_week>=y.first_week
                and (x.parity='每' or y.parity='每' or x.parity=y.parity)"""
            fields="weekday,first_slot,last_slot,first_week,last_week,parity,series_id,version_no+1,'已发布',offering_id,:r"
        if query(clash,r=room,i=record):raise HTTPException(409,'教室时间冲突')
        query(f"update {kind} set state='已替换' where id=:i",i=record)
        new=query(f"insert into {kind} select nextval('campus_seq'),{fields} from {kind} where id=:i returning id",i=record,r=room)[0]['id']
        if exam:
            query("""insert into seat select nextval('campus_seq'),seat_no,'有效',current_timestamp,null,:n,enrollment_id,term_id
                from seat where exam_id=:i and state='有效'""",i=record,n=new)
            query("update seat set state='取消',cancelled=current_timestamp where exam_id=:i and state='有效'",i=record)
        return new
