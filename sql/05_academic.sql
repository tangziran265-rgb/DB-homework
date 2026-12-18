SET search_path TO registry,teaching,affairs,public;
-- 从培养要求出发保留未修课程。认定、成绩和选课独立汇总，避免重复累计。
CREATE VIEW v_plan_detail AS
WITH marks AS (SELECT student_id,course_id,max(score) best FROM v_transcript GROUP BY student_id,course_id),
taking AS (SELECT DISTINCT e.student_id,o.course_id FROM enrollment e JOIN offering o ON e.offering_id=o.id WHERE e.state='选课' AND o.state='开放')
SELECT s.student_id,s.id study_id,s.kind study_kind,p.id plan_id,p.version_no,p.required,r.id requirement_id,r.module_name,r.kind,r.semester,
 c.name,c.id course_id,c.credits,r.min_score,m.best,coalesce(a.credits,0) earned,
 CASE WHEN a.id IS NOT NULL THEN '已认定' WHEN m.best>=r.min_score THEN '待认定' WHEN k.student_id IS NOT NULL THEN '修读中'
 WHEN m.best IS NOT NULL THEN '未达标' ELSE '未修' END progress
FROM study s JOIN plan p ON s.plan_id=p.id JOIN requirement r ON r.plan_id=p.id JOIN course c ON c.id=r.course_id
LEFT JOIN recognition a ON a.study_id=s.id AND a.requirement_id=r.id AND a.state='已认定'
LEFT JOIN marks m ON m.student_id=s.student_id AND m.course_id=r.course_id
LEFT JOIN taking k ON k.student_id=s.student_id AND k.course_id=r.course_id;

CREATE VIEW v_progress AS
WITH modules AS (SELECT student_id,study_id,d.plan_id,required,d.module_name,sum(earned) earned,
 sum(CASE WHEN kind='必修' AND progress<>'已认定' THEN 1 ELSE 0 END) missing,
 greatest(0,coalesce(max(r.minimum),0)-sum(CASE WHEN kind='选修' THEN earned ELSE 0 END)) gap
 FROM v_plan_detail d LEFT JOIN module_rule r ON r.plan_id=d.plan_id AND r.module_name=d.module_name
 GROUP BY student_id,study_id,d.plan_id,required,d.module_name)
SELECT student_id,study_id,module_name,earned,gap,missing,sum(earned) OVER(PARTITION BY study_id) total_earned,
 greatest(0,required-sum(earned) OVER(PARTITION BY study_id)) total_gap FROM modules;

CREATE VIEW v_eval_scores AS
WITH school AS (SELECT component_id,sum(score*credits)/nullif(sum(credits),0) academic FROM snapshot WHERE state='采纳' GROUP BY component_id),
awards AS (SELECT a.component_id,sum(r.approved) earned_bonus FROM claim a JOIN ruling r ON r.claim_id=a.id
 WHERE r.action_name IN ('通过','调分') AND a.state='通过' GROUP BY a.component_id),
dims AS (SELECT e.id,e.period_id,e.student_id,e.group_name,i.dimension_name,i.weight,
 greatest(0,least(i.maximum,CASE WHEN i.source_name='成绩' THEN coalesce(s.academic,0) ELSE b.raw_score+coalesce(a.earned_bonus,0)-b.deduction END))*100/i.maximum pct
 FROM evaluation e JOIN component b ON e.id=b.evaluation_id JOIN indicator i ON i.id=b.indicator_id AND i.period_id=e.period_id
 LEFT JOIN awards a ON a.component_id=b.id LEFT JOIN school s ON s.component_id=b.id),
totals AS (SELECT id,period_id,student_id,group_name,round(sum(pct*weight),2) total,
 max(CASE WHEN dimension_name='学业' THEN pct END) academics,max(CASE WHEN dimension_name='德育' THEN pct END) ethics,
 max(CASE WHEN dimension_name='体育' THEN pct END) sports,max(CASE WHEN dimension_name='美育' THEN pct END) arts,
 max(CASE WHEN dimension_name='劳动' THEN pct END) labor FROM dims GROUP BY id,period_id,student_id,group_name HAVING sum(weight)=1)
SELECT z.*,rank() OVER(PARTITION BY period_id,group_name ORDER BY total DESC) pos FROM totals z;

-- 初始化当期累计统计
INSERT INTO standing
SELECT nextval('campus_seq'),current_timestamp,u.earned,u.gpa,rank() OVER(PARTITION BY u.cohort_id ORDER BY u.gpa DESC),
 rank() OVER(PARTITION BY u.major_id,u.entry_year ORDER BY u.gpa DESC),'累计',u.study_id,20262
FROM (SELECT a.cohort_id,h.major_id,h.entry_year,s.id study_id,sum(CASE WHEN v.score>=60 THEN credits ELSE 0 END) earned,
 round(sum(credits*points)/nullif(sum(credits),0),4) gpa FROM v_transcript v JOIN student a ON a.id=v.student_id JOIN cohort h ON h.id=a.cohort_id
 JOIN study s ON s.student_id=a.id AND s.kind='主修' GROUP BY a.cohort_id,h.major_id,h.entry_year,s.id) u;
