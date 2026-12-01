package com.adc.web;

import java.util.List;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import com.adc.common.ApiException;
import com.adc.application.PatientSelfService;
import com.adc.application.StatementService;
import com.adc.application.VisitService;
import com.adc.application.WxAuthService;
import com.adc.application.WxTokenService;
import com.adc.application.dto.AppointmentResult;
import com.adc.application.dto.DentistCard;
import com.adc.config.WxAuthInterceptor;
import com.adc.domain.model.Appointment;
import com.adc.domain.model.Patient;
import com.adc.domain.model.Visit;
import com.adc.domain.model.Statement;
import com.adc.infrastructure.persistence.DirectoryMapper;
import com.adc.web.dto.WxBindRequest;
import com.adc.web.dto.WxBookRequest;
import com.adc.web.dto.WxCancelRequest;
import com.adc.web.dto.WxDemoLoginRequest;
import com.adc.web.dto.WxLoginRequest;
import com.adc.web.dto.WxLoginResult;
import com.adc.web.dto.WxMeResult;

import jakarta.validation.Valid;

/**
 * UC-10 患者端边界类：小程序唯一能调的入口。
 * <p>
 * 除 {@code /api/wx/login} 外，所有方法都依赖拦截器塞进来的 openid，
 * 方法签名里没有 patientId，也就没有“传谁的编号”这个口子。
 */
@RestController
@RequestMapping("/api/wx")
public class WxController {

    private final WxAuthService auth;
    private final WxTokenService tokens;
    private final PatientSelfService self;
    private final DirectoryMapper directory;
    private final StatementService statements;
    private final VisitService visits;

    private final boolean demoEnabled;
    private final String demoUsername;
    private final String demoPassword;
    private final String demoOpenid;

    public WxController(WxAuthService auth, WxTokenService tokens, PatientSelfService self,
                        DirectoryMapper directory, StatementService statements,
                        VisitService visits,
                        @Value("${adc.wx.demo-enabled:false}") boolean demoEnabled,
                        @Value("${adc.wx.demo-username:demo}") String demoUsername,
                        @Value("${adc.wx.demo-password:}") String demoPassword,
                        @Value("${adc.wx.demo-openid:demo-openid-adc}") String demoOpenid) {
        this.auth = auth;
        this.tokens = tokens;
        this.self = self;
        this.directory = directory;
        this.statements = statements;
        this.visits = visits;
        this.demoEnabled = demoEnabled;
        this.demoUsername = demoUsername;
        this.demoPassword = demoPassword;
        this.demoOpenid = demoOpenid;
    }

    /** 基本路径第 0 步：wx.login() 的 code 换 openid，签一张票回去。 */
    @PostMapping("/login")
    public WxLoginResult login(@Valid @RequestBody WxLoginRequest req) {
        String openid = auth.openidOf(req.code());
        String token = tokens.issue(openid);
        Patient patient = self.currentPatient(openid);
        return new WxLoginResult(token, patient);
    }

    /**
     * 演示登录：不走微信授权，用固定口令进演示档案。
     *
     * <p>三个开关都在 {@code adc.wx.demo-*} 里：关掉 {@code demo-enabled} 之后本接口直接 404，
     * 患者端只剩微信登录一条路。口令比对用等长常量时间比较，避免按响应时间试探。
     * <p>票还是正常签的，后续请求照常验票——演示账号并不是"免鉴权后门"，
     * 只是换了个固定的 openid 而已，改请求参数同样越权不了。
     */
    @PostMapping("/demo-login")
    public WxLoginResult demoLogin(@Valid @RequestBody WxDemoLoginRequest req) {
        if (!demoEnabled) {
            throw ApiException.notFound("演示登录未开放");
        }
        boolean ok = constantTimeEquals(demoUsername, req.username())
                & constantTimeEquals(demoPassword, req.password());
        if (!ok) {
            throw new ApiException(401, "DEMO_LOGIN_FAILED", "账号或口令不对，请核对后重试");
        }
        String token = tokens.issue(demoOpenid);
        return new WxLoginResult(token, self.currentPatient(demoOpenid));
    }

