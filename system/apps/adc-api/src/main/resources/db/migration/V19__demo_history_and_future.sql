-- V19：11 月已完成就诊 + 12 月未来预约（课程演示的"有数据"）
--
-- 目的很具体：新装一套系统点开报表，如果 11 月全是 0，"季度业绩""经营报表"两张页面
-- 就没有东西可讲；小程序与官网也只能看到一条预置预约。这里补一批可信的历史：
--
--   8 位患者（手机号 139000100xx 段，与真实档案不冲突）
--   12 条 11 月预约（已就诊）+ 对应就诊记录：三位牙医轮换，主诉/诊断/牙位各不同
--       预约与就诊用 appointment_id 关联起来，否则报表里会出现"有 13 次就诊、0 次到诊"
--   12 张结算单：7 张已结算、5 张待支付，合计已收 5520 / 待收 2760
--   10 条 12 月预约：渠道覆盖电话/到店/小程序/网站，时间错开三位牙医
--
-- 所有插入都带 NOT EXISTS 守卫，重复执行不会翻倍；金额严格等于治疗明细合计，
-- 避免出现"结算单 460、明细 380"这种对不上账的脏数据。

-- ---------------- 8 位患者 ----------------
INSERT INTO patient (full_name, gender, birth_date, phone, created_date, note)
SELECT t.name, t.gender, t.birth, t.phone, CURRENT_DATE - 45, '演示数据（V19）'
FROM (VALUES
  ('韦志远', 'M', DATE '1988-03-12', '13900010001'),
  ('蒋文静', 'F', DATE '1995-07-21', '13900010002'),
  ('邓海涛', 'M', DATE '1979-11-05', '13900010003'),
  ('苏晴',   'F', DATE '2001-02-18', '13900010004'),
  ('高远',   'M', DATE '1992-09-30', '13900010005'),
  ('罗敏',   'F', DATE '1985-05-16', '13900010006'),
  ('蔡明轩', 'M', DATE '2003-12-08', '13900010007'),
  ('叶蓉',   'F', DATE '1990-08-24', '13900010008')
) AS t(name, gender, birth, phone)
WHERE NOT EXISTS (SELECT 1 FROM patient p WHERE p.phone = t.phone);

-- ---------------- 11 月就诊（12 条） ----------------
INSERT INTO visit (patient_id, employee_id, clinic_id, arrival_time, end_time,
                   chief_complaint, diagnosis, status, recorded_time)
SELECT p.patient_id, t.emp, 1, t.at, t.at + INTERVAL '45 minutes',
       t.cc, t.dx, '已完成', t.at + INTERVAL '5 minutes'
FROM (VALUES
  ('13900010001', 1, TIMESTAMP '2026-11-03 09:00', '右下后牙咬合痛三天',        '深龋（46 牙）'),
  ('13900010002', 2, TIMESTAMP '2026-11-05 10:00', '刷牙时牙龈出血半年',        '慢性龈炎'),
  ('13900010003', 3, TIMESTAMP '2026-11-07 14:00', '前牙缺损影响美观',          '牙体缺损（11 牙）'),
  ('13900010004', 2, TIMESTAMP '2026-11-10 09:30', '左上后牙夜间自发痛',        '急性牙髓炎（26 牙）'),
  ('13900010005', 1, TIMESTAMP '2026-11-12 15:00', '右下智齿反复肿痛',          '阻生齿（48 牙）'),
  ('13900010006', 3, TIMESTAMP '2026-11-14 11:00', '牙齿发黄，想改善颜色',      '外源性色素沉着'),
  ('13900010007', 2, TIMESTAMP '2026-11-17 10:30', '牙齿不齐，咨询矫正方案',    '错颌畸形（轻度拥挤）'),
  ('13900010008', 1, TIMESTAMP '2026-11-19 14:30', '右下后牙进食塞牙',          '继发龋（46 牙）'),
  ('13900010001', 1, TIMESTAMP '2026-11-21 09:30', '补牙后复查',                '充填体完好，咬合正常'),
  ('13900010002', 2, TIMESTAMP '2026-11-24 16:00', '右上后牙冷热敏感',          '磨耗（16 牙）'),
  ('13900010003', 3, TIMESTAMP '2026-11-26 10:00', '全瓷冠试戴',                '全瓷冠就位良好，边缘密合'),
  ('13900010005', 1, TIMESTAMP '2026-11-28 11:30', '刷牙出血，偶有口臭',        '菌斑性龈炎')
) AS t(phone, emp, at, cc, dx)
JOIN patient p ON p.phone = t.phone
WHERE NOT EXISTS (
  SELECT 1 FROM visit v WHERE v.patient_id = p.patient_id AND v.arrival_time = t.at
);

