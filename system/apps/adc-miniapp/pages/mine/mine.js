const api = require('../../utils/api.js')
const fmt = require('../../utils/format.js')
const app = getApp()

const STATUS_CLASS = {
  '待就诊': 'tag-amber',
  '已就诊': 'tag-green',
  '未到诊': 'tag-red',
  '已取消': 'tag-gray'
}

Page({
  data: {
    bound: false,
    loading: true,
    err: '',
    upcoming: [],
    history: [],
    patient: null,
    phoneOf: {},
    demoMode: false,
    demoBusy: false,
    feeSummary: { total: '0.00', paid: '0.00', due: '0.00' },
    feeRows: [],
    visitRows: []
  },

  onShow: function () {
    this.load()
  },

  onPullDownRefresh: function () {
    this.load().then(function () {
      wx.stopPullDownRefresh()
    })
  },

  load: function () {
    const that = this
    this.setData({ loading: true, err: '', demoMode: wx.getStorageSync('adc_demo_patient') === '1' })
    return app.ready().then(function () {
      return Promise.all([
        api.me(), api.myAppointments(), api.treatmentItems(), api.clinics(),
        api.statements(), api.myVisits()
      ])
    }).then(function (res) {
      const me = res[0] || {}
      const list = res[1] || []
      const itemName = {}
      ;(res[2] || []).forEach(function (i) { itemName[i.itemId] = i.itemName })
      const phoneOf = {}
      ;(res[3] || []).forEach(function (c) { phoneOf[c.clinicId] = c.phone })
      const statements = res[4] || []
      const visits = res[5] || []
      const priceOf = {}
      ;(res[2] || []).forEach(function (i) { priceOf[i.itemId] = Number(i.unitPrice || 0) })

      const upcoming = []
      const history = []
      list.forEach(function (a) {
        const p = fmt.parseTime(a.appointmentTime)
        const hours = fmt.hoursUntil(a.appointmentTime)
        const pending = a.status === '待就诊'
        const cancellable = pending && hours >= 24
        const row = {
          appointmentId: a.appointmentId,
          appointmentNo: a.appointmentNo,
          dateText: p.date,
          timeText: p.time,
          clinicName: a.clinicName,
          dentistName: a.dentistName,
          clinicPhone: phoneOf[a.clinicId] || '',
          status: a.status,
          statusClass: STATUS_CLASS[a.status] || 'tag-gray',
          itemNames: (a.treatmentItemIds || []).map(function (id) {
            return itemName[id]
          }).filter(Boolean).join('、'),
          // 预估费用 = 所选项目单价合计；实际以到店结算单为准
          estFee: (a.treatmentItemIds || []).reduce(function (sum, id) {
            return sum + (priceOf[id] || 0)
          }, 0).toFixed(2),
          note: a.note || '',
          cancelReason: a.cancelReason || '',
          pending: pending,
          cancellable: cancellable,
          // 不足 24 小时时页面只提示，真正的拒绝在服务端（扩展 7a）
          lockHint: pending && !cancellable ? '距开始不足 24 小时，请致电诊所' : ''
        }
        if (pending) upcoming.push(row)
        else history.push(row)
      })

      // 待就诊：后端已按时间正序，最近的一次排最上；历史：倒序，刚过去的在上
      history.reverse()

      let total = 0, paid = 0
      statements.forEach(function (st) {
        total += Number(st.totalDue || 0)
        paid += Number(st.paidAmount || 0)
      })
      const feeRows = statements.slice(0, 3).map(function (st) {
        const p = fmt.parseTime(st.issueDate + 'T00:00:00')
        return {
          statementNo: st.statementNo,
          dateText: p.date,
          total: Number(st.totalDue || 0).toFixed(2),
          paid: Number(st.paidAmount || 0).toFixed(2),
          status: st.status,
          statusClass: st.status === '已支付' ? 'tag-green' : 'tag-amber'
        }
      })
      const visitRows = visits.slice(0, 3).map(function (v) {
        const p = fmt.parseTime(v.arrivalTime)
        const sum = (v.treatments || []).reduce(function (n, t) {
          return n + Number(t.subtotal || 0)
        }, 0)
        return {
          visitId: v.visitId,
          dateText: p.date,
          timeText: p.time,
          dentistName: v.dentistName,
          diagnosis: v.diagnosis || '—',
          complaint: v.chiefComplaint || '',
          total: sum.toFixed(2),
          items: (v.treatments || []).map(function (t) {
            return t.itemName + (t.toothCode ? '（' + t.toothCode + '）' : '')
          }).join('、')
        }
      })

      that.setData({
        feeSummary: {
          total: total.toFixed(2),
          paid: paid.toFixed(2),
          due: (total - paid).toFixed(2)
        },
        feeRows: feeRows,
        visitRows: visitRows,
        bound: !!(me && me.bound),
        patient: (me && me.patient) || null,
        upcoming: upcoming,
        history: history,
        phoneOf: phoneOf,
        loading: false
      })
    }).catch(function (e) {
      that.setData({ loading: false, err: e.message })
    })
  },

  goBill: function () {
    wx.switchTab({ url: '/pages/bill/bill' })
  },

  callClinic: function (e) {
    const phone = e.currentTarget.dataset.phone
    if (!phone) {
      wx.showToast({ title: '请拨打诊所前台电话', icon: 'none' })
      return
    }
    wx.makePhoneCall({ phoneNumber: phone, fail: function () {} })
  },

  /** 扩展 7a：24 小时外才允许自助取消，且必须二次确认 */
  cancel: function (e) {
    const that = this
    const id = Number(e.currentTarget.dataset.id)
    const no = e.currentTarget.dataset.no
    if (!id) return

    wx.showModal({
      title: '取消预约',
      content: '确认取消 ' + no + ' 吗？取消后可重新选择时段。',
      confirmText: '取消预约',
      cancelText: '再想想',
      confirmColor: '#c0392b',
      success: function (r) {
        if (!r.confirm) return
        wx.showLoading({ title: '处理中', mask: true })
        api.cancel(id, '患者在小程序自助取消').then(function () {
          wx.hideLoading()
          wx.showToast({ title: '已取消', icon: 'success' })
          that.load()
        }).catch(function (err) {
          wx.hideLoading()
          wx.showModal({
            title: '没能取消',
            content: err.message,
            showCancel: false
          })
        })
      }
    })
  },

  goBook: function () {
    wx.switchTab({ url: '/pages/book/book' })
  },

  goBind: function () {
    wx.navigateTo({ url: '/pages/bind/bind' })
  },

  /**
   * 演示登录：课程演示用，账号口令写死在服务端配置里（adc.wx.demo-*）。
   * 拿到的是正常的票，只是 openid 固定成演示档案，所以后续每个请求照样验票，
   * 改参数也越权不了——这不是绕过鉴权的后门。
   */
  demoLogin: function () {
    const that = this
    if (this.data.demoBusy) return
    this.setData({ demoBusy: true })
    wx.showLoading({ title: '进入演示…', mask: true })
    api.demoLogin('demo', '123456').then(function () {
      wx.setStorageSync('adc_demo_patient', '1')
      // 手动进入时清掉“不再自动演示”的标记，下次启动恢复自动进入
      wx.removeStorageSync('adc_demo_off')
      app.resetLogin()
      return app.ready()
    }).then(function () {
      wx.hideLoading()
      that.setData({ demoBusy: false })
      wx.showToast({ title: '已进入演示账号', icon: 'success' })
      that.load()
    }).catch(function (e) {
      wx.hideLoading()
      that.setData({ demoBusy: false })
      wx.showModal({
        title: '进入失败',
        content: (e && e.message) || '服务端未开放演示登录，请稍后重试',
        showCancel: false
      })
    })
  },

  /** 退出登录：清票并重新登录，演示时可用来换一位患者 */
  logout: function () {
    const that = this
    wx.showModal({
      title: '退出登录',
      content: '退出后需要重新填写就诊档案。演示模式下会以新的微信身份进入，可用来模拟不同的患者。',
      confirmText: '退出',
      confirmColor: '#c0392b',
      success: function (r) {
        if (!r.confirm) return
        api.logout()
        wx.removeStorageSync('adc_demo_patient')
        // 主动退出就别在下次启动又自动进演示，否则“退出”形同虚设
        wx.setStorageSync('adc_demo_off', '1')
        app.resetLogin()
        that.setData({ bound: false, patient: null, upcoming: [], history: [], loading: true })
        wx.reLaunch({ url: '/pages/book/book' })
      }
    })
  }
})
