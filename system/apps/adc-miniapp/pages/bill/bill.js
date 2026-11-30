const api = require('../../utils/api.js')
const fmt = require('../../utils/format.js')

/**
 * 我的账单：只读查询。
 * 本系统收款是到店行为，微信端不提供支付/红冲入口——页面只展示结算单与逐行明细。
 */
Page({
  data: {
    list: [],
    loading: true,
    err: '',
    totalUnpaid: '0.00',
    settledCount: 0
  },

  onShow: function () { this.load() },

  load: function () {
    const that = this
    that.setData({ loading: true, err: '' })
    api.statements().then(function (rows) {
      let unpaid = 0
      let settled = 0
      const list = (rows || []).map(function (s) {
        if (s.status === '待支付' || s.status === '已出具') {
          unpaid += Number(s.totalDue || 0) - Number(s.paidAmount || 0)
        }
        if (s.status === '已结算') settled++
        const lines = (s.lines || []).map(function (l) {
          return {
            label: (l.itemName || '治疗项目') + (l.toothCode ? ' · 牙位 ' + l.toothCode : ''),
            amount: fmt.money(l.subtotal || 0)
          }
        })
        return {
          statementId: s.statementId,
          statementNo: s.statementNo,
          dateText: (s.issueDate || '').replace(/-/g, '/'),
          clinicName: s.clinicName || '',
          status: s.status,
          statusClass: s.status === '已结算' ? 'ok' :
                       s.status === '已红冲' ? 'gray' : 'warn',
          totalText: fmt.money(s.totalDue || 0),
          paidText: fmt.money(s.paidAmount || 0),
          dueText: fmt.money(Number(s.totalDue || 0) - Number(s.paidAmount || 0)),
          lines: lines,
          open: false
        }
      })
      that.setData({
        list: list,
        totalUnpaid: unpaid.toFixed(2),
        settledCount: settled,
        loading: false
      })
    }).catch(function (e) {
      that.setData({ loading: false, err: e.message || '账单加载失败' })
    })
  },

  toggle: function (e) {
    const id = Number(e.currentTarget.dataset.id)
    this.setData({
      list: this.data.list.map(function (s) {
        return s.statementId === id ? Object.assign({}, s, { open: !s.open }) : s
      })
    })
  },

  goBook: function () { wx.switchTab({ url: '/pages/book/book' }) }
})