-- ---------------- 11 月预约（已就诊，与上面的就诊一一对应） ----------------
-- 先有预约再到诊，是这家诊所的真实动线；报表的到诊率据此计算，
-- 只造 visit 不造 appointment 会让"到诊率 0%、却有 13 次就诊"，一眼假。
INSERT INTO appointment (appointment_no, patient_id, employee_id, clinic_id,
                         appointment_time, expected_minutes, channel, status,
                         created_time, note)
SELECT t.no, p.patient_id, t.emp, 1, t.at, 60, t.channel, '已就诊',
       t.at - INTERVAL '2 days', '演示数据（V19）'
FROM (VALUES
  ('13900010001', 1, TIMESTAMP '2026-11-03 09:00', '电话',   'GZTH202611038001'),
  ('13900010002', 2, TIMESTAMP '2026-11-05 10:00', '小程序', 'GZTH202611058002'),
  ('13900010003', 3, TIMESTAMP '2026-11-07 14:00', '网站',   'GZTH202611078003'),
  ('13900010004', 2, TIMESTAMP '2026-11-10 09:30', '电话',   'GZTH202611108004'),
  ('13900010005', 1, TIMESTAMP '2026-11-12 15:00', '到店',   'GZTH202611128005'),
  ('13900010006', 3, TIMESTAMP '2026-11-14 11:00', '小程序', 'GZTH202611148006'),
  ('13900010007', 2, TIMESTAMP '2026-11-17 10:30', '电话',   'GZTH202611178007'),
  ('13900010008', 1, TIMESTAMP '2026-11-19 14:30', '小程序', 'GZTH202611198008'),
  ('13900010001', 1, TIMESTAMP '2026-11-21 09:30', '电话',   'GZTH202611218009'),
  ('13900010002', 2, TIMESTAMP '2026-11-24 16:00', '小程序', 'GZTH202611248010'),
  ('13900010003', 3, TIMESTAMP '2026-11-26 10:00', '电话',   'GZTH202611268011'),
  ('13900010005', 1, TIMESTAMP '2026-11-28 11:30', '到店',   'GZTH202611288012')
) AS t(phone, emp, at, channel, no)
JOIN patient p ON p.phone = t.phone
WHERE NOT EXISTS (SELECT 1 FROM appointment a WHERE a.appointment_no = t.no)
  -- 该牙医这段时间已被占就跳过：线上库是真人操作过的，不能假定种子时段空着
  AND NOT EXISTS (
    SELECT 1 FROM appointment a2
    WHERE a2.employee_id = t.emp
      AND a2.status <> '已取消'
      AND t.at < a2.appointment_time + make_interval(mins => a2.expected_minutes)
      AND a2.appointment_time < t.at + make_interval(mins => 60)
  );

-- 把就诊挂到对应预约上（visit.appointment_id 唯一，故按患者 + 到诊时间精确匹配）
UPDATE visit v
   SET appointment_id = a.appointment_id
  FROM appointment a
 WHERE a.patient_id = v.patient_id
   AND a.appointment_time = v.arrival_time
   AND a.status = '已就诊'
   AND v.appointment_id IS NULL
   AND NOT EXISTS (SELECT 1 FROM visit v2 WHERE v2.appointment_id = a.appointment_id);

-- ---------------- 治疗明细（金额 = 单价 × 数量） ----------------
INSERT INTO visit_treatment (visit_id, item_id, tooth_code, quantity, consumed_units,
                             unit_price, subtotal, executed_time)
