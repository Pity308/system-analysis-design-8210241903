-- V20：门诊时间改为 08:00–12:00、14:00–18:00（午间休息）
--
-- 原来的排班是 09:00–18:00 连续一段，等于默认中午也接诊，与"12–14 点休息"的实际不符。
-- 这一步做三件事：
--   1) 把 09:00–18:00 的排班拆成 08:00–12:00 与 14:00–18:00 两段（提前一小时开诊）；
--   2) 已经落在 12:00–14:00 的预约，同一天挪到上午或下午的空位；
--   3) 单号里的日期部分保持不变——挪动只在同一天内进行，避免单号与日期对不上。
--
-- 拆分做法是先改原行为上午，再补一条下午，避免唯一键 (employee, date, start_time) 冲突。

-- ---------------- 1) 排班拆成两段 ----------------
UPDATE dentist_schedule
   SET start_time = TIME '08:00', end_time = TIME '12:00'
 WHERE start_time = TIME '09:00' AND end_time = TIME '18:00'
   AND NOT EXISTS (
     SELECT 1 FROM dentist_schedule s2
     WHERE s2.employee_id = dentist_schedule.employee_id
       AND s2.work_date  = dentist_schedule.work_date
       AND s2.start_time = TIME '08:00'
   );

-- 已经有 08:00 行的，把旧的 09:00 整段删掉，避免两段重叠
DELETE FROM dentist_schedule
 WHERE start_time = TIME '09:00' AND end_time = TIME '18:00';

-- 补齐下午段
INSERT INTO dentist_schedule (employee_id, clinic_id, work_date, start_time, end_time)
SELECT s.employee_id, s.clinic_id, s.work_date, TIME '14:00', TIME '18:00'
FROM dentist_schedule s
WHERE s.start_time = TIME '08:00' AND s.end_time = TIME '12:00'
  AND NOT EXISTS (
    SELECT 1 FROM dentist_schedule s2
    WHERE s2.employee_id = s.employee_id
      AND s2.work_date  = s.work_date
      AND s2.start_time = TIME '14:00'
  );

-- ---------------- 2) 午间预约挪到两段内的空位 ----------------
DO $$
DECLARE
    r      RECORD;
    slot   TIME;
    cand   TIMESTAMP;
    moved  BOOLEAN := FALSE;
BEGIN
    FOR r IN
        SELECT appointment_id, employee_id, appointment_time, expected_minutes
          FROM appointment
         WHERE status <> '已取消'
           AND appointment_time::time < TIME '14:00'
           AND appointment_time + make_interval(mins => expected_minutes)
               > appointment_time::date + TIME '12:00'
    LOOP
        moved := FALSE;

        -- 候选：当天 08:00–11:30（保证 12:00 前结束）与 14:00–17:30，每 30 分钟一格
        FOR slot IN
            SELECT g.t
              FROM (SELECT TIME '08:00' + (n * INTERVAL '30 min') AS t FROM generate_series(0, 7) AS n
                    UNION ALL
                    SELECT TIME '14:00' + (n * INTERVAL '30 min')         FROM generate_series(0, 7) AS n) AS g
             WHERE g.t + make_interval(mins => r.expected_minutes) <= TIME '12:00'
                OR (g.t >= TIME '14:00'
                    AND g.t + make_interval(mins => r.expected_minutes) <= TIME '18:00')
             ORDER BY g.t
        LOOP
            cand := r.appointment_time::date + slot;

            IF NOT EXISTS (
                SELECT 1 FROM appointment a2
                 WHERE a2.employee_id = r.employee_id
                   AND a2.appointment_id <> r.appointment_id
                   AND a2.status <> '已取消'
                   AND cand < a2.appointment_time + make_interval(mins => a2.expected_minutes)
                   AND a2.appointment_time < cand + make_interval(mins => r.expected_minutes)
            ) THEN
                UPDATE appointment
                   SET appointment_time = cand
                 WHERE appointment_id = r.appointment_id;
                moved := TRUE;
                EXIT;
            END IF;
        END LOOP;

        IF NOT moved THEN
            RAISE NOTICE '预约 % 当天找不到空位，保持原时间，需人工改期', r.appointment_id;
        END IF;
    END LOOP;
END $$;
