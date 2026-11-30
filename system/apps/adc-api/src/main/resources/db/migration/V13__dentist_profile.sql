-- V13：牙医简介（对外名片）
--
-- 背景：患者在小程序里挑医生时，只看得到「姓名 + 职称」，无从判断该挂谁。
-- 本表把医生对外可见的那部分信息单独抽出来——学历、院校、执业起始年、擅长、
-- 荣誉、一句话介绍、形象照，再加一行「上线前台账累计」，让历史病例数不至于
-- 因为系统刚上线而从 0 开始显示。
--
-- 为什么不塞进 dentist 表：dentist 是 employee 的子类表，装的是执业证书号、
-- 职称这类"管理口径"的字段，归 UC-06 资质维护；本表是"对外口径"的展示数据，
-- 两者的读写人与校验规则都不同（前者要求 ADMIN，后者患者也能读），
-- 混在一起会让「谁能看到什么」变得难以约束。一对一共用主键，改动互不影响。

CREATE TABLE dentist_profile (
  employee_id    INTEGER      PRIMARY KEY,
  avatar_path    VARCHAR(160) NOT NULL,
  education      VARCHAR(40)  NOT NULL,
  school         VARCHAR(80)  NOT NULL,
  graduate_year  INTEGER,
  practice_since INTEGER      NOT NULL CHECK (practice_since BETWEEN 1950 AND 2100),
  specialty_tags VARCHAR(120) NOT NULL,
  honors         TEXT,
  intro          VARCHAR(400),
  -- 系统上线前的病例台账（原系统/纸质档案汇总）。名片上的「累计挂号」=
  -- 本列 + appointment 实时计数，既不让老医生的历史归零，也不虚构新数据。
  baseline_cases INTEGER      NOT NULL DEFAULT 0 CHECK (baseline_cases >= 0),
  updated_time   TIMESTAMP    NOT NULL DEFAULT now(),
  CONSTRAINT fk_dp_employee FOREIGN KEY (employee_id) REFERENCES dentist(employee_id)
);

COMMENT ON TABLE  dentist_profile                IS '牙医简介（对外名片，与 dentist 一对一）';
COMMENT ON COLUMN dentist_profile.avatar_path    IS '形象照相对路径，前端拼服务地址后加载';
COMMENT ON COLUMN dentist_profile.practice_since IS '开始执业年份，执业年限由当前年份推算';
COMMENT ON COLUMN dentist_profile.honors         IS '荣誉/学术任职，一行一条，前端按换行拆条';
COMMENT ON COLUMN dentist_profile.baseline_cases IS '上线前已累计的挂号数（台账），与实时统计相加后展示';

INSERT INTO dentist_profile
  (employee_id, avatar_path, education, school, graduate_year, practice_since,
   specialty_tags, honors, intro, baseline_cases)
VALUES
  (1, '/dentists/chen-liqun.jpg', '口腔医学博士', '中山大学光华口腔医学院', 2013, 2013,
   '即刻种植、全口无牙颌重建、上颌窦提升',
   E'广东省口腔医学会种植专委会 委员\n2021 华南口腔种植病例大赛 一等奖\nITI 国际口腔种植学会 会员\n以第一作者发表 SCI 论文 6 篇',
   '十余年种植临床经验，累计完成种植手术 3000 余例。擅长骨量不足条件下的即刻种植与全口重建，坚持"能留则留、能少则少"，方案里会把不做的理由也讲清楚。',
   1860),

  (2, '/dentists/zhou-min.jpg', '口腔医学硕士', '武汉大学口腔医学院', 2016, 2016,
   '显微根管治疗、根管再治疗、活髓保存',
   E'中华口腔医学会牙体牙髓病学专委会 会员\n2022 全国显微根管治疗病例展评 银奖\n院内感染控制培训 讲师',
   '专注显微根管与根管再治疗，年完成根管治疗 600 余例。操作细、麻药用量克制，怕疼的患者和小朋友多半会点名找她。',
   1290),

  (3, '/dentists/huang-zhiyuan.jpg', '口腔医学硕士', '四川大学华西口腔医学院', 2018, 2018,
   '全瓷冠桥、前牙美学贴面、数字化咬合重建',
   E'中华口腔医学会口腔修复学专委会 会员\n2023 省级青年医师病例汇报 优秀奖\n数字化种植导板设计 认证医师',
   '主攻前牙美学修复与全瓷冠桥，重视咬合设计与长期预后。习惯先做口扫模拟效果、确认后再备牙，沟通耐心。',
   640);
