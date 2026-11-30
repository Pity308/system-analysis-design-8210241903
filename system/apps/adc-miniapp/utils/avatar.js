/**
 * 医生头像。
 *
 * 系统里那三张 AI 形象照同时存在于两处：员工端静态资源 /dentists/*.jpg，
 * 以及小程序包内 images/dentists/*.jpg（同一批文件，缩到 240px）。
 *
 * 为什么优先用包内图：医生形象属于"很少变、必须稳定"的素材，
 * 走网络的话，服务器 dist 没更新、或弱网时，患者看到的会是旧版手绘头像甚至空白。
 * 包内图与员工端是同一张源图，视觉一致；遇到包内没有的医生（将来新增的），
 * 再回落到服务端 avatarPath，不至于没头像。
 */
const LOCAL = {
  1: '/images/dentists/chen-liqun.jpg',
  2: '/images/dentists/zhou-min.jpg',
  3: '/images/dentists/huang-zhiyuan.jpg'
}

const BY_NAME = {
  '陈立群': LOCAL[1],
  '周敏': LOCAL[2],
  '黄志远': LOCAL[3]
}

/** 包内图；没有则返回空串。 */
function localOf(card) {
  if (!card) return ''
  return LOCAL[card.employeeId] || BY_NAME[card.fullName] || ''
}

/** 列表/详情统一用这个取头像地址。 */
function srcOf(card, baseUrl) {
  const local = localOf(card)
  if (local) return local
  return card && card.avatarPath ? baseUrl + card.avatarPath : ''
}

module.exports = { localOf: localOf, srcOf: srcOf }
