function parseContextFromRaw(rawInput) {
  const raw = String(rawInput || '').trim()
  const out = { storeId: '', tenantId: '', spaceId: null, spaceCode: '' }
  if (!raw) return out

  const storeMatch = raw.match(/[?&]storeId=([^&#]+)/i)
  if (storeMatch) out.storeId = decodeURIComponent(storeMatch[1]).trim()

  const tenantMatch = raw.match(/[?&]tenantId=([^&#]+)/i)
  if (tenantMatch) out.tenantId = decodeURIComponent(tenantMatch[1]).trim()

  const idMatch = raw.match(/[?&]spaceId=(\d+)/i) || raw.match(/^SEAHORSE:SPACE:ID:(\d+)$/i)
  if (idMatch) out.spaceId = Number(idMatch[1])

  const codeMatch = raw.match(/[?&]spaceCode=([^&#]+)/i) || raw.match(/^SEAHORSE:SPACE:([^:\s]+)$/i)
  if (codeMatch) out.spaceCode = decodeURIComponent(codeMatch[1]).trim()

  if (!out.spaceId && !out.spaceCode && !out.storeId) {
    if (/^\d+$/.test(raw)) {
      out.spaceId = Number(raw)
    }
    out.spaceCode = raw
  }
  return out
}

function request(options) {
  const app = getApp()
  const baseUrl = (app && app.globalData && app.globalData.baseUrl) || 'https://fwpt.cn/api'
  const url = /^https?:\/\//i.test(options.url || '')
    ? options.url
    : `${baseUrl}${options.url.startsWith('/') ? options.url : '/' + options.url}`

  const headers = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    'X-Client-Platform': 'WeChatMiniProgram'
  }
  if (app && app.globalData) {
    if (app.globalData.tenantId) headers['X-Tenant-Id'] = app.globalData.tenantId
    if (app.globalData.storeId) headers['X-Store-Id'] = app.globalData.storeId
    if (options.auth && app.globalData.memberToken) {
      headers['Authorization'] = `Bearer ${app.globalData.memberToken}`
    }
  }
  if (options.header) {
    Object.assign(headers, options.header)
  }

  return new Promise((resolve, reject) => {
    wx.request({
      url,
      method: options.method || 'GET',
      data: options.data,
      header: headers,
      timeout: options.timeout || 12000,
      success: (res) => {
        const statusCode = res.statusCode || 0
        const body = res.data
        if (statusCode === 401 || (body && typeof body === 'object' && body.code === 401)) {
          const err = new Error((body && body.message) || '登录状态已过期，请重新登录')
          err.statusCode = 401
          err.code = 401
          reject(err)
          return
        }
        if (statusCode < 200 || statusCode >= 300) {
          const err = new Error((body && body.message) || `服务响应异常 (${statusCode})`)
          err.statusCode = statusCode
          reject(err)
          return
        }
        if (body && typeof body === 'object' && body.code !== undefined && body.code !== 200) {
          const err = new Error(body.message || '请求处理失败，请稍后重试')
          err.statusCode = statusCode
          err.code = body.code
          reject(err)
          return
        }
        resolve(body && typeof body === 'object' && 'data' in body ? body.data : body)
      },
      fail: () => {
        reject(new Error('网络连接异常，请检查网络后重试'))
      }
    })
  })
}

module.exports = {
  request,
  parseContextFromRaw
}
