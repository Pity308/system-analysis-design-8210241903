/**
 * 小程序运行时配置。
 *
 * 开发：微信开发者工具 → 详情 → 本地设置 → 勾选“不校验合法域名”，
 *       模拟器里 BASE_URL 指向本机 127.0.0.1:8080 即可。
 * 体验版/正式版：手机访问不到 127.0.0.1，必须换成公网地址。
 *
 * 所以这里分两套：
 *   - 工具里（envVersion = develop）永远用 DEV，改后端不用管这里；
 *   - 体验版（trial）与正式版（release）用 PROD，只要把 PROD 填成服务器地址。
 *   - PROD 留空时退回 DEV，保证现在不填也能跑，不会因为忘配置而白屏。
 *
 * 上线还差一步：把后端 adc.wx.app-id / app-secret 换成真实值，
 * 否则登录走的是开发模式派生 openid（同一个人换手机就认不出来了）。
 */

/** 本机后端。模拟器可用；真机预览不行。 */
// 开发版（含预览码）真机扫码时，127.0.0.1 指向手机自身、连不上后端；
// 统一走公网地址，让模拟器与真机预览都能连上同一台服务器。
const BASE_URL_DEV = 'http://47.111.70.208:8080'

/**
 * 体验版 / 正式版用的地址。两种填法都行：
 *   有备案域名： 'https://adc.example.com'      ← 推荐，微信要求 https
 *   只有公网 IP：'http://1.2.3.4:8080'          ← 仅课程演示，正式发布必须换成 https 域名
 *
 * 当前：课程演示用公网 IP，体验版真机扫码可连后端。
 * 注意：体验版必须勾选「不校验合法域名」（开发者工具 → 详情 → 本地设置），
 *       否则微信会拦截 http 请求。正式发布需换成 https 备案域名。
 */
const BASE_URL_PROD = 'http://47.111.70.208:8080'

function resolveBaseUrl() {
  if (!BASE_URL_PROD) return BASE_URL_DEV
  try {
    // develop 只在开发者工具里出现；trial 是体验版，release 是正式版
    const env = wx.getAccountInfoSync().miniProgram.envVersion
    return env === 'develop' ? BASE_URL_DEV : BASE_URL_PROD
  } catch (e) {
    // 老基础库没有 getAccountInfoSync，按开发态处理，避免直接崩
    return BASE_URL_DEV
  }
}

/**
 * 云开发环境 ID。
 *
 * 填上之后，小程序把请求交给云函数 adcApi 转发：云函数调用走微信自己的通道，
 * **不校验 request 合法域名**，所以体验版不用点右上角「打开调试」也能正常联网。
 * 留空则退回 wx.request 直连（只有开发者工具和真机调试能通）。
 *
 * 形如 'adc-1a2b3c4d'，在公众平台 开发 → 云开发 里能看到。
 */
const CLOUD_ENV = 'adc-d2gi9s6468a75d64a'

module.exports = {
  BASE_URL: resolveBaseUrl(),

  /** 云开发环境 ID；为空时走直连。 */
  CLOUD_ENV: CLOUD_ENV,

  /**
   * 可预约窗口（月）：从今天起到「下个月同一天」，含首尾。
   * 必须与后端 AppointmentService.MAX_MONTHS_AHEAD、Web 表单的 min/max 完全一致，
   * 否则同一个号在小程序能约的日期，在系统里约不到（旧值 14 天就比系统少了一截）。
   */
  MAX_MONTHS_AHEAD: 1,

  /** 每个时段的分钟数，与 UC-02 规则 2 一致。 */
  SLOT_MINUTES: 30,

  /**
   * 首次打开自动进演示档案（课程演示用）。
   *
   * 打开时：小程序启动就把票换成演示患者的票，首页/预约/账单直接有内容，
   * 不需要填姓名手机号，也不弹微信授权——评委扫码即可看完整条流程。
   * 关掉（false）则回到"先建档再预约"的真实流程。
   * 用户在「我的」里点过退出登录后，本次不再自动进入（storage 标记），
   * 但仍可手动点「一键进入演示账号」。
   */
  AUTO_DEMO: true,
}
