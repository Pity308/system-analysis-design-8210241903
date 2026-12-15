-- V22：给小程序演示患者补一条未来预约
--
-- 背景：V18 插的 12/26 预约（单号 GZTH202612260001）在后续测试中被挪到了
-- 另一位患者名下，演示患者（wx_openid=demo-openid-adc）名下已没有待就诊预约，
-- 小程序「我的」页"待就诊"为空，老师扫码进来看到的是空态。
--
-- 做法：部署后第 6 天的上午，给陈立群排 60 分钟（检查 + 全瓷冠，预估 2880），
-- 日期动态计算，避免写死日子过几天又过期；先探空闲时段再插，绝不撞排他约束。
-- 已有未来待就诊就不重复插，幂等。

DO $$
DECLARE
    pid     INTEGER;
    d       DATE := CURRENT_DATE + 6;
    cands   TIME[] := ARRAY['10:00','10:30','11:00','09:30','09:00','08:30',
                            '14:00','14:30','15:00','16:00'];
    picked  TIME;
    no      VARCHAR(24);
BEGIN
    SELECT patient_id INTO pid FROM patient WHERE wx_openid = 'demo-openid-adc' LIMIT 1;
    IF pid IS NULL THEN
        RAISE NOTICE 'V22: 演示患者不存在，跳过';
        RETURN;
    END IF;

    -- 已经有未来的待就诊预约就不补
    IF EXISTS (SELECT 1 FROM appointment a
                WHERE a.patient_id = pid AND a.status = '待就诊'
                  AND a.appointment_time > now()) THEN
        RETURN;
    END IF;

    SELECT t INTO picked
      FROM unnest(cands) AS t
     WHERE NOT EXISTS (
             SELECT 1 FROM appointment a
              WHERE a.employee_id = 1
                AND a.status <> '已取消'
                AND (d + t) < a.appointment_time + make_interval(mins => a.expected_minutes)
                AND a.appointment_time < (d + t) + INTERVAL '60 minutes'
           )
     ORDER BY array_position(cands, t)
     LIMIT 1;

    IF picked IS NULL THEN
        RAISE NOTICE 'V22: 当天没有空位，跳过';
        RETURN;
    END IF;

    no := 'GZTH' || to_char(d, 'YYYYMMDD') || '0991';
    IF EXISTS (SELECT 1 FROM appointment WHERE appointment_no = no) THEN
        RETURN;
    END IF;

    INSERT INTO appointment (appointment_no, patient_id, employee_id, clinic_id,
                             appointment_time, expected_minutes, channel, status,
                             created_time, note)
    VALUES (no, pid, 1, 1, d + picked, 60, '小程序', '待就诊', now(), '演示预约（V22）');

    INSERT INTO appointment_treatment (appointment_id, item_id)
    SELECT a.appointment_id, v.item
      FROM appointment a
      JOIN (VALUES (1), (8)) AS v(item) ON true
     WHERE a.appointment_no = no
       AND NOT EXISTS (SELECT 1 FROM appointment_treatment t
                        WHERE t.appointment_id = a.appointment_id AND t.item_id = v.item);
END $$;
