SET search_path TO registry,teaching,affairs,public;
-- 在已有 03_load 数据的实验库以库主执行，结束时撤销测试写入。
BEGIN;
-- Q01 新生建档
INSERT INTO student VALUES(99001,'新生','未填',null,'NEW99001','未填',null,current_date,'在读',1,null,null);
-- Q02 选课
CALL sp_choose(1,1,NULL);
-- Q03 退课
UPDATE enrollment SET state='退课',dropped=current_timestamp WHERE term_id=20271 AND student_id=1 AND offering_id=1 AND state='选课';
-- Q04 成绩更正，首次登分由应用的 INSERT 分支处理
UPDATE grade SET score=90,points=4,recorded=current_timestamp WHERE term_id=20221 AND enrollment_id=101;
-- Q05 转专业申请
INSERT INTO movement VALUES(900001,'转专业',current_timestamp,'方向调整','在读','在读','待审',null,1,1,1,2,2,2);
CALL sp_change(900001,1,true,'同意');
-- Q06 宿舍分配
INSERT INTO stay VALUES(1,current_date,null,current_timestamp,'入住',null,1,1,1,1);
-- Q07 奖助评定
INSERT INTO aid_request VALUES(1,current_timestamp,'综合表现','通过','一等',10000,current_timestamp,1,1,1,20262);
-- Q08 考勤录入
INSERT INTO attendance VALUES(9900000,date '2022-05-09',current_timestamp,'正常','点名',null,101,101,20221);
-- Q09 充值
UPDATE card SET balance=balance+100 WHERE id=1 AND state='正常';
INSERT INTO ledger SELECT 1,'充值',100,current_timestamp,'线上',balance,'成功',id FROM card WHERE id=1 AND state='正常';
-- Q10 消费
WITH debit AS (UPDATE card SET balance=balance-12 WHERE id=1 AND state='正常' AND balance>=12 RETURNING id,balance)
 INSERT INTO ledger SELECT 2,'消费',12,current_timestamp,'食堂',balance,'成功',id FROM debit;
-- Q11 处分登记
INSERT INTO merit VALUES(1,current_date,'违纪',current_date,current_date,null,'生效',1,1,1);
-- Q12 毕业审核标记
UPDATE graduation SET qualified=false,awarded=false,opinion='必修未完成' WHERE study_id=1;
-- Q13 学籍档案
SELECT id,name,entered,state,cohort_id FROM student WHERE id=2;
-- Q14 学期课与成绩
SELECT e.id,c.name,g.score FROM enrollment e JOIN offering o ON o.id=e.offering_id JOIN course c ON c.id=o.course_id
 LEFT JOIN grade g ON g.term_id=e.term_id AND g.enrollment_id=e.id AND g.state='已发布' WHERE e.term_id=20262 AND e.student_id=2 AND e.state='选课';
