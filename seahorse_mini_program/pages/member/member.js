const app = getApp()
const { request } = require('../../utils/request')

Page({
  data: {
    loggedIn: false,
    loading: false,
    loggingIn: false,
    sendingCode: false,
    countdown: 0,
    loginMode: 'code', // 'code' | 'password'
    phoneInput: '',
    codeInput: '',
    passwordInput: '',
    loadError: '',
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

  _timer: null,
  _lastFetchAt: 0,

  onLoad() {
    this.loadMemberProfile()
  },

  onShow() {
    if (Date.now() - this._lastFetchAt > 1500) {
      this.loadMemberProfile()
    }
  },

  onUnload() {
    if (this._timer) {
      clearInterval(this._timer)
      this._timer = null
    }
  },

  async onPullDownRefresh() {
    try {
      await this.loadMemberProfile()
    } finally {
      wx.stopPullDownRefresh()
    }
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
      loadError: '',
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

  switchLoginMode(e) {
    const mode = e.currentTarget.dataset.mode || 'code'
    this.setData({ loginMode: mode })
  },

  onPhoneInput(e) {
    this.setData({ phoneInput: (e.detail && e.detail.value) ? e.detail.value.trim() : '' })
  },

  onCodeInput(e) {
    this.setData({ codeInput: (e.detail && e.detail.value) ? e.detail.value.trim() : '' })
  },

  onPasswordInput(e) {
    this.setData({ passwordInput: (e.detail && e.detail.value) ? e.detail.value : '' })
  },

  async handleSendCode() {
    if (this.data.sendingCode || this.data.countdown > 0) return
    const phone = (this.data.phoneInput || '').trim()
    if (!/^1\d{10}$/.test(phone)) {
      wx.showToast({ title: '请输入正确的 11 位手机号码', icon: 'none' })
      return
    }
    this.setData({ sendingCode: true })
    try {
      const data = await request({
        url: '/auth/member-send-code',
        method: 'POST',
        data: { phone }
      })
      if (data && data.devCode) {
        this.setData({ codeInput: String(data.devCode) })
      }
      wx.showToast({ title: '验证码已发送，请注意查收', icon: 'success' })
      this.startCountdown(60)
    } catch (err) {
      wx.showToast({ title: (err && err.message) || '发送验证码失败', icon: 'none' })
    } finally {
      this.setData({ sendingCode: false })
    }
  },

  startCountdown(seconds) {
    if (this._timer) clearInterval(this._timer)
    this.setData({ countdown: seconds })
    this._timer = setInterval(() => {
      const next = this.data.countdown - 1
      if (next <= 0) {
        clearInterval(this._timer)
        this._timer = null
        this.setData({ countdown: 0 })
      } else {
        this.setData({ countdown: next })
      }
    }, 1000)
  },

  async handleMemberLogin() {
    if (this.data.loggingIn) return
    const phone = (this.data.phoneInput || '').trim()
    if (!/^1\d{10}$/.test(phone)) {
      wx.showToast({ title: '请输入正确的 11 位会员手机号', icon: 'none' })
      return
    }
    const payload = { phone }
    if (this.data.loginMode === 'code') {
      const code = (this.data.codeInput || '').trim()
      if (!code) {
        wx.showToast({ title: '请输入 6 位短信验证码', icon: 'none' })
        return
      }
      payload.code = code
    } else {
      const password = (this.data.passwordInput || '').trim()
      if (!password) {
        wx.showToast({ title: '请输入会员卡密或登录密码', icon: 'none' })
        return
      }
      payload.password = password
    }

    this.setData({ loggingIn: true })
    try {
      const authData = await request({
        url: '/auth/member-login',
        method: 'POST',
        data: payload
      })
      if (!authData || !authData.token) {
        throw new Error('登录鉴权失败，请检查输入信息')
      }
      const memberId = Number(authData.memberId || authData.userId || authData.id) || null
      app.globalData.memberToken = authData.token
      app.globalData.memberId = memberId
      app.globalData.memberInfo = authData
      if (authData.tenantId || authData.storeId) {
        app.applyStoreContext({ tenantId: authData.tenantId, storeId: authData.storeId })
      }
      try {
        wx.setStorageSync('seahorse_member_token', authData.token)
        if (memberId) wx.setStorageSync('seahorse_member_id', memberId)
        wx.setStorageSync('seahorse_member_info', authData)
      } catch (e) {}
      this.setData({ passwordInput: '', codeInput: '' })
      wx.showToast({ title: '会员登录成功', icon: 'success' })
      await this.loadMemberProfile()
    } catch (err) {
      wx.showToast({ title: (err && err.message) || '登录失败，请核对手机号与凭证', icon: 'none' })
    } finally {
      this.setData({ loggingIn: false })
    }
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

  async loadMemberProfile() {
    const { token, memberId } = this.getAuthSession()
    if (!token || !memberId) {
      this.setData({ loggedIn: false, loading: false, loadError: '' })
      return
    }

    this._lastFetchAt = Date.now()
    this.setData({ loading: true, loadError: '' })
    try {
      const data = await request({
        url: `/member-portal/profile?memberId=${encodeURIComponent(memberId)}`,
        auth: true
      })
      if (data && typeof data === 'object') {
        const principalCents = Math.round((Number(data.dualBalance?.principalBalance ?? 0) || 0) * 100)
        const giftCents = Math.round((Number(data.dualBalance?.giftBalance ?? 0) || 0) * 100)
        this.setData({
          loggedIn: true,
          loadError: '',
          profile: data,
          principalDisplay: (principalCents / 100).toFixed(2),
          giftDisplay: (giftCents / 100).toFixed(2),
          totalDisplay: ((principalCents + giftCents) / 100).toFixed(2)
        })
      }
    } catch (err) {
      if (err && (err.statusCode === 401 || err.code === 401)) {
        this.clearAuthSession()
        wx.showToast({ title: '登录状态已过期，请重新登录', icon: 'none' })
        return
      }
      const msg = (err && err.message) || '网络异常，会员档案加载失败'
      this.setData({ loggedIn: true, loadError: msg })
      wx.showToast({ title: msg, icon: 'none' })
    } finally {
      this.setData({ loading: false })
    }
  }
})
