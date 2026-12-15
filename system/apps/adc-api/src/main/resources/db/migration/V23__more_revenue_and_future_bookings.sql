-- V23：补充"过去收入"与"未来一个月预约"
--
-- 审核时两个观感问题：
--   1) 11 月只有 12 条就诊，图表偏薄；12 月上半月几乎没有已结算的收入；
--   2) 12 月预约大多过期被判未到诊，未来一个月（12/16 起）显得没人约。
--
-- 本迁移做两件事：
--   A. 过去 14 条已完成就诊（11 月 8 条 + 12 月上半月 6 条），每条都有预约、治疗明细、
--      已结算单与支付流水。金额严格等于明细合计：11 月 +6640，12 月 +3360，合计 +10000。
--   B. 未来 24 条待就诊预约，用 CURRENT_DATE 动态排期（+1 到 +28 天），三位牙医轮换，
--      渠道覆盖电话/到店/小程序/网站，含全瓷冠的预约固定排给有修复资质的黄志远。
--
-- 两条硬约束：
--   - 每条插入都 NOT EXISTS 去重，重复执行不翻倍；
--   - 预约插入前先判"同医生时段重叠"，撞上就跳过/换档，绝不触发排他约束（V19 的教训）。

-- =============== A. 过去 14 条已完成就诊（已结算） ===============

-- A1. 预约（状态已就诊）
INSERT INTO appointment (appointment_no, patient_id, employee_id, clinic_id,
                         appointment_time, expected_minutes, channel, status,
                         created_time, note)
SELECT t.no, p.patient_id, t.emp, 1, t.at, 45, t.channel, '已就诊',
       t.at - INTERVAL '2 days', '演示数据（V23）'
FROM (VALUES
  ('13900010001', 2, TIMESTAMP '2026-11-04 10:00', '电话',   'GZTH202611048091'),
  ('13900010002', 3, TIMESTAMP '2026-11-06 15:00', '小程序', 'GZTH202611068092'),
  ('13900010003', 1, TIMESTAMP '2026-11-08 09:00', '网站',   'GZTH202611088093'),
  ('13900010004', 3, TIMESTAMP '2026-11-11 10:30', '电话',   'GZTH202611118094'),
  ('13900010005', 2, TIMESTAMP '2026-11-13 14:30', '到店',   'GZTH202611138095'),
  ('13900010006', 1, TIMESTAMP '2026-11-18 09:30', '小程序', 'GZTH202611188096'),
  ('13900010007', 3, TIMESTAMP '2026-11-20 15:00', '网站',   'GZTH202611208097'),
  ('13900010008', 2, TIMESTAMP '2026-11-25 10:00', '电话',   'GZTH202611258098'),
  ('13900010001', 1, TIMESTAMP '2026-12-02 09:00', '到店',   'GZTH202612028099'),
  ('13900010002', 3, TIMESTAMP '2026-12-03 14:00', '小程序', 'GZTH202612038100'),
  ('13900010003', 2, TIMESTAMP '2026-12-05 10:30', '电话',   'GZTH202612058101'),
  ('13900010004', 1, TIMESTAMP '2026-12-09 09:30', '网站',   'GZTH202612098102'),
  ('13900010005', 3, TIMESTAMP '2026-12-11 15:00', '小程序', 'GZTH202612118103'),
  ('13900010006', 2, TIMESTAMP '2026-12-14 10:00', '电话',   'GZTH202612148104')
) AS t(phone, emp, at, channel, no)
JOIN patient p ON p.phone = t.phone
WHERE NOT EXISTS (SELECT 1 FROM appointment a WHERE a.appointment_no = t.no)
  AND NOT EXISTS (
    SELECT 1 FROM appointment a2
     WHERE a2.employee_id = t.emp
       AND a2.status <> '已取消'
       AND t.at < a2.appointment_time + make_interval(mins => a2.expected_minutes)
       AND a2.appointment_time < t.at + INTERVAL '45 minutes'
  );

-- A2. 就诊记录
INSERT INTO visit (patient_id, employee_id, clinic_id, arrival_time, end_time,
                   chief_complaint, diagnosis, status, recorded_time)
SELECT p.patient_id, t.emp, 1, t.at, t.at + INTERVAL '40 minutes',
       t.cc, t.dx, '已完成', t.at + INTERVAL '5 minutes'