-- Q15 全量成绩单
SELECT * FROM v_transcript WHERE student_id=2 ORDER BY term_id,course_id;
-- Q16 班级名单与排名
SELECT a.id,a.name,b.gpa,b.class_rank FROM student a JOIN study s ON s.student_id=a.id JOIN standing b ON b.study_id=s.id WHERE a.cohort_id=1 AND b.term_id=20262 ORDER BY b.class_rank;
-- Q17 选课名单
SELECT s.id,s.name FROM enrollment e JOIN student s ON s.id=e.student_id WHERE e.offering_id=101 AND e.state='选课';
-- Q18 各专业毕业率
SELECT m.name,round(100.0*avg(CASE WHEN g.qualified THEN 1 ELSE 0 END),2) pct FROM graduation g JOIN study s ON g.study_id=s.id JOIN major m ON m.id=s.major_id WHERE m.college_id=1 GROUP BY m.id,m.name;
-- Q19 挂科率排名
SELECT course_id,avg(CASE WHEN score<60 THEN 1.0 ELSE 0 END) fail_rate FROM v_transcript GROUP BY course_id ORDER BY fail_rate DESC;
-- Q20 奖助
SELECT a.name,r.amount,r.state FROM aid_request r JOIN aid a ON r.aid_id=a.id WHERE r.student_id=1;
-- Q21 住宿
SELECT b.name,d.room_no,s.bed_no,s.student_id FROM stay s JOIN dorm d ON d.id=s.dorm_id JOIN building b ON b.id=d.building_id WHERE s.ends IS NULL;
-- Q22 一卡通日流水
SELECT kind,amount,balance,occurred FROM ledger WHERE card_id=1 AND occurred>=current_date AND occurred<current_date+1 ORDER BY occurred,id;
-- Q23 各学院人数
SELECT m.college_id,count(*) FROM student s JOIN cohort h ON s.cohort_id=h.id JOIN major m ON h.major_id=m.id GROUP BY m.college_id;
-- Q24 月考勤异常
SELECT date_trunc('month',occurs),state,count(*) FROM attendance WHERE state IN ('迟到','早退','缺勤') GROUP BY 1,2 ORDER BY 1,2;
-- Q25 专业排名
SELECT s.student_id,rank() OVER(PARTITION BY s.major_id,h.entry_year ORDER BY b.gpa DESC) pos FROM standing b JOIN study s ON s.id=b.study_id JOIN student a ON s.student_id=a.id JOIN cohort h ON h.id=a.cohort_id WHERE b.term_id=20262;
-- Q26 学分追踪
WITH p AS (SELECT * FROM v_progress WHERE student_id=2)
 SELECT study_id,max(total_earned),max(total_gap),sum(missing),sum(gap) FROM p GROUP BY study_id;
-- Q27 全部先修路径，路径内防环
WITH RECURSIVE paths(course_id,route,depth) AS (
 SELECT 15::bigint,',15,'::text,0 UNION ALL
 SELECT r.prior,(p.route||r.prior||',')::text,p.depth+1 FROM paths p JOIN prereq r ON r.later=p.course_id WHERE strpos(p.route,','||r.prior||',')=0)
 SELECT course_id,route,depth,min(depth) OVER(PARTITION BY course_id) distance FROM paths WHERE depth>0 ORDER BY depth;
-- Q28 班级分段
SELECT s.cohort_id,CASE WHEN score<60 THEN '不及格' WHEN score<80 THEN '60至79' WHEN score<90 THEN '80至89' ELSE '90以上' END band,count(*) FROM v_transcript v JOIN student s ON v.student_id=s.id WHERE course_id=1 GROUP BY 1,2;
-- Q29 国奖且无挂科
SELECT r.student_id FROM aid_request r JOIN aid a ON a.id=r.aid_id WHERE a.name='国家奖学金' AND r.state='通过' AND NOT EXISTS(SELECT 1 FROM v_transcript v WHERE v.student_id=r.student_id AND score<60);
-- Q30 横转纵
WITH g AS (SELECT * FROM grade WHERE term_id=20221 AND enrollment_id=101)
SELECT id,'平时' item,usual mark FROM g UNION ALL SELECT id,'期末',final_score FROM g UNION ALL SELECT id,'总评',score FROM g;
-- Q31 选退历史
SELECT term_id,offering_id,state,chosen,dropped FROM enrollment WHERE student_id=1 ORDER BY chosen;
-- Q32 班次余量
SELECT id,capacity,seats FROM offering WHERE term_id=20271;
-- Q33 异动进度
SELECT m.id,m.review,d.step_name,d.opinion FROM movement m LEFT JOIN decision d ON m.id=d.movement_id WHERE m.student_id=1;
-- Q34 毕业结论
SELECT g.* FROM graduation g JOIN study s ON s.id=g.study_id WHERE s.student_id=1;
-- Q35 离校未办
SELECT i.name FROM exit_item i WHERE mandatory AND NOT EXISTS(SELECT 1 FROM clearance c WHERE c.exit_item_id=i.id AND c.student_id=1 AND c.state='办结');
ROLLBACK;