SELECT v.visit_id, t.item, t.tooth, t.qty, t.qty, t.price, t.price * t.qty, v.arrival_time
FROM (VALUES
  ('13900010001', TIMESTAMP '2026-11-03 09:00', 1, NULL::varchar, 1, 80.00),
  ('13900010001', TIMESTAMP '2026-11-03 09:00', 3, '46',          1, 380.00),
  ('13900010002', TIMESTAMP '2026-11-05 10:00', 1, NULL::varchar, 1, 80.00),
  ('13900010002', TIMESTAMP '2026-11-05 10:00', 2, NULL::varchar, 1, 280.00),
  ('13900010003', TIMESTAMP '2026-11-07 14:00', 1, NULL::varchar, 1, 80.00),
  ('13900010003', TIMESTAMP '2026-11-07 14:00', 8, '11',          1, 2800.00),
  ('13900010004', TIMESTAMP '2026-11-10 09:30', 1, NULL::varchar, 1, 80.00),
  ('13900010004', TIMESTAMP '2026-11-10 09:30', 5, '26',          1, 1500.00),
  ('13900010005', TIMESTAMP '2026-11-12 15:00', 1, NULL::varchar, 1, 80.00),
  ('13900010005', TIMESTAMP '2026-11-12 15:00', 7, '48',          1, 1200.00),
  ('13900010006', TIMESTAMP '2026-11-14 11:00', 2, NULL::varchar, 1, 280.00),
  ('13900010007', TIMESTAMP '2026-11-17 10:30', 1, NULL::varchar, 1, 80.00),
  ('13900010008', TIMESTAMP '2026-11-19 14:30', 1, NULL::varchar, 1, 80.00),
  ('13900010008', TIMESTAMP '2026-11-19 14:30', 3, '46',          1, 380.00),
  ('13900010001', TIMESTAMP '2026-11-21 09:30', 1, NULL::varchar, 1, 80.00),
  ('13900010002', TIMESTAMP '2026-11-24 16:00', 1, NULL::varchar, 1, 80.00),
  ('13900010002', TIMESTAMP '2026-11-24 16:00', 3, '16',          1, 380.00),
  ('13900010003', TIMESTAMP '2026-11-26 10:00', 1, NULL::varchar, 1, 80.00),
  ('13900010005', TIMESTAMP '2026-11-28 11:30', 2, NULL::varchar, 1, 280.00)
) AS t(phone, at, item, tooth, qty, price)
JOIN patient p ON p.phone = t.phone
JOIN visit v ON v.patient_id = p.patient_id AND v.arrival_time = t.at
WHERE NOT EXISTS (
  SELECT 1 FROM visit_treatment x WHERE x.visit_id = v.visit_id AND x.item_id = t.item
);

-- ---------------- 结算单（7 已结算 / 5 待支付） ----------------
INSERT INTO statement (statement_no, visit_id, patient_id, issue_date,
                       treatment_fee, material_fee, discount, total_due,
                       paid_amount, payment_method, payment_time, status)
SELECT t.no, v.visit_id, v.patient_id, v.arrival_time::date,
       t.total, 0.00, 0.00, t.total,
       t.paid,
       CASE WHEN t.paid > 0 THEN t.method END,
       CASE WHEN t.paid > 0 THEN v.arrival_time + INTERVAL '1 hour' END,
       CASE WHEN t.paid > 0 THEN '已结算' ELSE '待支付' END
FROM (VALUES
  ('13900010001', TIMESTAMP '2026-11-03 09:00', 'GZTH202611038011', 460.00,  460.00, '微信'),
  ('13900010002', TIMESTAMP '2026-11-05 10:00', 'GZTH202611058012', 360.00,    0.00, NULL::varchar),
  ('13900010003', TIMESTAMP '2026-11-07 14:00', 'GZTH202611078013', 2880.00, 2880.00, '支付宝'),
  ('13900010004', TIMESTAMP '2026-11-10 09:30', 'GZTH202611108014', 1580.00,   0.00, NULL::varchar),
  ('13900010005', TIMESTAMP '2026-11-12 15:00', 'GZTH202611128015', 1280.00, 1280.00, '微信'),
  ('13900010006', TIMESTAMP '2026-11-14 11:00', 'GZTH202611148016', 280.00,   280.00, '现金'),
  ('13900010007', TIMESTAMP '2026-11-17 10:30', 'GZTH202611178017', 80.00,      0.00, NULL::varchar),
  ('13900010008', TIMESTAMP '2026-11-19 14:30', 'GZTH202611198018', 460.00,   460.00, '微信'),
  ('13900010001', TIMESTAMP '2026-11-21 09:30', 'GZTH202611218019', 80.00,     80.00, '微信'),
  ('13900010002', TIMESTAMP '2026-11-24 16:00', 'GZTH202611248020', 460.00,     0.00, NULL::varchar),
  ('13900010003', TIMESTAMP '2026-11-26 10:00', 'GZTH202611268021', 80.00,     80.00, '微信'),
  ('13900010005', TIMESTAMP '2026-11-28 11:30', 'GZTH202611288022', 280.00,     0.00, NULL::varchar)
) AS t(phone, at, no, total, paid, method)
JOIN patient p ON p.phone = t.phone
JOIN visit v ON v.patient_id = p.patient_id AND v.arrival_time = t.at
WHERE NOT EXISTS (SELECT 1 FROM statement s WHERE s.statement_no = t.no);

