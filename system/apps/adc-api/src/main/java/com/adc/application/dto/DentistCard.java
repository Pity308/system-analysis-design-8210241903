package com.adc.application.dto;

import java.time.LocalDateTime;

/**
 * 牙医名片（UC-02 选牙医、UC-06 查看简介共用）。
 *
 * <p>把「对外可见」的信息与统计合成一个视图对象：患者在小程序里挑医生时，
 * 需要一眼看到职称、学历、擅长与经验量；而资质证书编号、有效期这类管理口径的
 * 字段不在其中——它们归 {@link DentistProfile}，只给总部与牙医本人看。
 *
 * <p>三个统计字段（累计挂号、本月预约、服务患者数）都是查询时现算的：
 * 预约表天天在变，把计数缓存到本表只会带来一致性问题，何况这几位牙医的数据量
 * 本来就只有几百行，索引 {@code idx_ap_dentist_time} 足够。
 *
 * <p>{@code totalAppointments} 是「上线前台账 + 实时计数」之和，见
 * {@code dentist_profile.baseline_cases} 的注释。
 */
public record DentistCard(
        Integer employeeId,
        String fullName,
        String title,
        String specialty,
        String avatarPath,
        String education,
        String school,
        Integer graduateYear,
        Integer practiceSince,
        Integer practiceYears,
        String specialtyTags,
        String honors,
        String intro,
        String clinicNames,
        Integer totalAppointments,
        Integer monthAppointments,
        Integer patientCount,
        Integer completedVisits,
        LocalDateTime firstAppointment
) {
}