FROM (VALUES
  ('13900010001', 2, TIMESTAMP '2026-11-04 10:00', '左上后牙遇冷敏感一周',       '深龋（24 牙）'),
  ('13900010002', 3, TIMESTAMP '2026-11-06 15:00', '牙龈出血，晨起口臭',         '慢性龈炎'),
  ('13900010003', 1, TIMESTAMP '2026-11-08 09:00', '右下后牙咬合痛三天',         '根尖周炎（46 牙）'),
  ('13900010004', 3, TIMESTAMP '2026-11-11 10:30', '前牙变色，想美白',           '氟斑牙（11 牙）'),
  ('13900010005', 2, TIMESTAMP '2026-11-13 14:30', '右下后牙反复肿痛',           '智齿冠周炎（48 牙）'),
  ('13900010006', 1, TIMESTAMP '2026-11-18 09:30', '牙齿发黄，想改善颜色',       '外源性着色'),
  ('13900010007', 3, TIMESTAMP '2026-11-20 15:00', '牙结石多，刷牙刷不干净',     '龈上牙石'),
  ('13900010008', 2, TIMESTAMP '2026-11-25 10:00', '右下后牙塞牙',               '继发龋（47 牙）'),
  ('13900010001', 1, TIMESTAMP '2026-12-02 09:00', '种植术后复查',               '种植体周软组织愈合良好'),
  ('13900010002', 3, TIMESTAMP '2026-12-03 14:00', '刷牙出血',                   '慢性龈炎'),
  ('13900010003', 2, TIMESTAMP '2026-12-05 10:30', '右上后牙夜间痛',             '急性牙髓炎（16 牙）'),
  ('13900010004', 1, TIMESTAMP '2026-12-09 09:30', '左上后牙见黑线',             '浅龋（26 牙）'),
  ('13900010005', 3, TIMESTAMP '2026-12-11 15:00', '要求洁牙',                   '龈上牙石'),
  ('13900010006', 2, TIMESTAMP '2026-12-14 10:00', '左下智齿反复肿痛',           '阻生齿（38 牙）')
) AS t(phone, emp, at, cc, dx)
JOIN patient p ON p.phone = t.phone
WHERE NOT EXISTS (
  SELECT 1 FROM visit v WHERE v.patient_id = p.patient_id AND v.arrival_time = t.at
);

-- A3. 治疗明细（金额 = 单价 × 数量）
INSERT INTO visit_treatment (visit_id, item_id, tooth_code, quantity, consumed_units,
                             unit_price, subtotal, executed_time)
SELECT v.visit_id, t.item, t.tooth, t.qty, t.qty, t.price, t.price * t.qty, v.arrival_time
FROM (VALUES
  ('13900010001', TIMESTAMP '2026-11-04 10:00', 1, NULL::varchar, 1, 80.00),
  ('13900010001', TIMESTAMP '2026-11-04 10:00', 3, '24',          1, 380.00),
  ('13900010002', TIMESTAMP '2026-11-06 15:00', 2, NULL::varchar, 1, 280.00),
  ('13900010003', TIMESTAMP '2026-11-08 09:00', 1, NULL::varchar, 1, 80.00),
  ('13900010003', TIMESTAMP '2026-11-08 09:00', 5, '46',          1, 1500.00),
  ('13900010004', TIMESTAMP '2026-11-11 10:30', 1, NULL::varchar, 1, 80.00),
  ('13900010004', TIMESTAMP '2026-11-11 10:30', 8, '11',          1, 2800.00),
  ('13900010005', TIMESTAMP '2026-11-13 14:30', 1, NULL::varchar, 1, 80.00),
  ('13900010005', TIMESTAMP '2026-11-13 14:30', 6, '48',          1, 260.00),
  ('13900010006', TIMESTAMP '2026-11-18 09:30', 1, NULL::varchar, 1, 80.00),
  ('13900010006', TIMESTAMP '2026-11-18 09:30', 2, NULL::varchar, 1, 280.00),
  ('13900010007', TIMESTAMP '2026-11-20 15:00', 2, NULL::varchar, 1, 280.00),
  ('13900010008', TIMESTAMP '2026-11-25 10:00', 1, NULL::varchar, 1, 80.00),
  ('13900010008', TIMESTAMP '2026-11-25 10:00', 3, '47',          1, 380.00),
  ('13900010001', TIMESTAMP '2026-12-02 09:00', 1, NULL::varchar, 1, 80.00),
  ('13900010002', TIMESTAMP '2026-12-03 14:00', 2, NULL::varchar, 1, 280.00),
  ('13900010003', TIMESTAMP '2026-12-05 10:30', 1, NULL::varchar, 1, 80.00),
  ('13900010003', TIMESTAMP '2026-12-05 10:30', 4, '16',          1, 900.00),
  ('13900010004', TIMESTAMP '2026-12-09 09:30', 1, NULL::varchar, 1, 80.00),
  ('13900010004', TIMESTAMP '2026-12-09 09:30', 3, '26',          1, 380.00),
  ('13900010005', TIMESTAMP '2026-12-11 15:00', 2, NULL::varchar, 1, 280.00),
  ('13900010006', TIMESTAMP '2026-12-14 10:00', 1, NULL::varchar, 1, 80.00),
  ('13900010006', TIMESTAMP '2026-12-14 10:00', 7, '38',          1, 1200.00)
) AS t(phone, at, item, tooth, qty, price)
JOIN patient p ON p.phone = t.phone
JOIN visit v ON v.patient_id = p.patient_id AND v.arrival_time = t.at
WHERE NOT EXISTS (
  SELECT 1 FROM visit_treatment x WHERE x.visit_id = v.visit_id AND x.item_id = t.item
);

