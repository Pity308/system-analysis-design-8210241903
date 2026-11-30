const api = require('../../utils/api.js')
const CONFIG = require('../../config.js')
const app = getApp()

/**
 * 首页（四个 tab 的入口）。
 * 未建档也能看：推荐医生、诊所与须知都是公开信息，只有"我的"那块需要绑定，
 * 否则患者一进来就报错，会以为小程序坏了。
 */
Page({
  data: {
    patient: null,
    bound: false,
    docs: [],
    loadingDocs: true,
    todayText: ''
  },

  onLoad: function () {
    const d = new Date()
    const week = ['日', '一', '二', '三', '四', '五', '六'][d.getDay()]
    this.setData({
      todayText: (d.getMonth() + 1) + ' 月 ' + d.getDate() + ' 日 · 周' + week
    })
  },

  onShow: function () {
    const that = this
    // 登录是异步的，首屏直接读 globalData 会误判成"未建档"，必须等 ready
    app.ready().then(function (r) {
      const p = (r && r.patient) || (app.globalData && app.globalData.patient)
      that.setData({ patient: p || null, bound: !!p })
    }).catch(function () {
      that.setData({ patient: null, bound: false })
    })

    // 医生名片失败就只隐藏推荐区，不影响首页其他内容
    api.dentists().then(function (list) {
      that.setData({
        docs: (list || []).slice(0, 3).map(function (c) {
          return {
            employeeId: c.employeeId,
            fullName: c.fullName,
            title: c.title || '',
            specialtyTags: c.specialtyTags || '',
            practiceYears: c.practiceYears || 0,
            totalAppointments: c.totalAppointments || 0,
            avatar: c.avatarPath ? CONFIG.BASE_URL + c.avatarPath : ''
          }
        }),
        loadingDocs: false
      })
    }).catch(function () { that.setData({ loadingDocs: false }) })
  },

  goBook: function () { wx.switchTab({ url: '/pages/book/book' }) },
  goBill: function () { wx.switchTab({ url: '/pages/bill/bill' }) },
  goMine: function () { wx.switchTab({ url: '/pages/mine/mine' }) },
  goBind: function () { wx.navigateTo({ url: '/pages/bind/bind' }) },
  goDentist: function (e) {
    const id = Number(e.currentTarget.dataset.employee)
    if (id) wx.navigateTo({ url: '/pages/dentist/dentist?id=' + id })
  }
})
