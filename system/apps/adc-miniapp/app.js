const api = require('./utils/api.js')
const CONFIG = require('./config.js')

App({
  globalData: {
    patient: null,
    bound: false
  },

  onLaunch: function () {
    // 配了云开发环境就先初始化：之后所有请求走云函数转发，
    // 体验版不必打开调试，也不需要已备案的 HTTPS 域名。
    if (CONFIG.CLOUD_ENV && wx.cloud) {
      try {
        wx.cloud.init({ env: CONFIG.CLOUD_ENV, traceUser: false })
      } catch (e) {
        console.warn('云开发初始化失败，退回直连', e)
      }
    }

    // 首屏之前就把票和档案准备好，页面里就不用各自写一遍登录逻辑
    this.loginReady = api.ensureLogin()
      .then(function () { return api.me() })
      .then(function (r) {
        this.globalData.bound = !!(r && r.bound)
        this.globalData.patient = (r && r.patient) || null
        return r || { bound: false }
      }.bind(this))
      .catch(function () {
        return { bound: false, patient: null }
      })
  },

  /** 页面统一入口：等登录完成，拿当前档案。 */
  ready: function () {
    if (!this.loginReady) this.onLaunch()
    return this.loginReady
  },

  /** 绑定成功后刷新全局档案。 */
  setPatient: function (patient) {
    this.globalData.patient = patient || null
    this.globalData.bound = !!patient
  },

  /** 退出登录后重置登录态：页面再调 ready() 会重新走一次 wx.login。 */
  resetLogin: function () {
    this.loginReady = null
    this.globalData.patient = null
    this.globalData.bound = false
  }
})
