package com.adc.application.dto;

import java.time.LocalDateTime;

/**
 * 牙医「患者就诊记录」左栏的一行：我接诊过的患者 + 最近一次就诊时间。
 *
 * <p>只聚合当前牙医自己的就诊，不做全连锁检索——牙医没有查别人患者的权限。
 */
public record DentistPatientRow(Integer patientId, String fullName, String phone,
                                LocalDateTime lastVisit, int visitCount) {
}
