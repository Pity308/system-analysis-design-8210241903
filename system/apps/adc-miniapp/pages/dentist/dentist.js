const api = require('../../utils/api.js')
const CONFIG = require('../../config.js')
const avatar = require('../../utils/avatar.js')

/**
 * 牙医简介（UC-02 选医生时的辅助页）。
 * 简历内容来自 V13 dentist_profile + 预约/就诊实时统计，
 * 与员工端「牙医名片」页是同一个接口、同一份数据，避免两处口径不一致。
 */
Page({
  data: {
    card: null,
    avatar: '',
    tags: [],
    honors: [],
    loading: true,
    err: ''
  },

  onLoad: function (options) {
    const id = Number(options.id || 0)
    if (!id) {
      this.setData({ loading: false, err: '缺少牙医编号' })
      return
    }
    const that = this
    api.dentist(id).then(function (c) {
      if (!c || !c.employeeId) throw new Error('没有找到这位医生的名片')
      that.setData({
        card: c,
        avatar: avatar.srcOf(c, CONFIG.BASE_URL),
        tags: (c.specialtyTags || '').split('、').filter(Boolean),
        honors: (c.honors || '').split('\n').filter(Boolean),
        loading: false
      })
    }).catch(function (e) {
      that.setData({ loading: false, err: e.message || '医生简介加载失败' })
    })
  },

  back: function () {
    wx.navigateBack()
  }
})
