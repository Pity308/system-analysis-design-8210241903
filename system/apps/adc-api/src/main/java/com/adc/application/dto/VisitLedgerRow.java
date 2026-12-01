package com.adc.application.dto;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/**
 * 前台「就诊流水」的一行：只含时间、患者、诊所、金额。
 *
 * <p>刻意不含诊断、主诉、治疗明细——前台要的是"谁、什么时候、在这花了多少"，
 * 用它核对开单与欠费；病种属于敏感信息，不在这个视图里出现。
 */
public class VisitLedgerRow {

    private LocalDateTime arrivalTime;
    private String patientName;
    private String clinicName;
    private BigDecimal amount;

    public LocalDateTime getArrivalTime() {
        return arrivalTime;
    }

    public void setArrivalTime(LocalDateTime arrivalTime) {
        this.arrivalTime = arrivalTime;
    }

    public String getPatientName() {
        return patientName;
    }

    public void setPatientName(String patientName) {
        this.patientName = patientName;
    }

    public String getClinicName() {
        return clinicName;
    }

    public void setClinicName(String clinicName) {
        this.clinicName = clinicName;
    }

    public BigDecimal getAmount() {
        return amount;
    }

    public void setAmount(BigDecimal amount) {
        this.amount = amount;
    }
}