-- 收款流水：只给已结算的那几张补一条支付记录
INSERT INTO payment (statement_id, amount, method, status, paid_at)
SELECT s.statement_id, s.paid_amount, s.payment_method, '成功', s.payment_time
FROM statement s
WHERE s.statement_no IN ('GZTH202611038011', 'GZTH202611078013', 'GZTH202611128015',
                         'GZTH202611148016', 'GZTH202611198018', 'GZTH202611218019',
                         'GZTH202611268021')
  AND s.paid_amount > 0
  AND NOT EXISTS (SELECT 1 FROM payment pm WHERE pm.statement_id = s.statement_id);

-- ---------------- 12 月预约（10 条，待就诊） ----------------
INSERT INTO appointment (appointment_no, patient_id, employee_id, clinic_id,
                         appointment_time, expected_minutes, channel, status,
                         created_time, note)
SELECT t.no, p.patient_id, t.emp, 1, t.at, t.mins, t.channel, '待就诊',
       t.at - INTERVAL '3 days', '演示数据（V19）'
FROM (VALUES
  ('13900010001', 1, TIMESTAMP '2026-12-03 09:00', 60, '电话',   'GZTH202612038031'),
  ('13900010002', 2, TIMESTAMP '2026-12-04 10:00', 30, '小程序', 'GZTH202612048032'),
  ('13900010003', 3, TIMESTAMP '2026-12-05 14:00', 30, '网站',   'GZTH202612058033'),
  ('13900010004', 2, TIMESTAMP '2026-12-08 09:30', 60, '小程序', 'GZTH202612088034'),
  ('13900010005', 1, TIMESTAMP '2026-12-10 15:00', 30, '到店',   'GZTH202612108035'),
  ('13900010006', 3, TIMESTAMP '2026-12-12 11:00', 60, '电话',   'GZTH202612128036'),
  ('13900010007', 2, TIMESTAMP '2026-12-15 10:30', 30, '小程序', 'GZTH202612158037'),
  ('13900010008', 1, TIMESTAMP '2026-12-17 14:30', 30, '网站',   'GZTH202612178038'),
  ('13900010001', 1, TIMESTAMP '2026-12-19 09:00', 30, '电话',   'GZTH202612198039'),
  ('13900010002', 2, TIMESTAMP '2026-12-22 16:00', 60, '小程序', 'GZTH202612228040')
) AS t(phone, emp, at, mins, channel, no)
JOIN patient p ON p.phone = t.phone
WHERE NOT EXISTS (SELECT 1 FROM appointment a WHERE a.appointment_no = t.no)
  -- 线上已有真人预约（例如周敏 12-04 10:00），撞上就跳过，不能把整个迁移搞挂
  AND NOT EXISTS (
    SELECT 1 FROM appointment a2
    WHERE a2.employee_id = t.emp
      AND a2.status <> '已取消'
      AND t.at < a2.appointment_time + make_interval(mins => a2.expected_minutes)
      AND a2.appointment_time < t.at + make_interval(mins => t.mins)
  );

-- 预约的治疗需求
INSERT INTO appointment_treatment (appointment_id, item_id)
SELECT a.appointment_id, t.item
FROM (VALUES
  ('GZTH202612038031', 1), ('GZTH202612038031', 3),
  ('GZTH202612048032', 2),
  ('GZTH202612058033', 1),
  ('GZTH202612088034', 1), ('GZTH202612088034', 5),
  ('GZTH202612108035', 1),
  ('GZTH202612128036', 1), ('GZTH202612128036', 8),
  ('GZTH202612158037', 1),
  ('GZTH202612178038', 2),
  ('GZTH202612198039', 1),
  ('GZTH202612228040', 1), ('GZTH202612228040', 3)
) AS t(no, item)
JOIN appointment a ON a.appointment_no = t.no
WHERE NOT EXISTS (
  SELECT 1 FROM appointment_treatment x
  WHERE x.appointment_id = a.appointment_id AND x.item_id = t.item
);
