const app = getApp()
const { request, parseContextFromRaw } = require('../../utils/request')

const STATUS_META = {
  IDLE: { label: '空闲可扫码', cls: 'item-idle' },
  OCCUPIED: { label: '服务履约中', cls: 'item-occupied' },
  DIRTY: { label: '待清扫整理', cls: 'item-dirty' },
  MAINTENANCE: { label: '维护停用中', cls: 'item-maint' }
}

Page({
  data: {
    storeInfo: {},
    spaces: [],
    hotProducts: [],
    loading: false,
    loadError: ''
  },

  onLoad(options) {
    if (options && (options.storeId || options.tenantId)) {
      app.applyStoreContext({ storeId: options.storeId, tenantId: options.tenantId })
    }
    if (options && (options.spaceId || options.spaceCode || options.scene)) {
      const code = options.scene
        ? decodeURIComponent(options.scene)
        : `?storeId=${encodeURIComponent(options.storeId || app.globalData.storeId)}&spaceId=${encodeURIComponent(options.spaceId || '')}&spaceCode=${encodeURIComponent(options.spaceCode || '')}`
      app.globalData.scannedCode = code
      wx.switchTab({ url: '/pages/order/order' })
      return
    }
    this.reloadAll()
  },

  async reloadAll() {
    this.setData({ loading: true, loadError: '' })
    const results = await Promise.allSettled([
      this.loadStoreInfo(),
      this.loadSpaces(),
      this.loadHotProducts()
    ])
    const failed = results.filter((r) => r.status === 'rejected')
    if (failed.length === results.length) {
      const msg = (failed[0].reason && failed[0].reason.message) || '网络连接异常，请检查网络后重试'
      this.setData({ loadError: msg })
    }
    this.setData({ loading: false })
  },

  async onPullDownRefresh() {
    try {
      await this.reloadAll()
    } finally {
      wx.stopPullDownRefresh()
    }
  },

  async loadStoreInfo() {
    const data = await request({
      url: `/industry/current?storeId=${encodeURIComponent(app.globalData.storeId)}`
    })
    if (data && typeof data === 'object') {
      if (data.tenantId) app.applyStoreContext({ tenantId: data.tenantId })
      this.setData({ storeInfo: data })
    }
  },

  async loadSpaces() {
    const data = await request({
      url: `/space/list?storeId=${encodeURIComponent(app.globalData.storeId)}`
    })
    const list = Array.isArray(data) ? data : []
    const decorated = list.map((item) => {
      const meta = STATUS_META[item.status] || STATUS_META.IDLE
      return {
        ...item,
        statusLabel: meta.label,
        statusClass: meta.cls
      }
    })
    this.setData({ spaces: decorated, loadError: '' })
  },

  async loadHotProducts() {
    const data = await request({
      url: `/product/list?storeId=${encodeURIComponent(app.globalData.storeId)}`
    })
    this.setData({ hotProducts: Array.isArray(data) ? data : [] })
  },

  handleRefreshSpaces() {
    this.loadSpaces().catch((err) => {
      wx.showToast({ title: err.message || '刷新工位失败', icon: 'none' })
    })
  },

  handleRetryLoad() {
    this.reloadAll()
  },

  handleScanTable() {
    wx.scanCode({
      success: (res) => {
        if (res && res.result) {
          const raw = String(res.result).trim()
          const parsed = parseContextFromRaw(raw)
          if (parsed.storeId || parsed.tenantId) {
            app.applyStoreContext({ storeId: parsed.storeId, tenantId: parsed.tenantId })
          }
          app.globalData.scannedCode = raw
          app.globalData.selectedSpace = null
          wx.showToast({ title: '扫码联动成功', icon: 'success' })
          wx.switchTab({ url: '/pages/order/order' })
        } else {
          wx.showToast({ title: '未识别到有效工位码', icon: 'none' })
        }
      },
      fail: (err) => {
        const msg = (err && err.errMsg) ? String(err.errMsg) : ''
        if (msg.indexOf('cancel') !== -1) return
        wx.showToast({ title: '扫码失败，请重试或在下方选择工位', icon: 'none' })
      }
    })
  },

  handleSelectSpace(e) {
    const item = e.currentTarget.dataset.item
    if (!item) return
    if (item.status === 'MAINTENANCE') {
      wx.showToast({ title: '该工位维护停用中，请选择其他工位', icon: 'none' })
      return
    }
    app.globalData.selectedSpace = item
    app.globalData.scannedCode = null
    wx.switchTab({ url: '/pages/order/order' })
  },

  handleDirectOrder(e) {
    const item = e.currentTarget.dataset.item
    if (item) {
      app.globalData.pendingProduct = item
    }
    wx.switchTab({ url: '/pages/order/order' })
  }
})
