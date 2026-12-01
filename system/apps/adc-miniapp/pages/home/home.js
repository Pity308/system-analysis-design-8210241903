const api = require('../../utils/api.js')
const CONFIG = require('../../config.js')
const avatar = require('../../utils/avatar.js')
const app = getApp()

/**
 * 首页：医院简介 + 医生团队 + 诊疗项目。
 *
 * 三块内容全部来自接口，不在前端写死：诊所数与椅位来自 /api/clinics，
 * 医生来自 /api/dentists（与员工端牙医名片同一份数据），项目来自 /api/treatment-items。
 * 哪一块拉失败就只隐藏哪一块，首页不至于整页白掉。
 */
Page({
  data: {
    patient: null,
    bound: false,
    todayText: '',
    clinics: [],
    clinicsTop: [],
    chairTotal: 0,
    docs: [],
    items: [],
    loadingDocs: true,
    loadingItems: true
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
    app.ready().then(function (r) {
      const p = (r && r.patient) || (app.globalData && app.globalData.patient)
      that.setData({ patient: p || null, bound: !!p })
    }).catch(function () {
      that.setData({ patient: null, bound: false })
    })

    api.clinics().then(function (list) {
      const open = (list || []).filter(function (c) { return c.status === '营业' })
      let chairs = 0
      open.forEach(function (c) { chairs += Number(c.chairCount || 0) })
      that.setData({
        clinics: open,
        // 12 家门店全列会把首页拉得很长，只展示前 3 家，其余用一句话带过
        clinicsTop: open.slice(0, 3),
        chairTotal: chairs
      })
    }).catch(function () {})

    api.dentists().then(function (list) {
      that.setData({
        docs: (list || []).map(function (c) {
          return {
            employeeId: c.employeeId,
            fullName: c.fullName,
            title: c.title || '',
            education: c.education || '',
            school: c.school || '',
            practiceYears: c.practiceYears || 0,
            totalAppointments: c.totalAppointments || 0,
            specialtyTags: c.specialtyTags || '',
            intro: c.intro || '',
            avatar: avatar.srcOf(c, CONFIG.BASE_URL)
          }
        }),
        loadingDocs: false
      })
    }).catch(function () { that.setData({ loadingDocs: false }) })

    api.treatmentItems().then(function (list) {
      that.setData({
        items: (list || []).filter(function (i) { return i.active }).map(function (i) {
          return {
            itemId: i.itemId,
            itemName: i.itemName,
            priceText: '¥' + Number(i.unitPrice).toFixed(0),
            description: i.description || ''
          }
        }),
        loadingItems: false
      })
    }).catch(function () { that.setData({ loadingItems: false }) })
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
