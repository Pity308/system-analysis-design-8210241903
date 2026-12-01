/**
 * 患者端接口封装。
 *
 * 四条约定，对应报告 6.12 的患者端鉴权约束：
 * 1) 票（token）只存在本地 storage，每个请求放 Authorization 头；
 * 2) 任何接口都不带 patientId —— 服务端用票里的 openid 换患者，前端无从冒充；
 * 3) 401 自动重新 wx.login 一次，不把“登录过期”这种噪音抛给患者看；
 * 4) 配了云开发环境就优先走云函数转发，否则直连后端。
 *
 * 为什么要有第 4 条：微信体验版只允许请求已备案的 HTTPS 域名，
 * 本系统后端是明文 IP，直连会被拦（表现为「网络异常」）。
 * 云函数调用经微信自有通道，不校验域名白名单，因此不需要打开调试，也不需要备案。
 */
const { BASE_URL, SLOT_MINUTES, CLOUD_ENV } = require('../config.js')

const TOKEN_KEY = 'adc_token'
const CLOUD_FN = 'adcApi'

/** 配了环境 ID 且基础库支持时才走云函数 */
function useCloud() {
  return !!(CLOUD_ENV && wx.cloud)
}

function bizError(body, status) {
  const err = new Error((body && body.message) || '请求失败（' + status + '）')
  err.status = status
  err.code = (body && body.code) || ''
  return err
}

/** 通道一：云函数转发（体验版可用，不需要备案域名） */
function viaCloud(path, method, data, token) {
  return new Promise(function (resolve, reject) {
    wx.cloud.callFunction({
      name: CLOUD_FN,
      data: { path: path, method: method, data: data || null, token: token || '' },
      success: function (res) {
        const r = (res && res.result) || {}
        const status = r.status || 0
        if (status >= 200 && status < 300) {
          resolve(r.data)
          return
        }
        if (!status) {
          // 云函数自己抛了错（上游超时、路径被拒等）
          const err = new Error((r.data && r.data.message) || '云函数执行失败，请稍后重试')
          err.status = 0
          err.detail = 'cloud · ' + JSON.stringify(r).slice(0, 180)
          reject(err)
          return
        }
        reject(bizError(r.data, status))
      },
      fail: function (e) {
        const raw = (e && e.errMsg) || '未知错误'
        const err = new Error('云函数调用失败，请稍后重试')
        err.status = 0
        err.detail = CLOUD_FN + ' · ' + raw
        reject(err)
      }
    })
  })
}

/** 通道二：wx.request 直连（开发者工具、真机调试可用；体验版需打开调试） */
function viaHttp(path, method, data, token) {
  return new Promise(function (resolve, reject) {
    const header = { 'Content-Type': 'application/json' }
    if (token) header.Authorization = 'Bearer ' + token
    wx.request({
      url: BASE_URL + path,
      method: method,
      data: data,
      header: header,
      timeout: 15000,
      success: function (res) {
        if (res.statusCode >= 200 && res.statusCode < 300) {
          resolve(res.data)
          return
        }
        reject(bizError(res.data, res.statusCode))
      },
      fail: function (e) {
        // 把基础库的原始 errMsg 翻译成患者能看懂、且能自己动手解决的提示。
        const rawStr = (e && e.errMsg) || '未知错误'
        let hint = '网络异常，请稍后重试'
        if (rawStr.indexOf('url not in domain list') >= 0) {
          hint = '请求被微信拦截：请点右上角 ··· →「打开调试」，再重新进入'
        } else if (rawStr.indexOf('timeout') >= 0) {
          hint = '请求超时：手机网络较慢，请重试'
        } else if (rawStr.indexOf('ERR_CONNECTION') >= 0 || rawStr.indexOf('-102') >= 0) {
          hint = '连不上服务器，请检查手机网络'
        } else if (rawStr.indexOf('ssl') >= 0 || rawStr.indexOf('TLS') >= 0 || rawStr.indexOf('certificate') >= 0) {
          hint = 'HTTPS 证书校验未通过'
        }
        const err = new Error(hint)
        err.status = 0
        err.raw = rawStr
        err.detail = BASE_URL + ' · ' + rawStr
        reject(err)
      }
    })
  })
}

function raw(path, method, data, token) {
  return useCloud() ? viaCloud(path, method, data, token) : viaHttp(path, method, data, token)
}