    private static boolean constantTimeEquals(String expected, String actual) {
        if (actual == null) {
            return false;
        }
        return java.security.MessageDigest.isEqual(
                expected.getBytes(java.nio.charset.StandardCharsets.UTF_8),
                actual.getBytes(java.nio.charset.StandardCharsets.UTF_8));
    }

    /** 扩展 3a：建档或绑定既有档案。 */
    @PostMapping("/bind")
    public Patient bind(@RequestAttribute(WxAuthInterceptor.OPENID_ATTR) String openid,
                        @Valid @RequestBody WxBindRequest req) {
        return self.bind(openid, req);
    }

    /** 当前登录患者；未绑定返回 bound=false，不报错——报错会让小程序首屏变成一片红。 */
    @GetMapping("/me")
    public WxMeResult me(@RequestAttribute(WxAuthInterceptor.OPENID_ATTR) String openid) {
        Patient p = self.currentPatient(openid);
        return new WxMeResult(p != null, p);
    }

    /** 第 7 步：查看自己的预约。 */
    @GetMapping("/appointments")
    public List<Appointment> myAppointments(@RequestAttribute(WxAuthInterceptor.OPENID_ATTR) String openid) {
        return self.myAppointments(openid);
    }

    /**
     * 牙医名片：患者挑医生时看学历、擅长、接诊量与简介。
     * 只返回有简介的在职牙医，且不暴露执业证书号、资质有效期等管理口径字段。
     */
    @GetMapping("/dentists")
    public List<DentistCard> dentists(@RequestParam(required = false) Integer clinicId) {
        return directory.findDentistCards(clinicId);
    }

    @GetMapping("/dentists/{id}")
    public DentistCard dentist(@PathVariable Integer id) {
        return directory.findDentistCard(id);
    }

    /**
     * 我的账单：只读，患者只能看到票里那个人名下的结算单。
     * 未建档时返回空列表而不是报错——小程序首屏有个 tab 直接挂在这里，
     * 报错会让还没建档的患者以为系统坏了。
     * <p>微信端不提供支付与红冲入口：本系统收款是到店行为，在线只做查询。
     */
    @GetMapping("/statements")
    public List<Statement> myStatements(
            @RequestAttribute(WxAuthInterceptor.OPENID_ATTR) String openid) {
        Patient patient = self.currentPatient(openid);
        if (patient == null) {
            return List.of();
        }
        return statements.ofPatient(patient.getPatientId());
    }

    /**
     * 我的就诊记录：只返回票里那位患者的，按时间倒序。
     * 未建档返回空列表——首屏有个 tab 挂着，报错会被当成系统坏了。
     */
    @GetMapping("/visits")
    public List<Visit> myVisits(
            @RequestAttribute(WxAuthInterceptor.OPENID_ATTR) String openid) {
        Patient patient = self.currentPatient(openid);
        if (patient == null) {
            return List.of();
        }
        return visits.patientHistory(patient.getPatientId());
    }

    /** 第 3~5 步：提交自助预约，渠道固定“小程序”。 */
    @PostMapping("/appointments")
    public AppointmentResult book(@RequestAttribute(WxAuthInterceptor.OPENID_ATTR) String openid,
                                  @Valid @RequestBody WxBookRequest req) {
        return self.book(openid, req);
    }

    /** 扩展 7a：自助取消，24 小时内关闭。 */
    @PostMapping("/appointments/{id}/cancel")
    public Appointment cancel(@RequestAttribute(WxAuthInterceptor.OPENID_ATTR) String openid,
                              @PathVariable Integer id,
                              @RequestBody(required = false) WxCancelRequest req) {
        return self.cancel(openid, id, req == null ? null : req.reason());
    }
}
