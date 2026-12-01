-- V18：演示患者的一条未来预约（2026-12-26 做全瓷冠）
--
-- 只服务课程演示：小程序「我的」需要有"待就诊 + 金额"可讲，光有一条已完成就诊
-- 讲不出"预约了谁、什么时候、大概多少钱"。这条预约挂在演示患者（demo openid）名下，
-- 与真实档案完全隔离；清库按 openid 删即可。
--
-- 日期固定写 2026-12-26（演示讲解时可以直接说"12 月 26 号那次"），不随部署日期滚动。

INSERT INTO appointment (appointment_no, patient_id, employee_id, clinic_id,
                         appointment_time, expected_minutes, channel, status,
                         created_time, note)
SELECT 'GZTH202612260001', p.patient_id, 1, 1,
       TIMESTAMP '2026-12-26 10:00:00', 60, '小程序', '待就诊',
       CURRENT_DATE, '课程演示预约：全瓷冠修复'
FROM patient p
WHERE p.wx_openid = 'demo-openid-adc'
  AND NOT EXISTS (SELECT 1 FROM appointment a WHERE a.appointment_no = 'GZTH202612260001');

-- 治疗需求：口腔检查（80）+ 全瓷冠修复（2800），合计 2880，小程序按单价算"预估费用"
INSERT INTO appointment_treatment (appointment_id, item_id)
SELECT a.appointment_id, i.item_id
FROM appointment a
CROSS JOIN (VALUES (1), (8)) AS i(item_id)
WHERE a.appointment_no = 'GZTH202612260001'
  AND NOT EXISTS (
    SELECT 1 FROM appointment_treatment t
    WHERE t.appointment_id = a.appointment_id AND t.item_id = i.item_id
  );
