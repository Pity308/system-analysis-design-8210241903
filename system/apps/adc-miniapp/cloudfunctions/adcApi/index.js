/**
 * 云函数：把小程序请求转发到 ADC 后端。
 *
 * 为什么要多这一跳：微信体验版只允许请求「已备案的 HTTPS 域名」，
 * 本系统后端是明文 IP（http://47.111.70.208:8080），客户端直连会被拦。
 * 云函数调用走的是微信自己的通道，完全不校验域名白名单，
 * 所以小程序端换成 wx.cloud.callFunction 之后，体验版不点「打开调试」也能联网。
 *
 * 只做转发，不碰业务：鉴权仍然由后端用 Authorization 头里的票判定。
 * 用 Node 原生 http 模块，零依赖，云函数上传后无需装包。
 */
const http = require('http')

const BASE = process.env.ADC_API_BASE || 'http://47.111.70.208:8080'
const TIMEOUT = 8000

function forward(path, method, headers, body) {
  return new Promise(function (resolve, reject) {
    const u = new URL(BASE + path)
    const req = http.request(
      {
        hostname: u.hostname,
        port: u.port || 80,
        path: u.pathname + u.search,
        method: method,
        headers: headers,
        timeout: TIMEOUT
      },
      function (res) {
        let buf = ''
        res.setEncoding('utf8')
        res.on('data', function (c) { buf += c })
        res.on('end', function () { resolve({ status: res.statusCode, text: buf }) })
      }
    )
    req.on('timeout', function () { req.destroy(new Error('上游超时')) })
    req.on('error', reject)
    if (body) req.write(body)
    req.end()
  })
}

exports.main = async function (event) {
  const path = (event && event.path) || ''
  const method = ((event && event.method) || 'GET').toUpperCase()

  // 只允许转发到本系统的 /api 路径，避免被当成任意代理使用
  if (path.indexOf('/api/') !== 0) {
    return { status: 400, data: { message: '非法路径' } }
  }

  const headers = { 'Content-Type': 'application/json' }
  if (event.token) headers.Authorization = 'Bearer ' + event.token

  let body = null
  if (method !== 'GET' && method !== 'HEAD') body = JSON.stringify(event.data || {})

  try {
    const r = await forward(path, method, headers, body)
    let data
    try { data = JSON.parse(r.text) } catch (e) { data = r.text }
    return { status: r.status, data: data }
  } catch (e) {
    return { status: 0, data: { message: '云函数转发失败：' + e.message } }
  }
}
