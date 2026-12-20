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
  onLaunch() {
    this.globalData.baseUrl = resolveBaseUrl()
    try {
      const savedToken = wx.getStorageSync('seahorse_member_token')
      const savedMemberId = wx.getStorageSync('seahorse_member_id')
      const savedMemberInfo = wx.getStorageSync('seahorse_member_info')
      if (savedToken) this.globalData.memberToken = savedToken
      if (savedMemberId) this.globalData.memberId = Number(savedMemberId) || null
      if (savedMemberInfo && typeof savedMemberInfo === 'object') {
        this.globalData.memberInfo = savedMemberInfo
      }
    } catch (e) {}
    console.log('海马智慧门店顾客端小程序启动 - 记住每位好客。')
  }
})
