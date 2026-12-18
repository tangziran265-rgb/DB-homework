CREATE SCHEMA registry;

CREATE SCHEMA teaching;

CREATE SCHEMA affairs;

SET search_path TO registry,teaching,affairs,public;

CREATE SEQUENCE campus_seq START 20000000;

-- 01  学院
CREATE TABLE registry.college (
    id bigint NOT NULL,
    name varchar(160) NOT NULL,
    founded date NOT NULL,
    teach_mail varchar(160) NOT NULL,
    affairs_mail varchar(160) NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (name)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 02  专业
CREATE TABLE registry.major (
    id bigint NOT NULL,
    name varchar(160) NOT NULL,
    level_name varchar(160) NOT NULL,
    years integer NOT NULL,
    degree varchar(160) NOT NULL,
    state varchar(160) NOT NULL,
    college_id bigint NOT NULL,
    PRIMARY KEY (id),
    CHECK (years between 1 and 10)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 03  行政班级
CREATE TABLE registry.cohort (
    id bigint NOT NULL,
    name varchar(160) NOT NULL,
    entry_year integer NOT NULL,
    kind varchar(160) NOT NULL,
    founded date NOT NULL,
    state varchar(160) NOT NULL,
    major_id bigint NOT NULL,
    PRIMARY KEY (id)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 04  学生
CREATE TABLE registry.student (
    id bigint NOT NULL,
    name varchar(160) NOT NULL,
    sex varchar(160) NOT NULL,
    born date,
    identity_no varchar(160) NOT NULL,
    ethnicity varchar(160),
    phone varchar(160),
    entered date NOT NULL,
    state varchar(160) NOT NULL,
    cohort_id bigint NOT NULL,
    admission_id bigint,
    profile jsonb,
    PRIMARY KEY (id),
    UNIQUE (identity_no),
    UNIQUE (admission_id),
    CHECK (born is null or born<entered)
) WITH (orientation=row) TABLESPACE ts_online;

-- 05  教职工
CREATE TABLE registry.staff (
    id bigint NOT NULL,
    name varchar(160) NOT NULL,
    sex varchar(160) NOT NULL,
    title varchar(160),
    phone varchar(160),
    email varchar(160),
    state varchar(160) NOT NULL,
    college_id bigint NOT NULL,
    PRIMARY KEY (id)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 06  录取记录
CREATE TABLE registry.admission (
    id bigint NOT NULL,
    candidate varchar(160) NOT NULL,
    year_no integer NOT NULL,
    batch varchar(160) NOT NULL,
    origin varchar(160) NOT NULL,
    score numeric(12,4) NOT NULL,
    state varchar(160) NOT NULL,
    major_id bigint NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (year_no,candidate)
) WITH (orientation=row) TABLESPACE ts_archive;

-- 07  学籍异动记录
CREATE TABLE registry.movement (
    id bigint NOT NULL,
    kind varchar(160) NOT NULL,
    applied timestamp NOT NULL,
    reason varchar(160) NOT NULL,
    before_state varchar(160) NOT NULL,
    after_state varchar(160) NOT NULL,
    review varchar(160) NOT NULL,
    effective date,
    student_id bigint NOT NULL,
    study_id bigint NOT NULL,
    old_class bigint,
    new_class bigint,
    new_plan bigint,
    new_fee bigint,
    PRIMARY KEY (id)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 08  学籍审核记录
CREATE TABLE registry.decision (
    id bigint NOT NULL,
    decided timestamp NOT NULL,
    step_name varchar(160) NOT NULL,
    verdict varchar(160) NOT NULL,
    opinion varchar(160),
    movement_id bigint NOT NULL,
    staff_id bigint NOT NULL,
    PRIMARY KEY (id)
) WITH (orientation=row) TABLESPACE ts_archive;

-- 09  毕业审核记录
CREATE TABLE registry.graduation (
    id bigint NOT NULL,
    batch varchar(160) NOT NULL,
    reviewed date NOT NULL,
    earned numeric(12,4) NOT NULL,
    qualified boolean NOT NULL,
    awarded boolean NOT NULL,
    opinion varchar(160),
    study_id bigint NOT NULL,
    staff_id bigint NOT NULL,
    PRIMARY KEY (id),
    CHECK (not awarded or qualified)
) WITH (orientation=row) TABLESPACE ts_archive;

-- 10  学费标准
CREATE TABLE registry.fee (
    id bigint NOT NULL,
    name varchar(160) NOT NULL,
    entry_year integer NOT NULL,
    amount numeric(12,4) NOT NULL,
    cycle varchar(160) NOT NULL,
    starts date NOT NULL,
    ends date,
    major_id bigint NOT NULL,
    PRIMARY KEY (id),
    CHECK (amount>=0 and (ends is null or starts<=ends))
) WITH (orientation=row) TABLESPACE ts_normal;

-- 11  课程
CREATE TABLE teaching.course (
    id bigint NOT NULL,
    name varchar(160) NOT NULL,
    mode_name varchar(160) NOT NULL,
    credits numeric(12,4) NOT NULL,
    hours integer NOT NULL,
    intro text,
    state varchar(160) NOT NULL,
    college_id bigint NOT NULL,
    PRIMARY KEY (id),
    CHECK (credits>0 and hours>0)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 12  学期
CREATE TABLE teaching.term (
    id bigint NOT NULL,
    academic_year varchar(160) NOT NULL,
    name varchar(160) NOT NULL,
    starts date NOT NULL,
    ends date NOT NULL,
    opens timestamp NOT NULL,
    closes timestamp NOT NULL,
    PRIMARY KEY (id),
    CHECK (starts<ends and opens<closes)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 13  培养方案
CREATE TABLE teaching.plan (
    id bigint NOT NULL,
    name varchar(160) NOT NULL,
    entry_year integer NOT NULL,
    version_no integer NOT NULL,
    required numeric(12,4) NOT NULL,
    credit_limit numeric(12,4) NOT NULL,
    starts date NOT NULL,
    major_id bigint NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (major_id,entry_year,version_no),
    CHECK (required>0 and credit_limit>0)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 14  方案课程要求
CREATE TABLE teaching.requirement (
    id bigint NOT NULL,
    kind varchar(160) NOT NULL,
    semester integer NOT NULL,
    module_name varchar(160) NOT NULL,
    min_score numeric(12,4) NOT NULL,
    replaceable boolean NOT NULL,
    plan_id bigint NOT NULL,
    course_id bigint NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (plan_id,course_id),
    CHECK (semester>0 and min_score between 0 and 100)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 15  开课班次
CREATE TABLE teaching.offering (
    id bigint NOT NULL,
    name varchar(160) NOT NULL,
    capacity integer NOT NULL,
    seats integer NOT NULL,
    state varchar(160) NOT NULL,
    assessment varchar(160) NOT NULL,
    course_id bigint NOT NULL,
    term_id bigint NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (term_id,id),
    CHECK (capacity>0 and seats between 0 and capacity)
) WITH (orientation=row) TABLESPACE ts_online;

-- 16  教室
CREATE TABLE teaching.room (
    id bigint NOT NULL,
    building varchar(160) NOT NULL,
    room_no varchar(160) NOT NULL,
    capacity integer NOT NULL,
    kind varchar(160) NOT NULL,
    state varchar(160) NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (building,room_no),
    CHECK (capacity>0)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 17  排课记录
CREATE TABLE teaching.timetable (
    id bigint NOT NULL,
    weekday integer NOT NULL,
    first_slot integer NOT NULL,
    last_slot integer NOT NULL,
    first_week integer NOT NULL,
    last_week integer NOT NULL,
    parity varchar(160) NOT NULL,
    series_id bigint NOT NULL,
    version_no integer NOT NULL,
    state varchar(160) NOT NULL,
    offering_id bigint NOT NULL,
    room_id bigint NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (series_id,version_no),
    CHECK (weekday between 1 and 7 and first_slot between 1 and last_slot and first_week between 1 and last_week and parity in ('单','双','每'))
) WITH (orientation=row) TABLESPACE ts_online;

-- 18  选课记录
CREATE TABLE teaching.enrollment (
    id bigint NOT NULL,
    chosen timestamp NOT NULL,
    state varchar(160) NOT NULL,
    channel varchar(160) NOT NULL,
    dropped timestamp,
    kind varchar(160) NOT NULL,
    student_id bigint NOT NULL,
    offering_id bigint NOT NULL,
    term_id bigint NOT NULL,
    PRIMARY KEY (term_id,id),
    CHECK ((state='选课' and dropped is null) or (state='退课' and dropped is not null and dropped>=chosen))
) WITH (orientation=row) TABLESPACE ts_online PARTITION BY RANGE (term_id) (
  PARTITION p20221 VALUES LESS THAN (20221) TABLESPACE ts_archive,
  PARTITION p20231 VALUES LESS THAN (20231) TABLESPACE ts_archive,
  PARTITION p20241 VALUES LESS THAN (20241) TABLESPACE ts_archive,
  PARTITION p20251 VALUES LESS THAN (20251) TABLESPACE ts_online,
  PARTITION p20261 VALUES LESS THAN (20261) TABLESPACE ts_online,
  PARTITION p20271 VALUES LESS THAN (20271) TABLESPACE ts_online,
  PARTITION p20281 VALUES LESS THAN (20281) TABLESPACE ts_online,
  PARTITION pMAXVALUE VALUES LESS THAN (MAXVALUE) TABLESPACE ts_online
);

-- 19  成绩记录
CREATE TABLE teaching.grade (
    id bigint NOT NULL,
    usual numeric(12,4),
    final_score numeric(12,4),
    score numeric(12,4) NOT NULL,
    points numeric(12,4) NOT NULL,
    recorded timestamp NOT NULL,
    grade_state varchar(160) NOT NULL,
    state varchar(160) NOT NULL,
    enrollment_id bigint NOT NULL,
    term_id bigint NOT NULL,
    PRIMARY KEY (term_id,id),
    UNIQUE (term_id,enrollment_id),
    CHECK (score between 0 and 100 and points between 0 and 5 and (usual is null or usual between 0 and 100) and (final_score is null or final_score between 0 and 100))
) WITH (orientation=row) TABLESPACE ts_online PARTITION BY RANGE (term_id) (
  PARTITION p20221 VALUES LESS THAN (20221) TABLESPACE ts_archive,
  PARTITION p20231 VALUES LESS THAN (20231) TABLESPACE ts_archive,
  PARTITION p20241 VALUES LESS THAN (20241) TABLESPACE ts_archive,
  PARTITION p20251 VALUES LESS THAN (20251) TABLESPACE ts_online,
  PARTITION p20261 VALUES LESS THAN (20261) TABLESPACE ts_online,
  PARTITION p20271 VALUES LESS THAN (20271) TABLESPACE ts_online,
  PARTITION p20281 VALUES LESS THAN (20281) TABLESPACE ts_online,
  PARTITION pMAXVALUE VALUES LESS THAN (MAXVALUE) TABLESPACE ts_online
);

-- 20  考勤记录
CREATE TABLE teaching.attendance (
    id bigint NOT NULL,
    occurs date NOT NULL,
    logged timestamp NOT NULL,
    state varchar(160) NOT NULL,
    channel varchar(160) NOT NULL,
    memo varchar(160),
    enrollment_id bigint NOT NULL,
    timetable_id bigint NOT NULL,
    term_id bigint NOT NULL,
    PRIMARY KEY (term_id,id),
    UNIQUE (term_id,enrollment_id,timetable_id,occurs),
    CHECK (state in ('正常','迟到','早退','缺勤','请假'))
) WITH (orientation=row) TABLESPACE ts_online PARTITION BY RANGE (term_id) (
  PARTITION p20221 VALUES LESS THAN (20221) TABLESPACE ts_archive,
  PARTITION p20231 VALUES LESS THAN (20231) TABLESPACE ts_archive,
  PARTITION p20241 VALUES LESS THAN (20241) TABLESPACE ts_archive,
  PARTITION p20251 VALUES LESS THAN (20251) TABLESPACE ts_online,
  PARTITION p20261 VALUES LESS THAN (20261) TABLESPACE ts_online,
  PARTITION p20271 VALUES LESS THAN (20271) TABLESPACE ts_online,
  PARTITION p20281 VALUES LESS THAN (20281) TABLESPACE ts_online,
  PARTITION pMAXVALUE VALUES LESS THAN (MAXVALUE) TABLESPACE ts_online
);

-- 21  学业统计记录
CREATE TABLE teaching.standing (
    id bigint NOT NULL,
    measured timestamp NOT NULL,
    earned numeric(12,4) NOT NULL,
    gpa numeric(12,4) NOT NULL,
    class_rank integer,
    major_rank integer,
    scope_name varchar(160) NOT NULL,
    study_id bigint NOT NULL,
    term_id bigint NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (study_id,term_id,scope_name)
) WITH (orientation=row) TABLESPACE ts_online;

-- 22  奖助项目
CREATE TABLE affairs.aid (
    id bigint NOT NULL,
    name varchar(160) NOT NULL,
    kind varchar(160) NOT NULL,
    amount numeric(12,4) NOT NULL,
    quota integer NOT NULL,
    conditions text NOT NULL,
    state varchar(160) NOT NULL,
    PRIMARY KEY (id),
    CHECK (amount>=0 and quota>0)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 23  奖助申请记录
CREATE TABLE affairs.aid_request (
    id bigint NOT NULL,
    applied timestamp NOT NULL,
    reason varchar(160) NOT NULL,
    state varchar(160) NOT NULL,
    level_name varchar(160),
    amount numeric(12,4),
    paid timestamp,
    student_id bigint NOT NULL,
    aid_id bigint NOT NULL,
    staff_id bigint,
    term_id bigint NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (student_id,aid_id,term_id)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 24  奖惩类别
CREATE TABLE affairs.merit_type (
    id bigint NOT NULL,
    name varchar(160) NOT NULL,
    kind varchar(160) NOT NULL,
    level_name varchar(160) NOT NULL,
    conditions text NOT NULL,
    enabled boolean NOT NULL,
    PRIMARY KEY (id)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 25  奖惩记录
CREATE TABLE affairs.merit (
    id bigint NOT NULL,
    occurred date NOT NULL,
    reason varchar(160) NOT NULL,
    approved date NOT NULL,
    starts date NOT NULL,
    ends date,
    state varchar(160) NOT NULL,
    student_id bigint NOT NULL,
    merit_type_id bigint NOT NULL,
    staff_id bigint NOT NULL,
    PRIMARY KEY (id)
) WITH (orientation=row) TABLESPACE ts_archive;

-- 26  综合测评指标
CREATE TABLE affairs.indicator (
    id bigint NOT NULL,
    name varchar(160) NOT NULL,
    dimension_name varchar(160) NOT NULL,
    weight numeric(12,4) NOT NULL,
    maximum numeric(12,4) NOT NULL,
    rule_text text NOT NULL,
    source_name varchar(160) NOT NULL,
    period_id bigint NOT NULL,
    PRIMARY KEY (id),
    CHECK (weight between 0 and 1 and maximum>0)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 27  综合测评记录
CREATE TABLE affairs.evaluation (
    id bigint NOT NULL,
    group_name varchar(160) NOT NULL,
    total numeric(12,4),
    level_name varchar(160),
    rank_no integer,
    assessed timestamp,
    state varchar(160) NOT NULL,
    version_no integer NOT NULL,
    student_id bigint NOT NULL,
    period_id bigint NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (period_id,student_id,version_no)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 28  测评明细
CREATE TABLE affairs.component (
    id bigint NOT NULL,
    raw_score numeric(12,4) NOT NULL,
    bonus numeric(12,4) NOT NULL,
    deduction numeric(12,4) NOT NULL,
    actual numeric(12,4) NOT NULL,
    notes varchar(160),
    evaluation_id bigint NOT NULL,
    indicator_id bigint NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (evaluation_id,indicator_id)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 29  宿舍楼
CREATE TABLE public.building (
    id bigint NOT NULL,
    name varchar(160) NOT NULL,
    zone varchar(160) NOT NULL,
    floors integer NOT NULL,
    kind varchar(160) NOT NULL,
    phone varchar(160),
    PRIMARY KEY (id)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 30  宿舍房间
CREATE TABLE public.dorm (
    id bigint NOT NULL,
    room_no varchar(160) NOT NULL,
    floor_no integer NOT NULL,
    capacity integer NOT NULL,
    kind varchar(160) NOT NULL,
    state varchar(160) NOT NULL,
    building_id bigint NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (building_id,room_no)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 31  床位
CREATE TABLE public.bed (
    id bigint NOT NULL,
    kind varchar(160) NOT NULL,
    starts date NOT NULL,
    state varchar(160) NOT NULL,
    memo varchar(160),
    dorm_id bigint NOT NULL,
    PRIMARY KEY (dorm_id,id)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 32  住宿记录
CREATE TABLE public.stay (
    id bigint NOT NULL,
    starts date NOT NULL,
    ends date,
    assigned timestamp NOT NULL,
    state varchar(160) NOT NULL,
    reason varchar(160),
    student_id bigint NOT NULL,
    staff_id bigint NOT NULL,
    dorm_id bigint NOT NULL,
    bed_no bigint NOT NULL,
    PRIMARY KEY (id),
    CHECK (ends is null or ends>=starts)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 33  校园一卡通
CREATE TABLE public.card (
    id bigint NOT NULL,
    issued date NOT NULL,
    balance numeric(12,4) NOT NULL,
    state varchar(160) NOT NULL,
    expires date NOT NULL,
    lost timestamp,
    student_id bigint NOT NULL,
    PRIMARY KEY (id),
    CHECK (balance>=0 and expires>=issued)
) WITH (orientation=row) TABLESPACE ts_online;

-- 34  一卡通交易记录
CREATE TABLE public.ledger (
    id bigint NOT NULL,
    kind varchar(160) NOT NULL,
    amount numeric(12,4) NOT NULL,
    occurred timestamp NOT NULL,
    location varchar(160) NOT NULL,
    balance numeric(12,4) NOT NULL,
    state varchar(160) NOT NULL,
    card_id bigint NOT NULL,
    PRIMARY KEY (id),
    CHECK (amount>0 and balance>=0)
) WITH (orientation=row) TABLESPACE ts_online;

-- 35  健康档案
CREATE TABLE public.health (
    id bigint NOT NULL,
    kind varchar(160) NOT NULL,
    created date NOT NULL,
    examined date,
    result varchar(160),
    content jsonb NOT NULL,
    secrecy varchar(160) NOT NULL,
    student_id bigint NOT NULL,
    PRIMARY KEY (id)
) WITH (orientation=row) TABLESPACE ts_archive;

-- 36  用人单位
CREATE TABLE public.employer (
    id bigint NOT NULL,
    name varchar(160) NOT NULL,
    kind varchar(160) NOT NULL,
    industry varchar(160) NOT NULL,
    region varchar(160) NOT NULL,
    contact varchar(160),
    phone varchar(160),
    PRIMARY KEY (id)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 37  就业记录
CREATE TABLE public.employment (
    id bigint NOT NULL,
    destination varchar(160) NOT NULL,
    job varchar(160),
    signed date,
    region varchar(160),
    recorded timestamp NOT NULL,
    state varchar(160) NOT NULL,
    student_id bigint NOT NULL,
    employer_id bigint,
    staff_id bigint,
    PRIMARY KEY (id)
) WITH (orientation=row) TABLESPACE ts_archive;

-- 38  离校事项
CREATE TABLE public.exit_item (
    id bigint NOT NULL,
    name varchar(160) NOT NULL,
    department varchar(160) NOT NULL,
    ordinal integer NOT NULL,
    mandatory boolean NOT NULL,
    notes varchar(160),
    PRIMARY KEY (id)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 39  离校办理记录
CREATE TABLE public.clearance (
    id bigint NOT NULL,
    applied timestamp NOT NULL,
    handled timestamp,
    state varchar(160) NOT NULL,
    opinion varchar(160),
    reason varchar(160),
    student_id bigint NOT NULL,
    exit_item_id bigint NOT NULL,
    staff_id bigint,
    PRIMARY KEY (id),
    UNIQUE (student_id,exit_item_id)
) WITH (orientation=row) TABLESPACE ts_archive;

-- 40  系统用户
CREATE TABLE public.account (
    id bigint NOT NULL,
    login_name varchar(160) NOT NULL,
    pwd_hash varchar(160) NOT NULL,
    state varchar(160) NOT NULL,
    created timestamp NOT NULL,
    last_login timestamp,
    student_id bigint,
    staff_id bigint,
    PRIMARY KEY (id),
    UNIQUE (login_name),
    UNIQUE (student_id),
    UNIQUE (staff_id),
    CHECK (student_id is null or staff_id is null)
) WITH (orientation=row) TABLESPACE ts_online;

-- 41  系统角色
CREATE TABLE public.campus_role (
    id bigint NOT NULL,
    name varchar(160) NOT NULL,
    code varchar(160) NOT NULL,
    description varchar(160) NOT NULL,
    enabled boolean NOT NULL,
    created timestamp NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (code)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 42  系统权限
CREATE TABLE public.privilege_def (
    id bigint NOT NULL,
    name varchar(160) NOT NULL,
    code varchar(160) NOT NULL,
    resource_name varchar(160) NOT NULL,
    action_name varchar(160) NOT NULL,
    description varchar(160) NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (code)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 43  操作审计日志
CREATE TABLE public.audit_log (
    id bigint NOT NULL,
    logged timestamp NOT NULL,
    action_name varchar(160) NOT NULL,
    target_name varchar(160) NOT NULL,
    result varchar(160) NOT NULL,
    address varchar(160),
    summary text NOT NULL,
    account_id bigint,
    PRIMARY KEY (id)
) WITH (orientation=row) TABLESPACE ts_archive;

-- 44  辅导员任职记录
CREATE TABLE registry.advisor (
    id bigint NOT NULL,
    starts date NOT NULL,
    ends date,
    mode_name varchar(160) NOT NULL,
    reason varchar(160),
    end_reason varchar(160),
    memo varchar(160),
    cohort_id bigint NOT NULL,
    staff_id bigint NOT NULL,
    PRIMARY KEY (id),
    CHECK (ends is null or ends>=starts)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 45  专业修读记录
CREATE TABLE registry.study (
    id bigint NOT NULL,
    kind varchar(160) NOT NULL,
    starts date NOT NULL,
    ends date,
    state varchar(160) NOT NULL,
    qualified date,
    reason varchar(160),
    student_id bigint NOT NULL,
    major_id bigint NOT NULL,
    plan_id bigint NOT NULL,
    fee_id bigint NOT NULL,
    PRIMARY KEY (id),
    CHECK (kind in ('主修','辅修') and (ends is null or ends>=starts))
) WITH (orientation=row) TABLESPACE ts_normal;

-- 46  考试场次
CREATE TABLE teaching.exam (
    id bigint NOT NULL,
    series_id bigint NOT NULL,
    version_no integer NOT NULL,
    kind varchar(160) NOT NULL,
    starts timestamp NOT NULL,
    ends timestamp NOT NULL,
    state varchar(160) NOT NULL,
    capacity integer NOT NULL,
    offering_id bigint NOT NULL,
    room_id bigint NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (series_id,version_no),
    CHECK (ends>starts and capacity>0)
) WITH (orientation=row) TABLESPACE ts_online;

-- 47  应考安排
CREATE TABLE teaching.seat (
    id bigint NOT NULL,
    seat_no integer NOT NULL,
    state varchar(160) NOT NULL,
    assigned timestamp NOT NULL,
    cancelled timestamp,
    exam_id bigint NOT NULL,
    enrollment_id bigint NOT NULL,
    term_id bigint NOT NULL,
    PRIMARY KEY (id),
    CHECK (seat_no>0)
) WITH (orientation=row) TABLESPACE ts_online;

-- 48  综测批次
CREATE TABLE affairs.period (
    id bigint NOT NULL,
    academic_year varchar(160) NOT NULL,
    opens timestamp NOT NULL,
    closes timestamp NOT NULL,
    rule_version varchar(160) NOT NULL,
    group_rule varchar(160) NOT NULL,
    state varchar(160) NOT NULL,
    PRIMARY KEY (id),
    CHECK (opens<closes)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 49  活动加分申报
CREATE TABLE affairs.claim (
    id bigint NOT NULL,
    activity_code varchar(160) NOT NULL,
    name varchar(160) NOT NULL,
    occurred date NOT NULL,
    proof text NOT NULL,
    asked numeric(12,4) NOT NULL,
    version_no integer NOT NULL,
    submitted timestamp NOT NULL,
    state varchar(160) NOT NULL,
    component_id bigint NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (component_id,activity_code,version_no),
    CHECK (asked>0 and version_no>0)
) WITH (orientation=row) TABLESPACE ts_online;

-- 50  申报审核记录
CREATE TABLE affairs.ruling (
    id bigint NOT NULL,
    action_name varchar(160) NOT NULL,
    approved numeric(12,4),
    opinion varchar(160),
    decided timestamp NOT NULL,
    reviewer_role varchar(160) NOT NULL,
    claim_id bigint NOT NULL,
    staff_id bigint NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (claim_id),
    CHECK (action_name in ('通过','退回','调分') and (action_name='退回' or (approved is not null and approved>=0)))
) WITH (orientation=row) TABLESPACE ts_archive;

-- 51  综测成绩明细
CREATE TABLE affairs.snapshot (
    id bigint NOT NULL,
    score numeric(12,4) NOT NULL,
    credits numeric(12,4) NOT NULL,
    state varchar(160) NOT NULL,
    taken timestamp NOT NULL,
    basis varchar(160) NOT NULL,
    component_id bigint NOT NULL,
    grade_id bigint NOT NULL,
    term_id bigint NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (component_id,term_id,grade_id)
) WITH (orientation=row) TABLESPACE ts_archive;

-- 52  学分认定记录
CREATE TABLE teaching.recognition (
    id bigint NOT NULL,
    credits numeric(12,4) NOT NULL,
    state varchar(160) NOT NULL,
    mode_name varchar(160) NOT NULL,
    decided timestamp NOT NULL,
    basis varchar(160) NOT NULL,
    study_id bigint NOT NULL,
    requirement_id bigint NOT NULL,
    grade_id bigint NOT NULL,
    term_id bigint NOT NULL,
    PRIMARY KEY (id),
    CHECK (credits>=0)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 53  课程先修关系
CREATE TABLE teaching.prereq (
    prior bigint NOT NULL,
    later bigint NOT NULL,
    min_score numeric(12,4) NOT NULL,
    mandatory boolean NOT NULL,
    PRIMARY KEY (prior,later),
    CHECK (prior<>later and min_score between 0 and 100)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 54  教师授课
CREATE TABLE teaching.teaching (
    staff_id bigint NOT NULL,
    offering_id bigint NOT NULL,
    duty varchar(160) NOT NULL,
    hours integer NOT NULL,
    PRIMARY KEY (staff_id,offering_id),
    CHECK (hours>0)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 55  用户角色
CREATE TABLE public.membership (
    account_id bigint NOT NULL,
    campus_role_id bigint NOT NULL,
    granted timestamp NOT NULL,
    expires timestamp,
    PRIMARY KEY (account_id,campus_role_id,granted),
    CHECK (expires is null or expires>granted)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 56  角色权限
CREATE TABLE public.role_priv (
    campus_role_id bigint NOT NULL,
    privilege_def_id bigint NOT NULL,
    scope_name varchar(160) NOT NULL,
    granted timestamp NOT NULL,
    PRIMARY KEY (campus_role_id,privilege_def_id,scope_name)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 57  方案模块要求
CREATE TABLE teaching.module_rule (
    plan_id bigint NOT NULL,
    module_name varchar(160) NOT NULL,
    minimum numeric(12,4) NOT NULL,
    PRIMARY KEY (plan_id,module_name),
    CHECK (minimum>=0)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 58  学期选课进度
CREATE TABLE teaching.workload (
    student_id bigint NOT NULL,
    term_id bigint NOT NULL,
    credits numeric(12,4) NOT NULL,
    PRIMARY KEY (student_id,term_id),
    CHECK (credits>=0)
) WITH (orientation=row) TABLESPACE ts_online;

-- 59  综测审核范围
CREATE TABLE affairs.review_scope (
    staff_id bigint NOT NULL,
    period_id bigint NOT NULL,
    cohort_id bigint NOT NULL,
    PRIMARY KEY (staff_id,period_id,cohort_id)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 60  异动事件
CREATE TABLE registry.outbox (
    id bigint NOT NULL,
    kind varchar(160) NOT NULL,
    payload jsonb NOT NULL,
    created timestamp NOT NULL,
    sent timestamp,
    PRIMARY KEY (id)
) WITH (orientation=row) TABLESPACE ts_online;

-- 61  教务异动投影
CREATE TABLE teaching.study_copy (
    student_id bigint NOT NULL,
    event_id bigint NOT NULL,
    payload jsonb NOT NULL,
    PRIMARY KEY (student_id)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 62  学工异动投影
CREATE TABLE affairs.affairs_copy (
    student_id bigint NOT NULL,
    event_id bigint NOT NULL,
    payload jsonb NOT NULL,
    PRIMARY KEY (student_id)
) WITH (orientation=row) TABLESPACE ts_normal;

-- 63  消费回执
CREATE TABLE public.inbox (
    consumer_name varchar(160) NOT NULL,
    event_id bigint NOT NULL,
    processed timestamp NOT NULL,
    PRIMARY KEY (consumer_name,event_id)
) WITH (orientation=row) TABLESPACE ts_online;

ALTER TABLE registry.major ADD FOREIGN KEY (college_id) REFERENCES registry.college (id);
ALTER TABLE registry.cohort ADD FOREIGN KEY (major_id) REFERENCES registry.major (id);
ALTER TABLE registry.student ADD FOREIGN KEY (cohort_id) REFERENCES registry.cohort (id);
ALTER TABLE registry.student ADD FOREIGN KEY (admission_id) REFERENCES registry.admission (id);
ALTER TABLE registry.staff ADD FOREIGN KEY (college_id) REFERENCES registry.college (id);
ALTER TABLE registry.admission ADD FOREIGN KEY (major_id) REFERENCES registry.major (id);
ALTER TABLE registry.movement ADD FOREIGN KEY (student_id) REFERENCES registry.student (id);
ALTER TABLE registry.movement ADD FOREIGN KEY (study_id) REFERENCES registry.study (id);
ALTER TABLE registry.movement ADD FOREIGN KEY (old_class) REFERENCES registry.cohort (id);
ALTER TABLE registry.movement ADD FOREIGN KEY (new_class) REFERENCES registry.cohort (id);
ALTER TABLE registry.movement ADD FOREIGN KEY (new_plan) REFERENCES teaching.plan (id);
ALTER TABLE registry.movement ADD FOREIGN KEY (new_fee) REFERENCES registry.fee (id);
ALTER TABLE registry.decision ADD FOREIGN KEY (movement_id) REFERENCES registry.movement (id);
ALTER TABLE registry.decision ADD FOREIGN KEY (staff_id) REFERENCES registry.staff (id);
ALTER TABLE registry.graduation ADD FOREIGN KEY (study_id) REFERENCES registry.study (id);
ALTER TABLE registry.graduation ADD FOREIGN KEY (staff_id) REFERENCES registry.staff (id);
ALTER TABLE registry.fee ADD FOREIGN KEY (major_id) REFERENCES registry.major (id);
ALTER TABLE teaching.course ADD FOREIGN KEY (college_id) REFERENCES registry.college (id);
ALTER TABLE teaching.plan ADD FOREIGN KEY (major_id) REFERENCES registry.major (id);
ALTER TABLE teaching.requirement ADD FOREIGN KEY (plan_id) REFERENCES teaching.plan (id);
ALTER TABLE teaching.requirement ADD FOREIGN KEY (course_id) REFERENCES teaching.course (id);
ALTER TABLE teaching.offering ADD FOREIGN KEY (course_id) REFERENCES teaching.course (id);
ALTER TABLE teaching.offering ADD FOREIGN KEY (term_id) REFERENCES teaching.term (id);
ALTER TABLE teaching.timetable ADD FOREIGN KEY (offering_id) REFERENCES teaching.offering (id);
ALTER TABLE teaching.timetable ADD FOREIGN KEY (room_id) REFERENCES teaching.room (id);
ALTER TABLE teaching.enrollment ADD FOREIGN KEY (student_id) REFERENCES registry.student (id);
ALTER TABLE teaching.enrollment ADD FOREIGN KEY (term_id,offering_id) REFERENCES teaching.offering (term_id,id);
ALTER TABLE teaching.enrollment ADD FOREIGN KEY (term_id) REFERENCES teaching.term (id);
ALTER TABLE teaching.grade ADD FOREIGN KEY (term_id,enrollment_id) REFERENCES teaching.enrollment (term_id,id);
ALTER TABLE teaching.grade ADD FOREIGN KEY (term_id) REFERENCES teaching.term (id);
ALTER TABLE teaching.attendance ADD FOREIGN KEY (term_id,enrollment_id) REFERENCES teaching.enrollment (term_id,id);
ALTER TABLE teaching.attendance ADD FOREIGN KEY (timetable_id) REFERENCES teaching.timetable (id);
ALTER TABLE teaching.attendance ADD FOREIGN KEY (term_id) REFERENCES teaching.term (id);
ALTER TABLE teaching.standing ADD FOREIGN KEY (study_id) REFERENCES registry.study (id);
ALTER TABLE teaching.standing ADD FOREIGN KEY (term_id) REFERENCES teaching.term (id);
ALTER TABLE affairs.aid_request ADD FOREIGN KEY (student_id) REFERENCES registry.student (id);
ALTER TABLE affairs.aid_request ADD FOREIGN KEY (aid_id) REFERENCES affairs.aid (id);
ALTER TABLE affairs.aid_request ADD FOREIGN KEY (staff_id) REFERENCES registry.staff (id);
ALTER TABLE affairs.aid_request ADD FOREIGN KEY (term_id) REFERENCES teaching.term (id);
ALTER TABLE affairs.merit ADD FOREIGN KEY (student_id) REFERENCES registry.student (id);
ALTER TABLE affairs.merit ADD FOREIGN KEY (merit_type_id) REFERENCES affairs.merit_type (id);
ALTER TABLE affairs.merit ADD FOREIGN KEY (staff_id) REFERENCES registry.staff (id);
ALTER TABLE affairs.indicator ADD FOREIGN KEY (period_id) REFERENCES affairs.period (id);
ALTER TABLE affairs.evaluation ADD FOREIGN KEY (student_id) REFERENCES registry.student (id);
ALTER TABLE affairs.evaluation ADD FOREIGN KEY (period_id) REFERENCES affairs.period (id);
ALTER TABLE affairs.component ADD FOREIGN KEY (evaluation_id) REFERENCES affairs.evaluation (id);
ALTER TABLE affairs.component ADD FOREIGN KEY (indicator_id) REFERENCES affairs.indicator (id);
ALTER TABLE public.dorm ADD FOREIGN KEY (building_id) REFERENCES public.building (id);
ALTER TABLE public.bed ADD FOREIGN KEY (dorm_id) REFERENCES public.dorm (id);
ALTER TABLE public.stay ADD FOREIGN KEY (student_id) REFERENCES registry.student (id);
ALTER TABLE public.stay ADD FOREIGN KEY (staff_id) REFERENCES registry.staff (id);
ALTER TABLE public.stay ADD FOREIGN KEY (dorm_id) REFERENCES public.dorm (id);
ALTER TABLE public.stay ADD FOREIGN KEY (dorm_id,bed_no) REFERENCES public.bed (dorm_id,id);
ALTER TABLE public.card ADD FOREIGN KEY (student_id) REFERENCES registry.student (id);
ALTER TABLE public.ledger ADD FOREIGN KEY (card_id) REFERENCES public.card (id);
ALTER TABLE public.health ADD FOREIGN KEY (student_id) REFERENCES registry.student (id);
ALTER TABLE public.employment ADD FOREIGN KEY (student_id) REFERENCES registry.student (id);
ALTER TABLE public.employment ADD FOREIGN KEY (employer_id) REFERENCES public.employer (id);
ALTER TABLE public.employment ADD FOREIGN KEY (staff_id) REFERENCES registry.staff (id);
ALTER TABLE public.clearance ADD FOREIGN KEY (student_id) REFERENCES registry.student (id);
ALTER TABLE public.clearance ADD FOREIGN KEY (exit_item_id) REFERENCES public.exit_item (id);
ALTER TABLE public.clearance ADD FOREIGN KEY (staff_id) REFERENCES registry.staff (id);
ALTER TABLE public.account ADD FOREIGN KEY (student_id) REFERENCES registry.student (id);
ALTER TABLE public.account ADD FOREIGN KEY (staff_id) REFERENCES registry.staff (id);
ALTER TABLE public.audit_log ADD FOREIGN KEY (account_id) REFERENCES public.account (id);
ALTER TABLE registry.advisor ADD FOREIGN KEY (cohort_id) REFERENCES registry.cohort (id);
ALTER TABLE registry.advisor ADD FOREIGN KEY (staff_id) REFERENCES registry.staff (id);
ALTER TABLE registry.study ADD FOREIGN KEY (student_id) REFERENCES registry.student (id);
ALTER TABLE registry.study ADD FOREIGN KEY (major_id) REFERENCES registry.major (id);
ALTER TABLE registry.study ADD FOREIGN KEY (plan_id) REFERENCES teaching.plan (id);
ALTER TABLE registry.study ADD FOREIGN KEY (fee_id) REFERENCES registry.fee (id);
ALTER TABLE teaching.exam ADD FOREIGN KEY (offering_id) REFERENCES teaching.offering (id);
ALTER TABLE teaching.exam ADD FOREIGN KEY (room_id) REFERENCES teaching.room (id);
ALTER TABLE teaching.seat ADD FOREIGN KEY (exam_id) REFERENCES teaching.exam (id);
ALTER TABLE teaching.seat ADD FOREIGN KEY (term_id,enrollment_id) REFERENCES teaching.enrollment (term_id,id);
ALTER TABLE teaching.seat ADD FOREIGN KEY (term_id) REFERENCES teaching.term (id);
ALTER TABLE affairs.claim ADD FOREIGN KEY (component_id) REFERENCES affairs.component (id);
ALTER TABLE affairs.ruling ADD FOREIGN KEY (claim_id) REFERENCES affairs.claim (id);
ALTER TABLE affairs.ruling ADD FOREIGN KEY (staff_id) REFERENCES registry.staff (id);
ALTER TABLE affairs.snapshot ADD FOREIGN KEY (component_id) REFERENCES affairs.component (id);
ALTER TABLE affairs.snapshot ADD FOREIGN KEY (term_id,grade_id) REFERENCES teaching.grade (term_id,id);
ALTER TABLE affairs.snapshot ADD FOREIGN KEY (term_id) REFERENCES teaching.term (id);
ALTER TABLE teaching.recognition ADD FOREIGN KEY (study_id) REFERENCES registry.study (id);
ALTER TABLE teaching.recognition ADD FOREIGN KEY (requirement_id) REFERENCES teaching.requirement (id);
ALTER TABLE teaching.recognition ADD FOREIGN KEY (term_id,grade_id) REFERENCES teaching.grade (term_id,id);
ALTER TABLE teaching.recognition ADD FOREIGN KEY (term_id) REFERENCES teaching.term (id);
ALTER TABLE teaching.prereq ADD FOREIGN KEY (prior) REFERENCES teaching.course (id);
ALTER TABLE teaching.prereq ADD FOREIGN KEY (later) REFERENCES teaching.course (id);
ALTER TABLE teaching.teaching ADD FOREIGN KEY (staff_id) REFERENCES registry.staff (id);
ALTER TABLE teaching.teaching ADD FOREIGN KEY (offering_id) REFERENCES teaching.offering (id);
ALTER TABLE public.membership ADD FOREIGN KEY (account_id) REFERENCES public.account (id);
ALTER TABLE public.membership ADD FOREIGN KEY (campus_role_id) REFERENCES public.campus_role (id);
ALTER TABLE public.role_priv ADD FOREIGN KEY (campus_role_id) REFERENCES public.campus_role (id);
ALTER TABLE public.role_priv ADD FOREIGN KEY (privilege_def_id) REFERENCES public.privilege_def (id);
ALTER TABLE teaching.module_rule ADD FOREIGN KEY (plan_id) REFERENCES teaching.plan (id);
ALTER TABLE teaching.workload ADD FOREIGN KEY (student_id) REFERENCES registry.student (id);
ALTER TABLE teaching.workload ADD FOREIGN KEY (term_id) REFERENCES teaching.term (id);
ALTER TABLE affairs.review_scope ADD FOREIGN KEY (staff_id) REFERENCES registry.staff (id);
ALTER TABLE affairs.review_scope ADD FOREIGN KEY (period_id) REFERENCES affairs.period (id);
ALTER TABLE affairs.review_scope ADD FOREIGN KEY (cohort_id) REFERENCES registry.cohort (id);
ALTER TABLE teaching.study_copy ADD FOREIGN KEY (student_id) REFERENCES registry.student (id);
ALTER TABLE affairs.affairs_copy ADD FOREIGN KEY (student_id) REFERENCES registry.student (id);
CREATE INDEX ix_major_college_id ON registry.major (college_id);
CREATE INDEX ix_cohort_major_id ON registry.cohort (major_id);
CREATE INDEX ix_student_cohort_id ON registry.student (cohort_id);
CREATE INDEX ix_staff_college_id ON registry.staff (college_id);
CREATE INDEX ix_admission_major_id ON registry.admission (major_id);
CREATE INDEX ix_movement_student_id ON registry.movement (student_id);
CREATE INDEX ix_movement_study_id ON registry.movement (study_id);
CREATE INDEX ix_movement_old_class ON registry.movement (old_class);
CREATE INDEX ix_movement_new_class ON registry.movement (new_class);
CREATE INDEX ix_movement_new_plan ON registry.movement (new_plan);
CREATE INDEX ix_movement_new_fee ON registry.movement (new_fee);
CREATE INDEX ix_decision_movement_id ON registry.decision (movement_id);
CREATE INDEX ix_decision_staff_id ON registry.decision (staff_id);
CREATE INDEX ix_graduation_study_id ON registry.graduation (study_id);
CREATE INDEX ix_graduation_staff_id ON registry.graduation (staff_id);
CREATE INDEX ix_fee_major_id ON registry.fee (major_id);
CREATE INDEX ix_course_college_id ON teaching.course (college_id);
CREATE INDEX ix_requirement_course_id ON teaching.requirement (course_id);
CREATE INDEX ix_offering_course_id ON teaching.offering (course_id);
CREATE INDEX ix_timetable_offering_id ON teaching.timetable (offering_id);
CREATE INDEX ix_timetable_room_id ON teaching.timetable (room_id);
CREATE INDEX ix_enrollment_student_id ON teaching.enrollment (student_id);
CREATE INDEX ix_enrollment_term_id_offering_id ON teaching.enrollment (term_id,offering_id);
CREATE INDEX ix_attendance_timetable_id ON teaching.attendance (timetable_id);
CREATE INDEX ix_standing_term_id ON teaching.standing (term_id);
CREATE INDEX ix_aid_request_aid_id ON affairs.aid_request (aid_id);
CREATE INDEX ix_aid_request_staff_id ON affairs.aid_request (staff_id);
CREATE INDEX ix_aid_request_term_id ON affairs.aid_request (term_id);
CREATE INDEX ix_merit_student_id ON affairs.merit (student_id);
CREATE INDEX ix_merit_merit_type_id ON affairs.merit (merit_type_id);
CREATE INDEX ix_merit_staff_id ON affairs.merit (staff_id);
CREATE INDEX ix_indicator_period_id ON affairs.indicator (period_id);
CREATE INDEX ix_evaluation_student_id ON affairs.evaluation (student_id);
CREATE INDEX ix_component_indicator_id ON affairs.component (indicator_id);
CREATE INDEX ix_stay_student_id ON public.stay (student_id);
CREATE INDEX ix_stay_staff_id ON public.stay (staff_id);
CREATE INDEX ix_stay_dorm_id ON public.stay (dorm_id);
CREATE INDEX ix_stay_dorm_id_bed_no ON public.stay (dorm_id,bed_no);
CREATE INDEX ix_card_student_id ON public.card (student_id);
CREATE INDEX ix_ledger_card_id ON public.ledger (card_id);
CREATE INDEX ix_health_student_id ON public.health (student_id);
CREATE INDEX ix_employment_student_id ON public.employment (student_id);
CREATE INDEX ix_employment_employer_id ON public.employment (employer_id);
CREATE INDEX ix_employment_staff_id ON public.employment (staff_id);
CREATE INDEX ix_clearance_exit_item_id ON public.clearance (exit_item_id);
CREATE INDEX ix_clearance_staff_id ON public.clearance (staff_id);
CREATE INDEX ix_audit_log_account_id ON public.audit_log (account_id);
CREATE INDEX ix_advisor_cohort_id ON registry.advisor (cohort_id);
CREATE INDEX ix_advisor_staff_id ON registry.advisor (staff_id);
CREATE INDEX ix_study_student_id ON registry.study (student_id);
CREATE INDEX ix_study_major_id ON registry.study (major_id);
CREATE INDEX ix_study_plan_id ON registry.study (plan_id);
CREATE INDEX ix_study_fee_id ON registry.study (fee_id);
CREATE INDEX ix_exam_offering_id ON teaching.exam (offering_id);
CREATE INDEX ix_exam_room_id ON teaching.exam (room_id);
CREATE INDEX ix_seat_exam_id ON teaching.seat (exam_id);
CREATE INDEX ix_seat_term_id_enrollment_id ON teaching.seat (term_id,enrollment_id);
CREATE INDEX ix_seat_term_id ON teaching.seat (term_id);
CREATE INDEX ix_ruling_staff_id ON affairs.ruling (staff_id);
CREATE INDEX ix_snapshot_term_id_grade_id ON affairs.snapshot (term_id,grade_id);
CREATE INDEX ix_snapshot_term_id ON affairs.snapshot (term_id);
CREATE INDEX ix_recognition_study_id ON teaching.recognition (study_id);
CREATE INDEX ix_recognition_requirement_id ON teaching.recognition (requirement_id);
CREATE INDEX ix_recognition_term_id_grade_id ON teaching.recognition (term_id,grade_id);
CREATE INDEX ix_recognition_term_id ON teaching.recognition (term_id);
CREATE INDEX ix_prereq_later ON teaching.prereq (later);
CREATE INDEX ix_teaching_offering_id ON teaching.teaching (offering_id);
CREATE INDEX ix_membership_campus_role_id ON public.membership (campus_role_id);
CREATE INDEX ix_role_priv_privilege_def_id ON public.role_priv (privilege_def_id);
CREATE INDEX ix_workload_term_id ON teaching.workload (term_id);
CREATE INDEX ix_review_scope_period_id ON affairs.review_scope (period_id);
CREATE INDEX ix_review_scope_cohort_id ON affairs.review_scope (cohort_id);
CREATE INDEX ix_query_1 ON enrollment (student_id,term_id,state);
CREATE INDEX ix_query_2 ON enrollment (offering_id,state);
CREATE INDEX ix_query_3 ON grade (state,term_id,score);
CREATE INDEX ix_query_4 ON attendance (occurs,state);
CREATE INDEX ix_query_5 ON timetable (offering_id,state,weekday);
CREATE INDEX ix_query_6 ON ledger (card_id,occurred);
CREATE INDEX ix_query_7 ON audit_log (target_name,logged);
CREATE INDEX ix_query_8 ON study (student_id,kind,state);
CREATE INDEX ix_query_9 ON exam (offering_id,state);
CREATE INDEX ix_profile ON student USING gin (profile);
CREATE INDEX ix_intro ON course USING gin (to_tsvector('simple',intro));
CREATE UNIQUE INDEX uq_enrollment_term_id ON enrollment (term_id,student_id,offering_id) WHERE state='选课';
CREATE UNIQUE INDEX uq_study_student_id ON study (student_id) WHERE kind='主修' AND state='在读';
CREATE UNIQUE INDEX uq_advisor_cohort_id ON advisor (cohort_id) WHERE ends IS NULL;
CREATE UNIQUE INDEX uq_stay_dorm_id ON stay (dorm_id,bed_no) WHERE ends IS NULL;
CREATE UNIQUE INDEX uq_recognition_study_id ON recognition (study_id,requirement_id) WHERE state='已认定';
CREATE UNIQUE INDEX uq_seat_exam_id ON seat (exam_id,seat_no) WHERE state='有效';
CREATE UNIQUE INDEX uq_seat_term_id ON seat (term_id,enrollment_id,exam_id) WHERE state='有效';
CREATE UNIQUE INDEX uq_timetable_series_id ON timetable (series_id) WHERE state='已发布';
CREATE UNIQUE INDEX uq_exam_series_id ON exam (series_id) WHERE state='已发布';
