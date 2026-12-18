SET search_path TO registry,teaching,affairs,public;
-- 返回 0 表示成功，其他号码由服务层映射。学生行锁保护总学分，座位采用有条件更新。
CREATE OR REPLACE FUNCTION choose_course(sid bigint, oid_in bigint) RETURNS integer AS $$
DECLARE
  t bigint; c bigint; lim numeric; cr numeric; used numeric; st varchar;
BEGIN
  SELECT state INTO st FROM student WHERE id=sid FOR UPDATE;
  IF st IS NULL OR st<>'在读' THEN RETURN 101; END IF;
  SELECT o.term_id,o.course_id,k.credits INTO t,c,cr FROM teaching.offering o JOIN teaching.course k ON k.id=o.course_id
    JOIN teaching.term z ON z.id=o.term_id WHERE o.id=oid_in AND o.state='开放' AND current_timestamp BETWEEN z.opens AND z.closes;
  IF t IS NULL THEN RETURN 102; END IF;
  SELECT p.credit_limit INTO lim FROM study u JOIN teaching.plan p ON p.id=u.plan_id WHERE u.student_id=sid AND u.kind='主修' AND u.state='在读';
  SELECT coalesce(sum(k.credits),0) INTO used FROM teaching.enrollment e JOIN teaching.offering o ON e.offering_id=o.id JOIN teaching.course k ON k.id=o.course_id
    WHERE e.term_id=t AND e.student_id=sid AND e.state='选课';
  IF lim IS NULL OR used+cr>lim THEN RETURN 103; END IF;
  IF EXISTS(SELECT 1 FROM teaching.prereq r WHERE r.later=c AND r.mandatory AND NOT EXISTS
    (SELECT 1 FROM teaching.enrollment e JOIN teaching.grade g ON g.enrollment_id=e.id AND g.term_id=e.term_id JOIN teaching.offering o ON e.offering_id=o.id
    WHERE e.student_id=sid AND o.course_id=r.prior AND g.state='已发布' AND g.score>=r.min_score)) THEN RETURN 104; END IF;
  IF EXISTS(SELECT 1 FROM teaching.enrollment e JOIN teaching.offering o ON e.offering_id=o.id WHERE e.student_id=sid AND e.term_id=t AND o.course_id=c AND e.state='选课') THEN RETURN 105; END IF;
  IF EXISTS(SELECT 1 FROM teaching.enrollment e JOIN teaching.timetable a ON e.offering_id=a.offering_id JOIN teaching.timetable b ON b.offering_id=oid_in
    WHERE e.student_id=sid AND e.term_id=t AND e.state='选课' AND a.state='已发布' AND b.state='已发布'
    AND a.weekday=b.weekday AND a.first_slot<=b.last_slot AND b.first_slot<=a.last_slot
    AND greatest(a.first_week,b.first_week)<=least(a.last_week,b.last_week)
    AND (a.parity='每' OR b.parity='每' OR a.parity=b.parity)
    AND (greatest(a.first_week,b.first_week)<least(a.last_week,b.last_week) OR
    (a.parity='每' AND b.parity='每') OR greatest(a.first_week,b.first_week)%2=CASE WHEN a.parity='单' OR b.parity='单' THEN 1 ELSE 0 END))
    THEN RETURN 106; END IF;
  UPDATE teaching.offering SET seats=seats-1 WHERE id=oid_in AND seats>0 AND state='开放';
  IF NOT FOUND THEN RETURN 107; END IF;
  INSERT INTO teaching.enrollment VALUES(nextval('registry.campus_seq'),current_timestamp,'选课','自选',null,'主修',sid,oid_in,t);
  UPDATE teaching.workload SET credits=used+cr WHERE student_id=sid AND term_id=t;
  IF NOT FOUND THEN INSERT INTO teaching.workload VALUES(sid,t,used+cr); END IF;
  RETURN 0;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE PROCEDURE sp_choose(IN sid bigint, IN oid_in bigint, OUT result_code integer)
AS
BEGIN
  result_code := choose_course(sid,oid_in);
END;
/
CREATE OR REPLACE PROCEDURE sp_change(IN mid bigint, IN reviewer bigint, IN accepted boolean, IN comment_in varchar)
AS
DECLARE
 m movement%ROWTYPE;
 dest bigint;
