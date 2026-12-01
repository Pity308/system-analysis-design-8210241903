-- V16：只保留天河店对外营业，全体牙医在天河店排班
--
-- 为什么是「停业」而不是 DELETE：
--   appointment / visit / statement 都引用 clinic_id，删门店会断外键；
--   历史报表也按门店统计，删掉等于篡改历史。停业 = 不再对外接诊，数据仍然完整。
--
-- 为什么连执业点一起收：
--   牙医3 原本挂在深圳福田店（clinic 4）。只停业不改执业点，他的可约时段仍会落在
--   一家停业门店上，前端按「营业」过滤后就查不到他——看起来像医生消失了。
--   把全员执业点收到天河店，并把主诊标记移过来，才和「全部医生在天河店」一致。

UPDATE clinic SET status = '停业' WHERE clinic_id <> 1;

COMMENT ON COLUMN clinic.status IS '营业/停业；本期只有广州天河店对外营业，其余门店停业并保留历史数据';

-- 全体牙医挂到天河店；已存在的行升级为主诊
INSERT INTO dentist_clinic (employee_id, clinic_id, schedule_note, is_primary)
SELECT d.employee_id, 1, '天河店全职', 1
FROM dentist d
ON CONFLICT (employee_id, clinic_id)
DO UPDATE SET is_primary = 1, schedule_note = '天河店全职';

-- 其余执业点保留行、取消主诊标记：历史排班与报表仍可追溯
UPDATE dentist_clinic SET is_primary = 0 WHERE clinic_id <> 1;

-- 全体牙医在天河店铺一年班。
-- V12 只铺了牙医 1、3，牙医 2（周敏）一直没班——她的可约时段是空的。
INSERT INTO dentist_schedule (employee_id, clinic_id, work_date, start_time, end_time)
SELECT d.employee_id, 1, g.work_date, TIME '09:00:00', TIME '18:00:00'
FROM generate_series(CURRENT_DATE, CURRENT_DATE + INTERVAL '1 year', INTERVAL '1 day') AS g(work_date)
CROSS JOIN dentist d
ON CONFLICT (employee_id, work_date, start_time) DO NOTHING;


-- 关键一步：把已有的排班整体迁到天河店。
-- dentist_schedule 的唯一键是 (employee_id, work_date, start_time)，不含 clinic_id，
-- 所以牙医3 在福田店已有的班次会让上面那条 INSERT 因冲突被跳过——
-- 结果人还挂在停业门店上，前台看就是"这位医生没有班"。UPDATE 不会撞唯一键，最省事。
UPDATE dentist_schedule SET clinic_id = 1 WHERE clinic_id <> 1;

COMMENT ON TABLE dentist_schedule IS '牙医排班；V16 起全体牙医在天河店每日 09:00–18:00，按部署日滚动一年';
