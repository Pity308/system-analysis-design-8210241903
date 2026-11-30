package com.adc.web.dto;

import jakarta.validation.constraints.NotBlank;

/**
 * 演示登录（课程演示专用）。
 *
 * <p>与 {@link WxLoginRequest} 的区别：那个走微信 code 换 openid，是真实患者；
 * 这个用一组固定口令直接进演示档案，方便老师在没有微信授权环境时把三个 tab 点一遍。
 * 服务端仍然签发本系统的票，后续每个请求照样验票——只是票里的 openid 是固定的演示值。
 */
public record WxDemoLoginRequest(
        @NotBlank(message = "请输入账号")
        String username,

        @NotBlank(message = "请输入口令")
        String password
) {
}
