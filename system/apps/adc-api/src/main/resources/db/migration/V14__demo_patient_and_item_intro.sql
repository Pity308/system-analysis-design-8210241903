-- V14：患者端首页素材 + 演示账号
--
-- 两件事：
--   1) 把治疗项目的介绍写成人话。原来 description 只有「初诊与复诊的常规检查」这种
--      半句话，患者在小程序首页看不到「这个项目是干嘛的、适合谁」，只能看价格干瞪眼。
--      列宽从 120 放到 300，容得下「是什么 + 适合谁 + 大概几次」。
--   2) 造一个演示患者，配一条已完成就诊和一张待支付结算单。
--      课程演示时用 demo / 123456 登录小程序，首页、预约、账单三个 tab 都有内容可看，
--      不用先花五分钟建档。
--
-- 演示患者用固定 openid `demo-openid-adc` 标记，真实患者永远不会有这个值；
-- 清库时按这个 openid 删即可。手机号用 13900000000 保号段，不与真实档案冲突。

ALTER TABLE treatment_item ALTER COLUMN description TYPE VARCHAR(300);

COMMENT ON COLUMN treatment_item.description IS '对外介绍：是什么 + 适合谁 + 大致疗程，患者端首页直接展示';

UPDATE treatment_item SET description =
  '含口腔镜检、探诊与必要的 X 光片，判断龋齿、牙周与黏膜情况。第一次来建议先做这项，之后每 6~12 个月复查一次。'
  WHERE item_id = 1;

UPDATE treatment_item SET description =
  '超声波震除牙结石与色素，配合抛光。适合牙龈出血、口气重、长期喝茶咖啡的人，建议每半年到一年一次。'
  WHERE item_id = 2;

UPDATE treatment_item SET description =
  '清除龋坏组织后用树脂分层充填，一次完成。适用于尚未伤及牙髓的蛀牙，充填后当天即可正常进食。'
  WHERE item_id = 3;

UPDATE treatment_item SET description =
  '针对前牙牙髓炎、根尖周炎。局麻下清除感染牙髓、根管消毒后充填，通常需 2~3 次复诊。'
  WHERE item_id = 4;

UPDATE treatment_item SET description =
  '后牙根管数量多、操作难度大，需显微辅助。适用于深龋已感染牙髓或根尖周病变的后牙，通常 3~4 次完成。'
  WHERE item_id = 5;

UPDATE treatment_item SET description =
  '适用于龋坏严重、牙周松动或正畸需要拔除的患牙。局麻下操作，术后咬棉 30 分钟，当天避免剧烈漱口。'
  WHERE item_id = 6;

UPDATE treatment_item SET description =
  '阻生智齿需翻瓣、分牙后取出，含缝合与术后用药指导。术前需拍曲面断层片评估与神经管的距离。'
  WHERE item_id = 7;

UPDATE treatment_item SET description =
  '适用于根管治疗后或大面积缺损的牙齿。数字化口扫取模，全瓷冠美观耐用，通常需 2 次、约 7~10 天完成。'
  WHERE item_id = 8;

-- ---------------- 演示患者 ----------------

INSERT INTO patient (full_name, gender, birth_date, phone, wx_openid, created_date, note)
SELECT '演示患者·林晓', 'F', DATE '1994-06-18', '13900000000', 'demo-openid-adc', CURRENT_DATE,
       '演示账号 demo / 123456，仅供课程演示，可随时清空'
WHERE NOT EXISTS (SELECT 1 FROM patient WHERE wx_openid = 'demo-openid-adc');

-- 一条已完成就诊（散客，不补造预约单），让账单页有明细可看
INSERT INTO visit (patient_id, employee_id, clinic_id, arrival_time, end_time,
                   chief_complaint, diagnosis, status, recorded_time)
SELECT p.patient_id, 2, 1,
       (CURRENT_DATE - INTERVAL '18 days') + TIME '10:00',
       (CURRENT_DATE - INTERVAL '18 days') + TIME '10:50',
       '右下后牙遇冷酸痛一周', '深龋（46 牙），未及牙髓', '已完成',
       (CURRENT_DATE - INTERVAL '18 days') + TIME '10:05'
FROM patient p
WHERE p.wx_openid = 'demo-openid-adc'
  AND NOT EXISTS (SELECT 1 FROM visit v WHERE v.patient_id = p.patient_id);

INSERT INTO visit_treatment (visit_id, item_id, tooth_code, quantity, consumed_units, unit_price, subtotal, executed_time)
SELECT v.visit_id, 1, NULL, 1, 1, 80.00, 80.00, v.arrival_time
FROM visit v JOIN patient p ON p.patient_id = v.patient_id
WHERE p.wx_openid = 'demo-openid-adc'
  AND NOT EXISTS (SELECT 1 FROM visit_treatment t WHERE t.visit_id = v.visit_id AND t.item_id = 1);

INSERT INTO visit_treatment (visit_id, item_id, tooth_code, quantity, consumed_units, unit_price, subtotal, executed_time)
SELECT v.visit_id, 3, '46', 1, 1, 380.00, 380.00, v.arrival_time
FROM visit v JOIN patient p ON p.patient_id = v.patient_id
WHERE p.wx_openid = 'demo-openid-adc'
  AND NOT EXISTS (SELECT 1 FROM visit_treatment t WHERE t.visit_id = v.visit_id AND t.item_id = 3);

-- 对应结算单：应付 460，已收 200，停在「待支付」——演示时能讲清"收款进度"这回事
INSERT INTO statement (statement_no, visit_id, patient_id, issue_date,
                       treatment_fee, material_fee, discount, total_due,
                       paid_amount, payment_method, payment_time, status)
SELECT 'GZTH' || to_char(CURRENT_DATE - INTERVAL '18 days', 'YYYYMMDD') || '9001',
       v.visit_id, v.patient_id, CURRENT_DATE - INTERVAL '18 days',
       460.00, 0.00, 0.00, 460.00,
       200.00, '微信', (CURRENT_DATE - INTERVAL '18 days') + TIME '11:00', '待支付'
FROM visit v JOIN patient p ON p.patient_id = v.patient_id
WHERE p.wx_openid = 'demo-openid-adc'
  AND NOT EXISTS (SELECT 1 FROM statement s WHERE s.visit_id = v.visit_id);

INSERT INTO payment (statement_id, amount, method, status, paid_at)
SELECT s.statement_id, 200.00, '微信', '成功', (CURRENT_DATE - INTERVAL '18 days') + TIME '11:00'
FROM statement s JOIN patient p ON p.patient_id = s.patient_id
WHERE p.wx_openid = 'demo-openid-adc'
  AND NOT EXISTS (SELECT 1 FROM payment pm WHERE pm.statement_id = s.statement_id);
