-- 服务身份由本机管理员在实验库创建。先完成角色实验，再启用学籍审核。
SET search_path TO registry,teaching,affairs,public;
GRANT EXECUTE ON FUNCTION sp_change(bigint,bigint,boolean,varchar) TO labrunner;
GRANT EXECUTE ON FUNCTION choose_course(bigint,bigint) TO labrunner;
GRANT SELECT ON v_transcript,v_plan_detail,v_progress,v_eval_scores TO labrunner;
GRANT USAGE,SELECT ON SEQUENCE campus_seq TO labrunner;