-- A4. 结算单（全部已结算）
INSERT INTO statement (statement_no, visit_id, patient_id, issue_date,
                       treatment_fee, material_fee, discount, total_due,
                       paid_amount, payment_method, payment_time, status)
SELECT t.no, v.visit_id, v.patient_id, v.arrival_time::date,
       t.total, 0.00, 0.00, t.total,
       t.total, t.method, v.arrival_time + INTERVAL '50 minutes', '已结算'
FROM (VALUES
  ('13900010001', TIMESTAMP '2026-11-04 10:00', 'GZTH202611048091', 460.00,  '微信'),
  ('13900010002', TIMESTAMP '2026-11-06 15:00', 'GZTH202611068092', 280.00,  '微信'),
  ('13900010003', TIMESTAMP '2026-11-08 09:00', 'GZTH202611088093', 1580.00, '支付宝'),
  ('13900010004', TIMESTAMP '2026-11-11 10:30', 'GZTH202611118094', 2880.00, '微信'),
  ('13900010005', TIMESTAMP '2026-11-13 14:30', 'GZTH202611138095', 340.00,  '现金'),
  ('13900010006', TIMESTAMP '2026-11-18 09:30', 'GZTH202611188096', 360.00,  '微信'),
  ('13900010007', TIMESTAMP '2026-11-20 15:00', 'GZTH202611208097', 280.00,  '微信'),
  ('13900010008', TIMESTAMP '2026-11-25 10:00', 'GZTH202611258098', 460.00,  '支付宝'),
  ('13900010001', TIMESTAMP '2026-12-02 09:00', 'GZTH202612028099', 80.00,   '微信'),
  ('13900010002', TIMESTAMP '2026-12-03 14:00', 'GZTH202612038100', 280.00,  '微信'),
  ('13900010003', TIMESTAMP '2026-12-05 10:30', 'GZTH202612058101', 980.00,  '支付宝'),
  ('13900010004', TIMESTAMP '2026-12-09 09:30', 'GZTH202612098102', 460.00,  '微信'),
  ('13900010005', TIMESTAMP '2026-12-11 15:00', 'GZTH202612118103', 280.00,  '微信'),
  ('13900010006', TIMESTAMP '2026-12-14 10:00', 'GZTH202612148104', 1280.00, '支付宝')
) AS t(phone, at, no, total, method)
JOIN patient p ON p.phone = t.phone
JOIN visit v ON v.patient_id = p.patient_id AND v.arrival_time = t.at
WHERE NOT EXISTS (SELECT 1 FROM statement s WHERE s.statement_no = t.no);

-- A5. 支付流水
INSERT INTO payment (statement_id, amount, method, status, paid_at)
SELECT s.statement_id, s.paid_amount, s.payment_method, '成功', s.payment_time
FROM statement s
WHERE s.statement_no IN ('GZTH202611048091', 'GZTH202611068092', 'GZTH202611088093',
                         'GZTH202611118094', 'GZTH202611138095', 'GZTH202611188096',
                         'GZTH202611208097', 'GZTH202611258098', 'GZTH202612028099',
                         'GZTH202612038100', 'GZTH202612058101', 'GZTH202612098102',
                         'GZTH202612118103', 'GZTH202612148104')
  AND s.paid_amount > 0
  AND NOT EXISTS (SELECT 1 FROM payment pm WHERE pm.statement_id = s.statement_id);

