-- V17：清掉天河店以外的牙医执业点
--
-- V16 把其余门店置为停业，但 dentist_clinic 里仍留着「周敏—福田」「黄志远—福田」两行。
-- 后果很具体：牙医名片的「出诊诊所」是拿这张表 join 出来的，页面会写成
-- “ADC 广州天河店、ADC 深圳福田店”，和实际排班（只在天河）对不上。
--
-- 停业门店的执业点没有保留价值：排班已全部迁到天河，历史数据在 appointment/visit 上，
-- 与这张关联表无关。直接删，让名片只有一个出诊点。

DELETE FROM dentist_clinic WHERE clinic_id <> 1;

COMMENT ON TABLE dentist_clinic IS '牙医执业点；本期只有广州天河店（clinic 1），全员在此出诊';
