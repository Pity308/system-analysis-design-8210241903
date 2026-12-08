-- V21：补齐统一演示账号 demo
--
-- 前端登录页从 11 月起就把 demo / 123456 当成"一个账号走完整条业务链"的入口，
-- 但数据库里从来没有这个账号——V7 只插了 6 个真实员工（陈立群、周敏、黄志远、
-- 林晓宇、吴倩、郑伟），V9/V10 轮换口令也只覆盖这 6 个。
-- 结果：别人打开系统，照着登录页提示输入 demo，直接 401。
--
-- 这里补一个独立的演示员工，不复用 zhengwei 的 employee_id——
-- user_account.employee_id 是 UNIQUE，一员工一账号。
-- 口令哈希与 V10 相同（BCrypt cost=10，对应明文 123456，已验证 matches=true）。

INSERT INTO employee (full_name, gender, phone, hire_date, status)
SELECT '演示账号', 'F', '13900009999', DATE '2026-01-01', '在职'
WHERE NOT EXISTS (
  SELECT 1 FROM employee e WHERE e.phone = '13900009999' AND e.full_name = '演示账号'
);

INSERT INTO administrator (employee_id, position_name, scope)
SELECT e.employee_id, '演示管理员', '全连锁'
FROM employee e
WHERE e.phone = '13900009999' AND e.full_name = '演示账号'
ON CONFLICT (employee_id) DO NOTHING;

INSERT INTO user_account (employee_id, username, password_hash, role_code, status)
SELECT e.employee_id, 'demo',
       '$2a$10$7SbRipR7ii9XlIJj8OeGMurrsOR6YqIIhVlVfS27Z/P3xGwoCyU0a',
       'ADMIN', '启用'
FROM employee e
WHERE e.phone = '13900009999' AND e.full_name = '演示账号'
ON CONFLICT (username) DO UPDATE
   SET password_hash = EXCLUDED.password_hash,
       role_code     = 'ADMIN',
       status        = '启用';

COMMENT ON TABLE user_account IS '员工账号；demo 为统一演示账号（ADMIN，口令 123456），正式上线须轮换';
