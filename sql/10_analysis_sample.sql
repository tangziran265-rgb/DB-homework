-- 原始历史数据中同一人同一课只有一次成绩。另取首考不及格的小组，补充后续学期样本。
BEGIN;
SET search_path TO registry,teaching,affairs,public;
INSERT INTO offering VALUES(9901,'补修班',8,0,'关闭','考试',1,20262);
INSERT INTO enrollment
 SELECT 9900000+student_id,timestamp '2026-09-01','选课','补修',null,'主修',student_id,9901,20262
 FROM v_transcript WHERE course_id=1 AND score<60 ORDER BY student_id LIMIT 8;
INSERT INTO grade SELECT id,null,null,mark,CASE WHEN mark>=60 THEN (mark-50)/10.0 ELSE 0 END,current_timestamp,'正常','已发布',id,20262
 FROM (SELECT id,55+5*row_number() OVER(ORDER BY id) mark FROM enrollment WHERE offering_id=9901) g;
INSERT INTO claim SELECT 9000+i,'参加活动'||i,'校园活动',current_date,'活动档案',5,1,current_timestamp,'通过',10+i FROM generate_series(2,5) g(i);
INSERT INTO ruling SELECT 9000+i,'调分',i,'按证明核定',current_timestamp,'审核人',9000+i,1 FROM generate_series(2,5) g(i);
\i sql/07_reports.sql
ROLLBACK;
