package com.adc.web;

import java.time.LocalDateTime;
import java.util.List;

import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.adc.application.AppointmentService;
import com.adc.application.PatientRegistrationService;
import com.adc.application.SmsCodeService;
import com.adc.application.dto.AppointmentResult;
import com.adc.common.ApiException;
import com.adc.config.PublicApi;
import com.adc.domain.model.Patient;
import com.adc.infrastructure.persistence.PatientMapper;
import com.adc.web.dto.AppointmentCreateRequest;
import com.adc.web.dto.PatientCreateRequest;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

/**
 * 官网患者自助预约（不需要登录）。
 *
 * <p>与小程序的区别只有两处：<b>身份从哪来</b>、<b>渠道固定「网站」</b>。
 * 资质匹配、排班覆盖、时段排他、可约窗口这些规则一律走
 * {@link AppointmentService#create}，不在这里重写一遍——两端规则不一致是最难查的 bug。
 *
 * <p>为什么允许匿名预约：官网访客没有账号体系，让他在网页上先注册再约，
 * 转化率会掉一半。代价是接口公开，因此只做三件事兜底：
 * <ol>
 *   <li>手机号必填且校验格式，预约单与真实档案绑定，出问题能找到人；</li>
 *   <li>同一手机号复用既有档案，不重复建档；</li>
 *   <li>不返回患者以外的任何信息，响应里只有预约单本身。</li>
 * </ol>
 * 恶意刷单属于部署层要解决的事（网关限流），不在业务代码里假装解决。
 */
@PublicApi
@RestController
@RequestMapping("/api/public")
public class PublicBookingController {

    private final PatientMapper patients;
    private final PatientRegistrationService registration;
    private final AppointmentService appointments;
    private final com.adc.infrastructure.persistence.DirectoryMapper directory;
    private final SmsCodeService smsCodes;

    public PublicBookingController(PatientMapper patients,
                                   PatientRegistrationService registration,
                                   AppointmentService appointments,
                                   com.adc.infrastructure.persistence.DirectoryMapper directory,
                                   SmsCodeService smsCodes) {
        this.patients = patients;
        this.registration = registration;
        this.appointments = appointments;
        this.directory = directory;
        this.smsCodes = smsCodes;
    }

    /**
     * 官网医生墙：只给对外名片字段（头像、职称、学历、擅长、接诊量），
     * 与小程序 /api/wx/dentists 同一份数据，避免官网和小程序两套介绍对不上。
     */
    @org.springframework.web.bind.annotation.GetMapping("/dentists")
    public List<com.adc.application.dto.DentistCard> dentists() {
        return directory.findDentistCards(null);
    }

    /**
     * 获取短信验证码。
     * <p>演示实现：直接把码回显（demo=true），前端提示"演示验证码"；
     * 接入真实短信后关掉 adc.sms.demo-enabled，这里只返回 sent 状态。
     */
    @PostMapping("/sms-code")
    public SmsCodeService.Issued smsCode(@Valid @RequestBody SmsCodeRequest req) {
        return smsCodes.issue(req.phone());
    }

    /** 官网提交预约：没有档案就先建一份，然后按「网站」渠道下单。 */
    @PostMapping("/appointments")
    public AppointmentResult book(@Valid @RequestBody WebBookRequest req) {
        // 先验码再建档：避免有人拿错误验证码刷出一堆患者档案
        smsCodes.verify(req.phone(), req.smsCode());
        Patient patient = resolvePatient(req);
        AppointmentCreateRequest create = new AppointmentCreateRequest(
                patient.getPatientId(),
                req.employeeId(),
                req.clinicId(),
                req.appointmentTime(),
                req.expectedMinutes() == null ? 30 : req.expectedMinutes(),
                "网站",
                req.treatmentItemIds() == null ? List.of() : req.treatmentItemIds(),
                "官网自助预约");
        return appointments.create(create);
    }

    /**
     * 手机号优先复用档案。
     * 同一号码可能因为同名重复建过档，取最新一份即可——预约不依赖历史就诊，
     * 取错也只是挂到同一个人名下的另一份档案，不影响这次就诊。
     */
    private Patient resolvePatient(WebBookRequest req) {
        List<Patient> existing = patients.findByPhone(req.phone().trim());
        if (!existing.isEmpty()) {
            return existing.get(existing.size() - 1);
        }
        PatientCreateRequest create = new PatientCreateRequest(
                req.fullName().trim(),
                req.gender(),
                null,
                req.phone().trim(),
                null, null, null, null,
                "官网自助建档，待前台补全",
                List.of(),
                true);
        try {
            return registration.register(create);
        } catch (ApiException e) {
            // 并发下两个人同时提交同一手机号：后到的那个复用已建好的档案
            List<Patient> again = patients.findByPhone(req.phone().trim());
            if (!again.isEmpty()) {
                return again.get(again.size() - 1);
            }
            throw e;
        }
    }

    /** 发码入参。 */
    public record SmsCodeRequest(
            @NotBlank(message = "请填写手机号")
            @Pattern(regexp = "^1[3-9]\\d{9}$", message = "请填写 11 位手机号")
            String phone
    ) {
    }

    /** 官网预约入参：患者信息 + 就诊意向，字段与小程序端保持同一套口径。 */
    public record WebBookRequest(
            @NotBlank(message = "请填写姓名")
            @Size(max = 30, message = "姓名不能超过 30 个字符")
            String fullName,

            @NotBlank(message = "请选择性别")
            @Pattern(regexp = "[男女]", message = "性别只能是“男”或“女”")
            String gender,

            @NotBlank(message = "请填写手机号")
            @Pattern(regexp = "^1[3-9]\\d{9}$", message = "请填写 11 位手机号")
            String phone,

            @NotNull(message = "请选择诊所")
            Integer clinicId,

            @NotNull(message = "请选择接诊牙医")
            Integer employeeId,

            @NotBlank(message = "请填写短信验证码")
            @Pattern(regexp = "^\\d{4,6}$", message = "验证码格式不正确")
            String smsCode,

            @NotNull(message = "请选择就诊时间")
            LocalDateTime appointmentTime,

            Integer expectedMinutes,

            List<Integer> treatmentItemIds
    ) {
    }
}
