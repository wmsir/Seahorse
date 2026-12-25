function resolveBaseUrl() {
  try {
    const customUrl = wx.getStorageSync('seahorse_mp_api_base')
    if (customUrl && /^https?:\/\//i.test(String(customUrl).trim())) {
      return String(customUrl).trim().replace(/\/+$/, '')
    }
  } catch (e) {}

  try {
    if (typeof wx.getAccountInfoSync === 'function') {
      const info = wx.getAccountInfoSync()
      const envVersion = info && info.miniProgram && info.miniProgram.envVersion
      if (envVersion === 'develop') {
        return 'http://localhost:8082/api'
      }
    }
  } catch (e) {}

  return 'https://fwpt.cn/api'
}

App({
  globalData: {
    baseUrl: resolveBaseUrl(),
    tenantId: 'T001',
    storeId: 'S001',
    memberInfo: null,
    memberId: null,
    memberToken: '',
    currentSession: null,
    selectedSpace: null,
    scannedCode: null,
    pendingProduct: null
  },

  applyStoreContext(ctx) {
    if (!ctx) return
    if (ctx.storeId && String(ctx.storeId).trim()) {
      this.globalData.storeId = String(ctx.storeId).trim()
      try { wx.setStorageSync('seahorse_mp_store_id', this.globalData.storeId) } catch (e) {}
    }
    if (ctx.tenantId && String(ctx.tenantId).trim()) {
      this.globalData.tenantId = String(ctx.tenantId).trim()
      try { wx.setStorageSync('seahorse_mp_tenant_id', this.globalData.tenantId) } catch (e) {}
    }
  },

  onLaunch(options) {
    this.globalData.baseUrl = resolveBaseUrl()
    try {
      const savedStoreId = wx.getStorageSync('seahorse_mp_store_id')
      const savedTenantId = wx.getStorageSync('seahorse_mp_tenant_id')
      if (savedStoreId) this.globalData.storeId = String(savedStoreId)
      if (savedTenantId) this.globalData.tenantId = String(savedTenantId)

      const savedToken = wx.getStorageSync('seahorse_member_token')
      const savedMemberId = wx.getStorageSync('seahorse_member_id')
      const savedMemberInfo = wx.getStorageSync('seahorse_member_info')
      if (savedToken) this.globalData.memberToken = savedToken
      if (savedMemberId) this.globalData.memberId = Number(savedMemberId) || null
      if (savedMemberInfo && typeof savedMemberInfo === 'object') {
        this.globalData.memberInfo = savedMemberInfo
      }
    } catch (e) {}

    if (options && options.query) {
      const q = options.query
      this.applyStoreContext({ storeId: q.storeId, tenantId: q.tenantId })
      if (q.spaceId || q.spaceCode) {
        const parts = []
        if (q.storeId) parts.push(`storeId=${encodeURIComponent(q.storeId)}`)
        if (q.tenantId) parts.push(`tenantId=${encodeURIComponent(q.tenantId)}`)
        if (q.spaceId) parts.push(`spaceId=${encodeURIComponent(q.spaceId)}`)
        if (q.spaceCode) parts.push(`spaceCode=${encodeURIComponent(q.spaceCode)}`)
        this.globalData.scannedCode = `?${parts.join('&')}`
      } else if (q.scene) {
        this.globalData.scannedCode = decodeURIComponent(q.scene)
      }
    }
    console.log('海马智慧门店顾客端小程序启动 - 记住每位好客。')
  }
})
