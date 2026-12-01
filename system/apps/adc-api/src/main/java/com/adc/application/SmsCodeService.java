package com.adc.application;

import java.security.SecureRandom;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import com.adc.common.ApiException;

/**
 * 手机验证码（演示实现）。
 *
 * <p>真实的短信通道没有接：课程演示环境没有短信服务商账号，也不该为演示去买。
 * 这里用<b>服务端签发 + 服务端校验</b>的方式把流程走完——
 * 前端点「获取验证码」会拿到一个明确的演示码并直接显示在界面上，
 * 提交时服务端仍然逐条核对，前端改代码也绕不过去。
 *
 * <p>要接真实短信只需换掉 {@link #issue} 里的发送那一步，校验逻辑不用动。
 * 关掉 {@code adc.sms.demo-enabled} 后：接口不再回显验证码，只走真实下发。
 *
 * <p>限流按手机号 60 秒一次，内存计数。单机部署够用；多实例时这只是"别让同一个人
 * 连点"，不承担防刷职责——那属于网关。
 */
@Service
public class SmsCodeService {

    private final boolean demoEnabled;
    private final String demoCode;
    private final long ttlSeconds;
    private final long resendSeconds;
    private final SecureRandom random = new SecureRandom();

    private final Map<String, Entry> codes = new ConcurrentHashMap<>();
    private final Map<String, Long> lastSentAt = new ConcurrentHashMap<>();

    private record Entry(String code, long expireAtMillis) {
    }

    /** 签发结果。演示模式下 code 会回显，真实模式下为 null。 */
    public record Issued(String code, long ttlSeconds, boolean demo) {
    }

    public SmsCodeService(@Value("${adc.sms.demo-enabled:true}") boolean demoEnabled,
                          @Value("${adc.sms.demo-code:123456}") String demoCode,
                          @Value("${adc.sms.ttl-seconds:300}") long ttlSeconds,
                          @Value("${adc.sms.resend-seconds:60}") long resendSeconds) {
        this.demoEnabled = demoEnabled;
        this.demoCode = demoCode == null ? "123456" : demoCode.trim();
        this.ttlSeconds = ttlSeconds;
        this.resendSeconds = resendSeconds;
    }

    /** 发码：同手机号 60 秒内只能一次。 */
    public Issued issue(String phone) {
        String p = normalize(phone);
        long now = System.currentTimeMillis();
        Long last = lastSentAt.get(p);
        if (last != null && now - last < resendSeconds * 1000) {
            long wait = (resendSeconds * 1000 - (now - last)) / 1000 + 1;
            throw new ApiException(429, "TOO_MANY_REQUESTS",
                    "请求过于频繁，请 " + wait + " 秒后再试");
        }
        String code = demoEnabled ? demoCode : String.format("%06d", random.nextInt(1_000_000));
        codes.put(p, new Entry(code, now + ttlSeconds * 1000));
        lastSentAt.put(p, now);
        // 真实环境在这里调用短信网关；演示环境不发，直接把码回给前端显示
        return new Issued(demoEnabled ? code : null, ttlSeconds, demoEnabled);
    }

    /**
     * 校验。
     * <p>演示模式接受固定演示码（否则服务重启后内存里的码没了，演示会卡住）；
     * 非演示模式必须与签发的一致且未过期。
     */
    public void verify(String phone, String code) {
        String p = normalize(phone);
        String c = code == null ? "" : code.trim();
        if (c.isEmpty()) {
            throw ApiException.badRequest("请填写短信验证码");
        }
        if (demoEnabled && demoCode.equals(c)) {
            return;
        }
        Entry e = codes.get(p);
        if (e == null) {
            throw ApiException.badRequest("请先获取短信验证码");
        }
        if (System.currentTimeMillis() > e.expireAtMillis()) {
            throw ApiException.badRequest("验证码已过期，请重新获取");
        }
        if (!e.code.equals(c)) {
            throw ApiException.badRequest("验证码不正确");
        }
        codes.remove(p);
    }

    private static String normalize(String phone) {
        return phone == null ? "" : phone.trim();
    }
}
