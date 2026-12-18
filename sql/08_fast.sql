SET search_path TO registry,teaching,affairs,public;
-- 返回 0 表示成功，其他号码由服务层映射。学生行锁保护总学分，座位采用有条件更新。
CREATE OR REPLACE FUNCTION choose_course(sid bigint, oid_in bigint) RETURNS integer AS $$
DECLARE
  t bigint; c bigint; lim numeric; cr numeric; used numeric; st varchar;
BEGIN
  IF EXISTS (SELECT 1 FROM teaching.offering WHERE id=oid_in AND seats=0) THEN RETURN 107; END IF;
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