BEGIN
 SELECT * INTO m FROM movement WHERE id=mid AND review='待审' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION '申请不存在或已结案'; END IF;
 PERFORM 1 FROM student WHERE id=m.student_id AND state=m.before_state AND cohort_id=m.old_class FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION '申请时的学籍已变化'; END IF;
 IF accepted THEN
   SELECT major_id INTO dest FROM cohort WHERE id=coalesce(m.new_class,m.old_class);
   IF NOT EXISTS(SELECT 1 FROM study s JOIN teaching.plan p ON p.id=coalesce(m.new_plan,s.plan_id)
      JOIN fee f ON f.id=coalesce(m.new_fee,s.fee_id) WHERE s.id=m.study_id AND s.student_id=m.student_id
      AND p.major_id=dest AND f.major_id=dest) THEN RAISE EXCEPTION '目标专业、学费和方案不匹配'; END IF;
   UPDATE student SET state=m.after_state,cohort_id=coalesce(m.new_class,m.old_class) WHERE id=m.student_id;
   UPDATE study SET major_id=dest,plan_id=coalesce(m.new_plan,plan_id),fee_id=coalesce(m.new_fee,fee_id),state=m.after_state WHERE id=m.study_id;
   INSERT INTO outbox VALUES(nextval('registry.campus_seq'),'学籍异动',row_to_json(m)::jsonb,current_timestamp,null);
 END IF;
 UPDATE movement SET review=CASE WHEN accepted THEN '通过' ELSE '退回' END,effective=CASE WHEN accepted THEN current_date ELSE null END WHERE id=mid;
 INSERT INTO decision VALUES(nextval('registry.campus_seq'),current_timestamp,'终审',CASE WHEN accepted THEN '通过' ELSE '退回' END,comment_in,mid,reviewer);
 INSERT INTO public.audit_log VALUES(nextval('registry.campus_seq'),current_timestamp,'异动审核','movement/'||mid,'完成',null,'工号'||reviewer||'，通过='||accepted::varchar,null);
END;
/
CREATE OR REPLACE FUNCTION release_seat() RETURNS trigger AS $$
BEGIN
 IF OLD.state='选课' AND NEW.state='退课' THEN
  IF EXISTS(SELECT 1 FROM teaching.grade WHERE term_id=OLD.term_id AND enrollment_id=OLD.id) THEN RAISE EXCEPTION '已有成绩'; END IF;
  UPDATE teaching.offering SET seats=seats+1 WHERE id=OLD.offering_id;
  UPDATE teaching.workload SET credits=credits-(SELECT c.credits FROM teaching.course c JOIN teaching.offering o ON o.course_id=c.id WHERE o.id=OLD.offering_id)
   WHERE student_id=OLD.student_id AND term_id=OLD.term_id;
  UPDATE teaching.seat SET state='取消',cancelled=current_timestamp WHERE term_id=OLD.term_id AND enrollment_id=OLD.id;
 ELSIF OLD.state<>NEW.state THEN RAISE EXCEPTION '历史退课记录不可改写'; END IF;
 RETURN NEW;
END;
$$ LANGUAGE plpgsql;
DROP TRIGGER IF EXISTS tr_drop ON enrollment;
CREATE TRIGGER tr_drop AFTER UPDATE ON teaching.enrollment FOR EACH ROW EXECUTE PROCEDURE release_seat();

CREATE OR REPLACE FUNCTION audit_contact() RETURNS trigger AS $$
BEGIN
 IF OLD.identity_no IS DISTINCT FROM NEW.identity_no OR OLD.phone IS DISTINCT FROM NEW.phone THEN
  INSERT INTO public.audit_log VALUES(nextval('registry.campus_seq'),current_timestamp,'更新','student/'||NEW.id,'成功',inet_client_addr()::varchar,
   session_user||CASE WHEN OLD.phone IS DISTINCT FROM NEW.phone THEN ' 手机号' ELSE '' END||
   CASE WHEN OLD.identity_no IS DISTINCT FROM NEW.identity_no THEN ' 证件号' ELSE '' END,null);
 END IF;
 RETURN NEW;
END;
$$ LANGUAGE plpgsql;
DROP TRIGGER IF EXISTS tr_contact ON student;
CREATE TRIGGER tr_contact AFTER UPDATE ON student FOR EACH ROW EXECUTE PROCEDURE audit_contact();

