const app = getApp()

Page({
  data: {
    loggedIn: false,
    loading: false,
    loggingIn: false,
    phoneInput: '',
    passwordInput: '',
    profile: {
      member: {},
      dualBalance: {},
      timeCards: [],
      preferences: []
    },
    principalDisplay: '0.00',
    giftDisplay: '0.00',
    totalDisplay: '0.00'
  },

  onLoad() {
    this.loadMemberProfile()
  },

  onShow() {
    this.loadMemberProfile()
  },

  onPullDownRefresh() {
    this.loadMemberProfile(() => {
      wx.stopPullDownRefresh()
    })
  },

  getAuthSession() {
    const token = app.globalData.memberToken || wx.getStorageSync('seahorse_member_token') || ''
    const storedId = app.globalData.memberId || (app.globalData.memberInfo && app.globalData.memberInfo.id) || wx.getStorageSync('seahorse_member_id')
    const memberId = storedId ? Number(storedId) : null
    return { token, memberId: Number.isFinite(memberId) && memberId > 0 ? memberId : null }
  },

  clearAuthSession() {
    app.globalData.memberToken = ''
    app.globalData.memberId = null
    app.globalData.memberInfo = null
    try {
      wx.removeStorageSync('seahorse_member_token')
      wx.removeStorageSync('seahorse_member_id')
      wx.removeStorageSync('seahorse_member_info')
    } catch (e) {}
    this.setData({
      loggedIn: false,
      profile: {
        member: {},
        dualBalance: {},
        timeCards: [],
        preferences: []
      },
      principalDisplay: '0.00',
      giftDisplay: '0.00',
      totalDisplay: '0.00'
    })
  },

  onPhoneInput(e) {
    this.setData({ phoneInput: (e.detail && e.detail.value) ? e.detail.value.trim() : '' })
  },

  onPasswordInput(e) {
    this.setData({ passwordInput: (e.detail && e.detail.value) ? e.detail.value : '' })
  },

  handleMemberLogin() {
    if (this.data.loggingIn) return
    const phone = (this.data.phoneInput || '').trim()
    const password = (this.data.passwordInput || '').trim()
    if (!phone) {
      wx.showToast({ title: '请输入会员手机号', icon: 'none' })
      return
    }
    if (!password) {
      wx.showToast({ title: '请输入会员卡密或登录密码', icon: 'none' })
      return
    }

    this.setData({ loggingIn: true })
    wx.request({
      url: `${app.globalData.baseUrl}/auth/member-login`,
      method: 'POST',
      data: { phone, password },
      header: {
        'Content-Type': 'application/json',
        'X-Tenant-Id': app.globalData.tenantId,
        'X-Store-Id': app.globalData.storeId
      },
      success: (res) => {
        if (res.data?.code === 200 && res.data.data && res.data.data.token) {
          const authData = res.data.data
          const memberId = Number(authData.memberId || authData.userId || authData.id) || null
          app.globalData.memberToken = authData.token
          app.globalData.memberId = memberId
          app.globalData.memberInfo = authData
          try {
            wx.setStorageSync('seahorse_member_token', authData.token)
            if (memberId) wx.setStorageSync('seahorse_member_id', memberId)
            wx.setStorageSync('seahorse_member_info', authData)
          } catch (e) {}
          this.setData({ passwordInput: '' })
          wx.showToast({ title: '会员登录成功', icon: 'success' })
          this.loadMemberProfile()
        } else {
          wx.showToast({ title: res.data?.message || '登录失败，请核对手机号与密码', icon: 'none' })
        }
      },
      fail: () => {
        wx.showToast({ title: '网络异常，登录请求失败', icon: 'none' })
      },
      complete: () => {
        this.setData({ loggingIn: false })
      }
    })
  },

  handleLogout() {
    wx.showModal({
      title: '退出登录',
      content: '确认退出当前会员账号吗？',
      success: (res) => {
        if (res.confirm) {
          this.clearAuthSession()
          wx.showToast({ title: '已退出登录', icon: 'none' })
        }
      }
    })
  },

  loadMemberProfile(done) {
    const { token, memberId } = this.getAuthSession()
    if (!token || !memberId) {
      this.setData({ loggedIn: false, loading: false })
      if (typeof done === 'function') done()
      return
    }

    this.setData({ loading: true })
    wx.request({
      url: `${app.globalData.baseUrl}/member-portal/profile`,
      data: { memberId },
      header: {
        'Authorization': `Bearer ${token}`,
        'X-Tenant-Id': app.globalData.tenantId,
        'X-Store-Id': app.globalData.storeId
      },
      success: (res) => {
        if (res.statusCode === 401 || res.data?.code === 401) {
          this.clearAuthSession()
          wx.showToast({ title: '登录状态已过期，请重新登录', icon: 'none' })
          return
        }
        if (res.data?.code === 200 && res.data.data) {
          const data = res.data.data
          const principalCents = Math.round((Number(data.dualBalance?.principalBalance ?? 0) || 0) * 100)
          const giftCents = Math.round((Number(data.dualBalance?.giftBalance ?? 0) || 0) * 100)
          this.setData({
            loggedIn: true,
            profile: data,
            principalDisplay: (principalCents / 100).toFixed(2),
            giftDisplay: (giftCents / 100).toFixed(2),
            totalDisplay: ((principalCents + giftCents) / 100).toFixed(2)
          })
        } else {
          wx.showToast({ title: res.data?.message || '会员资料加载失败', icon: 'none' })
        }
      },
      fail: () => {
        wx.showToast({ title: '网络异常，会员档案加载失败', icon: 'none' })
      },
      complete: () => {
        this.setData({ loading: false })
        if (typeof done === 'function') done()
      }
    })
  }
})