/** wx.login 换票。返回后端给的 { token, patient }。 */
function login() {
  return new Promise(function (resolve, reject) {
    wx.login({
      success: function (r) {
        if (!r.code) {
          reject(new Error('微信登录没有返回 code，请重试'))
          return
        }
        raw('/api/wx/login', 'POST', { code: r.code }, '')
          .then(function (d) {
            if (d && d.token) wx.setStorageSync(TOKEN_KEY, d.token)
            resolve(d || {})
          })
          .catch(reject)
      },
      fail: function (e) {
        reject(new Error('微信授权失败：' + ((e && e.errMsg) || '')))
      }
    })
  })
}

/** 保证本地有票；没有就登录一次。 */
function ensureLogin() {
  const token = wx.getStorageSync(TOKEN_KEY)
  if (token) return Promise.resolve(token)
  return login().then(function (d) { return d.token })
}

function request(path, method, data, retried) {
  return ensureLogin().then(function (token) {
    return raw(path, method, data, token).catch(function (e) {
      if (e.status === 401 && !retried) {
        wx.removeStorageSync(TOKEN_KEY)
        return request(path, method, data, true)
      }
      throw e
    })
  })
}

module.exports = {
  ensureLogin: ensureLogin,

  /**
   * 退出登录：只清本地的票，不动服务端档案。
   *
   * 后端目前没配 adc.wx.app-id/app-secret，走的是"开发模式"：openid 由 wx.login 的 code 派生。
   * 所以退出后重新登录会得到新的 openid，等于换了一个微信身份，可以重新建档 —— 演示时正好
   * 用来模拟不同患者。若以后配了真实 AppID/AppSecret，openid 会稳定绑定微信号，退出后再进仍是本人。
   */
  logout: function () {
    wx.removeStorageSync(TOKEN_KEY)
  },

  /**
   * 演示登录（课程演示用）：不走微信授权，用固定口令换一张票。
   * 票里的 openid 是服务端写死的演示值，后续请求照常验票，改参数一样越权不了。
   */
  demoLogin: function (username, password) {
    return raw('/api/wx/demo-login', 'POST',
      { username: username, password: password }, '')
      .then(function (d) {
        if (d && d.token) wx.setStorageSync(TOKEN_KEY, d.token)
        return d || {}
      })
  },

  /**
   * 获取短信验证码（演示实现，公开接口）。
   * 返回体里带 code 表示前端可以直接显示；正式环境为 null，走真实短信。
   */
  sendSmsCode: function (phone) {
    return raw('/api/public/sms-code', 'POST', { phone: phone }, '')
  },

  /** 当前档案；bound=false 表示还没绑定。 */

  me: function () {
    return request('/api/wx/me', 'GET')
  },

  /** 建档 / 绑定既有档案。 */
  bind: function (profile) {
    return request('/api/wx/bind', 'POST', profile)
  },

  /** 参考数据：诊所、治疗项目。游客也能看，但统一走带票通道，少一条分支。 */
  clinics: function () {
    return request('/api/clinics', 'GET')
  },

  treatmentItems: function () {
    return request('/api/treatment-items', 'GET')
  },

  /**
   * 可约时段。
   * treatmentItemIds 用逗号拼成字符串：后端是 List<Integer>，逗号分隔是 Spring 的标准绑定方式，
   * 用数组序列化成 itemIds[0]=1 反而会因参数名带下标而绑不上。
   */
  availability: function (date, clinicId, itemIds) {
    let q = '/api/availability?date=' + date + '&minutes=' + SLOT_MINUTES
    if (clinicId) q += '&clinicId=' + clinicId
    if (itemIds && itemIds.length) q += '&treatmentItemIds=' + itemIds.join(',')
    return request(q, 'GET')
  },

  /**
   * 牙医名片（UC-02 患者选医生时看的那份资料）。
   * 接口失败不能挡住预约：调用方会退化成只显示姓名+职称，不弹错误。
   */
  dentists: function (clinicId) {
    return request('/api/wx/dentists' + (clinicId ? '?clinicId=' + clinicId : ''), 'GET')
  },

  dentist: function (id) {
    return request('/api/wx/dentists/' + id, 'GET')
  },

  /** 自助预约。渠道与患者都由服务端定，这里不传。 */
  book: function (payload) {
    return request('/api/wx/appointments', 'POST', payload)
  },

  myAppointments: function () {
    return request('/api/wx/appointments', 'GET')
  },

  /** 我的就诊记录：到诊时间、诊断、治疗明细（只读）。 */
  myVisits: function () {
    return request('/api/wx/visits', 'GET')
  },

  /** 我的账单：只读结算单（含逐行治疗明细），不含任何支付入口。 */
  statements: function () {
    return request('/api/wx/statements', 'GET')
  },

  cancel: function (appointmentId, reason) {
    return request('/api/wx/appointments/' + appointmentId + '/cancel', 'POST',
      { reason: reason || '' })
  }
}
