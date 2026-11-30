-- V15：新增预约渠道「网站」
--
-- 患者端原来只有小程序一条线上入口。这次官网加了「网站预约」——
-- 患者不装小程序、不打电话也能自己约，渠道就得多一个值。
--
-- 为什么不复用「小程序」：报表按 channel 分组统计取消率（ReportMapper 的
-- 渠道分布查询），混在一起就分不清是微信来的还是网页来的；
-- 这两个渠道的转化率和爽约率本来就不一样，混着看没有意义。
--
-- 只改 CHECK 与注释，不动历史数据：已有记录仍是那三个值。

ALTER TABLE appointment DROP CONSTRAINT IF EXISTS appointment_channel_check;

ALTER TABLE appointment
  ADD CONSTRAINT appointment_channel_check
  CHECK (channel IN ('电话', '到店', '小程序', '网站'));

COMMENT ON COLUMN appointment.channel IS '预约渠道：电话/到店/小程序/网站，取消率按此拆分';
