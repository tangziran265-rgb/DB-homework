SET search_path TO registry,teaching,affairs,public;
-- R1 五年趋势。每次修读只取最后一条审核，按审核年统计。
WITH latest AS (SELECT g.*,row_number() OVER(PARTITION BY study_id ORDER BY reviewed DESC,id DESC) rn FROM graduation g)
SELECT extract(year FROM reviewed) yr,count(*) sample_n,round(100*avg(qualified::int),2) graduation_pct,round(100*avg(awarded::int),2) degree_pct
FROM latest WHERE rn=1 AND reviewed>=date '2022-01-01' AND reviewed<date '2027-01-01' GROUP BY 1 ORDER BY 1;
-- R2 五维综测，组内排名完成后截取，不提前过滤。
SELECT student_id,group_name,round(academics,2),ethics,sports,arts,labor,total,pos FROM v_eval_scores WHERE period_id=1 AND group_name='1' ORDER BY pos,student_id LIMIT 10;
-- R3 每名学生每门课首考失败后，后续是否修读以及最佳分。未重修单列。
WITH seq AS (SELECT v.*,row_number() OVER(PARTITION BY student_id,course_id ORDER BY term_id,grade_id) rn FROM v_transcript v),
pairs AS (SELECT student_id,course_id,max(CASE WHEN rn=1 THEN score END) first_score,max(CASE WHEN rn>1 THEN score END) retake FROM seq GROUP BY student_id,course_id)
SELECT count(*) failed,count(retake) retried,sum(CASE WHEN retake>=60 THEN 1 ELSE 0 END) passed_again,
 round(avg(retake-first_score),2) improvement FROM pairs WHERE first_score<60;