-- A6. 把就诊挂到对应预约上
UPDATE visit v
   SET appointment_id = a.appointment_id
  FROM appointment a
 WHERE a.patient_id = v.patient_id
   AND a.appointment_time = v.arrival_time
   AND a.status = '已就诊'
   AND v.appointment_id IS NULL
   AND NOT EXISTS (SELECT 1 FROM visit v2 WHERE v2.appointment_id = a.appointment_id);

-- =============== B. 未来 24 条预约（待就诊） ===============
DO $$
DECLARE
    patients  INTEGER[];
    cands30   TIME[] := ARRAY['08:30','09:00','09:30','10:00','10:30','11:00','11:30',
                              '14:00','14:30','15:00','15:30','16:00','16:30','17:00'];
    cands60   TIME[] := ARRAY['08:30','09:00','09:30','10:00','10:30','11:00',
                              '14:00','14:30','15:00','15:30','16:00','16:30','17:00'];
    i         INTEGER;
    d         DATE;
    emp       INTEGER;
    mins      INTEGER;
    picked    TIME;
    pid       INTEGER;
    no        VARCHAR(24);
    ch        TEXT;
    item_ids  INTEGER[];
BEGIN
    SELECT array_agg(patient_id ORDER BY patient_id) INTO patients
      FROM patient WHERE phone LIKE '1390001000%';
    IF patients IS NULL THEN
        RAISE NOTICE 'V23: 演示患者不存在，跳过未来预约';
        RETURN;
    END IF;

    FOR i IN 1..24 LOOP
        d   := CURRENT_DATE + 1 + ((i - 1) * 27) / 24;
        emp := ((i - 1) % 3) + 1;
        mins := CASE WHEN i % 4 = 0 THEN 60 ELSE 30 END;
        pid := patients[((i - 1) % array_length(patients, 1)) + 1];
        ch  := CASE i % 4 WHEN 0 THEN '小程序' WHEN 1 THEN '电话' WHEN 2 THEN '网站' ELSE '到店' END;

        item_ids := CASE i % 8
                      WHEN 0 THEN ARRAY[1, 3]
                      WHEN 1 THEN ARRAY[2]
                      WHEN 2 THEN ARRAY[1, 5]
                      WHEN 3 THEN ARRAY[1, 7]
                      WHEN 4 THEN ARRAY[1, 2]
                      WHEN 5 THEN ARRAY[1, 3]
                      WHEN 6 THEN ARRAY[1]
                      ELSE ARRAY[1, 8]
                    END;
        -- 全瓷冠只有黄志远（3）有修复资质，含该项目的预约固定给他
        IF 8 = ANY(item_ids) THEN
            emp := 3;
        END IF;

        picked := NULL;
        IF mins = 60 THEN
            SELECT t INTO picked FROM unnest(cands60) AS t
             WHERE NOT EXISTS (SELECT 1 FROM appointment a
                                WHERE a.employee_id = emp AND a.status <> '已取消'
                                  AND (d + t) < a.appointment_time + make_interval(mins => a.expected_minutes)
                                  AND a.appointment_time < (d + t) + INTERVAL '60 minutes')
             ORDER BY array_position(cands60, t) LIMIT 1;
        ELSE
            SELECT t INTO picked FROM unnest(cands30) AS t
             WHERE NOT EXISTS (SELECT 1 FROM appointment a
                                WHERE a.employee_id = emp AND a.status <> '已取消'
                                  AND (d + t) < a.appointment_time + make_interval(mins => a.expected_minutes)
                                  AND a.appointment_time < (d + t) + INTERVAL '30 minutes')
             ORDER BY array_position(cands30, t) LIMIT 1;
        END IF;

        IF picked IS NULL THEN
            CONTINUE;
        END IF;

        no := 'GZTH' || to_char(d, 'YYYYMMDD') || '09' || lpad(i::text, 2, '0');
        IF EXISTS (SELECT 1 FROM appointment WHERE appointment_no = no) THEN
            CONTINUE;
        END IF;

        INSERT INTO appointment (appointment_no, patient_id, employee_id, clinic_id,
                                 appointment_time, expected_minutes, channel, status,
                                 created_time, note)
        VALUES (no, pid, emp, 1, d + picked, mins, ch, '待就诊', now(), '演示数据（V23）');

        INSERT INTO appointment_treatment (appointment_id, item_id)
        SELECT a.appointment_id, v.item
          FROM appointment a JOIN unnest(item_ids) AS v(item) ON true
         WHERE a.appointment_no = no
           AND NOT EXISTS (SELECT 1 FROM appointment_treatment t
                            WHERE t.appointment_id = a.appointment_id AND t.item_id = v.item);
    END LOOP;
END $$;