CREATE OR REPLACE VIEW v_transcript AS SELECT e.student_id,e.term_id,e.offering_id,o.course_id,c.name,c.credits,g.id grade_id,g.score,g.points
 FROM teaching.enrollment e JOIN teaching.grade g ON g.term_id=e.term_id AND g.enrollment_id=e.id JOIN teaching.offering o ON e.offering_id=o.id JOIN teaching.course c ON c.id=o.course_id
 WHERE e.state='选课' AND g.state='已发布';

CREATE OR REPLACE FUNCTION sync_grade() RETURNS trigger AS $$
DECLARE sid bigint; tid bigint; eid bigint; gid bigint; uid_in bigint; maj bigint; pid bigint; cid bigint; cls bigint; yr integer;
BEGIN
 IF TG_OP='DELETE' THEN tid:=OLD.term_id; eid:=OLD.enrollment_id; gid:=OLD.id;
 ELSE tid:=NEW.term_id; eid:=NEW.enrollment_id; gid:=NEW.id; END IF;
 SELECT e.student_id,o.course_id INTO sid,cid FROM teaching.enrollment e JOIN teaching.offering o ON e.offering_id=o.id WHERE e.term_id=tid AND e.id=eid AND e.state='选课';
 IF sid IS NULL THEN RAISE EXCEPTION '必须有效选课'; END IF;
 SELECT s.id,s.major_id,s.plan_id,a.cohort_id,h.entry_year INTO uid_in,maj,pid,cls,yr FROM study s JOIN student a ON a.id=s.student_id JOIN cohort h ON h.id=a.cohort_id
 WHERE s.student_id=sid AND s.kind='主修' AND s.ends IS NULL;
 PERFORM 1 FROM major WHERE id=maj FOR UPDATE;
 UPDATE teaching.recognition SET state='失效' WHERE study_id=uid_in AND mode_name='本专业' AND state='已认定' AND requirement_id IN (SELECT id FROM teaching.requirement WHERE course_id=cid AND plan_id=pid);
 INSERT INTO teaching.recognition SELECT nextval('registry.campus_seq'),v.credits,'已认定','本专业',current_timestamp,'发布成绩',uid_in,r.id,v.grade_id,v.term_id
 FROM v_transcript v JOIN teaching.requirement r ON r.course_id=v.course_id AND r.plan_id=pid WHERE v.student_id=sid AND v.course_id=cid AND v.score>=r.min_score
 AND NOT EXISTS(SELECT 1 FROM teaching.recognition z WHERE z.study_id=uid_in AND z.requirement_id=r.id AND z.state='已认定')
 ORDER BY v.score DESC,v.term_id DESC LIMIT 1;
 DELETE FROM teaching.standing WHERE study_id=uid_in AND term_id=tid AND scope_name='累计';
 INSERT INTO teaching.standing SELECT nextval('registry.campus_seq'),current_timestamp,coalesce(sum(CASE WHEN score>=60 THEN credits ELSE 0 END),0),
 coalesce(sum(points*credits)/nullif(sum(credits),0),0),null,null,'累计',uid_in,tid FROM
 (SELECT v.*,row_number() OVER(PARTITION BY course_id ORDER BY score DESC,term_id DESC) rn FROM v_transcript v WHERE student_id=sid) q WHERE rn=1;
 UPDATE teaching.standing SET class_rank=x.cr,major_rank=x.mr FROM
 (SELECT b.id,rank() OVER(PARTITION BY a.cohort_id ORDER BY b.gpa DESC) cr,rank() OVER(ORDER BY b.gpa DESC) mr FROM teaching.standing b JOIN study u ON b.study_id=u.id JOIN student a ON u.student_id=a.id JOIN cohort h ON h.id=a.cohort_id
 WHERE u.major_id=maj AND h.entry_year=yr AND b.term_id=tid AND b.scope_name='累计') x WHERE standing.id=x.id;
 RETURN NULL;
END;
$$ LANGUAGE plpgsql;
DROP TRIGGER IF EXISTS tr_grade ON grade;
CREATE TRIGGER tr_grade AFTER INSERT OR UPDATE OR DELETE ON teaching.grade FOR EACH ROW EXECUTE PROCEDURE sync_grade();
