SET search_path TO registry,teaching,affairs,public;
-- gsql -v students=4000 -v sessions=5 。新库装载一次，五年、十个学期。
INSERT INTO student SELECT i,'学生'||i,'未填',date '2003-01-01','S'||i,'未填',null,date '2022-09-01','在读',(i-1)%57+1,null,'{"source":"generated"}'::jsonb FROM generate_series(1,:students) g(i);
INSERT INTO study SELECT id,'主修',entered,null,'在读',null,null,id,cohort_id,cohort_id,cohort_id FROM student;
INSERT INTO card SELECT id,entered,0,'正常',date '2031-01-01',null,id FROM student;
INSERT INTO offering SELECT 100+i,'历史班'||i,:students,0,'关闭','考试',i,20221+floor((i-1)/12)::int*10+floor((i-1)/6)::int%2 FROM generate_series(1,60) g(i);
INSERT INTO timetable SELECT id,(course_id-1)%6+1,1,2,1,16,'每',id,1,'已发布',id,1 FROM offering WHERE id>100;
INSERT INTO enrollment SELECT s.id*100+o.course_id,t.starts,'选课','统一',null,'主修',s.id,o.id,t.id FROM student s CROSS JOIN offering o JOIN term t ON t.id=o.term_id WHERE o.id>100;
INSERT INTO grade SELECT id,null,null,mark,CASE WHEN mark<60 THEN 0 ELSE (mark-50)/10.0 END,ends,'正常','已发布',id,term_id
FROM (SELECT e.id,e.term_id,t.ends,45+(e.student_id*17+e.offering_id*7)%56 mark FROM enrollment e JOIN term t ON t.id=e.term_id) a;
INSERT INTO attendance SELECT e.id*20+n,t.starts+((e.offering_id-101)%6)::int+(n-1)*7,t.starts+((e.offering_id-101)%6)::int+(n-1)*7,CASE WHEN (e.id+n)%17=0 THEN '缺勤' WHEN (e.id+n)%13=0 THEN '迟到' ELSE '正常' END,'点名',null,e.id,e.offering_id,e.term_id
FROM enrollment e JOIN term t ON t.id=e.term_id CROSS JOIN generate_series(1,:sessions) a(n);
INSERT INTO recognition SELECT g.id,c.credits,'已认定','本专业',g.recorded,'课程号一致',s.id,s.plan_id*1000+c.id,g.id,g.term_id FROM grade g JOIN enrollment e ON e.id=g.enrollment_id AND e.term_id=g.term_id JOIN course c ON c.id=e.offering_id-100 JOIN study s ON s.student_id=e.student_id WHERE g.score>=60;
INSERT INTO graduation SELECT id,'年度',date '2022-06-30'+((id-1)%5)::int*365,CASE WHEN id%7=0 THEN 100 ELSE 150 END,id%7<>0,id%7<>0 AND id%9<>0,'历史统计独立抽样',id,1 FROM study;
INSERT INTO evaluation SELECT id,cohort_id::varchar,null,null,null,null,'草稿',1,id,1 FROM student;
INSERT INTO component SELECT e.id*10+i.id,0,0,0,0,null,e.id,i.id FROM evaluation e CROSS JOIN indicator i;
INSERT INTO snapshot SELECT g.id,g.score,2,'采纳',current_timestamp,'年度成绩',e.student_id*10+1,g.id,g.term_id FROM grade g JOIN enrollment e ON e.term_id=g.term_id AND e.id=g.enrollment_id WHERE g.term_id IN (20261,20262);
ANALYZE;
