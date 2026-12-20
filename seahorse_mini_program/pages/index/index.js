const app = getApp()

Page({
  data: {
    storeInfo: {},
    spaces: [],
    hotProducts: [],
    loadError: ''
  },

  onLoad() {
    this.reloadAll()
  },

  reloadAll(done) {
    this.setData({ loadError: '' })
    this.loadStoreInfo()
    this.loadHotProducts()
    this.loadSpaces(done)
  },

  onPullDownRefresh() {
    this.reloadAll(() => {
      wx.stopPullDownRefresh()
    })
  },

  loadStoreInfo() {
    wx.request({
      url: `${app.globalData.baseUrl}/industry/current`,
      header: {
        'X-Tenant-Id': app.globalData.tenantId,
        'X-Store-Id': app.globalData.storeId
      },
      success: (res) => {
        if (res.data?.code === 200) {
          this.setData({ storeInfo: res.data.data || {} })
        }
      },
      fail: () => {
        this.setData({ loadError: '门店信息加载失败，请检查网络后重试' })
        wx.showToast({ title: '门店信息加载失败', icon: 'none' })
      }
    })
  },

  loadSpaces(done) {
    wx.request({
      url: `${app.globalData.baseUrl}/space/list`,
      header: {
        'X-Tenant-Id': app.globalData.tenantId,
        'X-Store-Id': app.globalData.storeId
      },
      success: (res) => {
        if (res.data?.code === 200 && Array.isArray(res.data.data)) {
          this.setData({ spaces: res.data.data, loadError: '' })
        } else {
          this.setData({ loadError: res.data?.message || '工位状态加载失败' })
          wx.showToast({ title: res.data?.message || '工位状态加载失败', icon: 'none' })
        }
      },
      fail: () => {
        this.setData({ loadError: '网络连接异常，工位看板加载失败' })
        wx.showToast({ title: '网络异常，请下拉或点击重试', icon: 'none' })
      },
      complete: () => {
        if (typeof done === 'function') done()
      }
    })
  },

  loadHotProducts() {
    wx.request({
      url: `${app.globalData.baseUrl}/product/list`,
      header: {
        'X-Tenant-Id': app.globalData.tenantId,
        'X-Store-Id': app.globalData.storeId
      },
      success: (res) => {
        if (res.data?.code === 200 && Array.isArray(res.data.data)) {
          this.setData({ hotProducts: res.data.data })
        }
      },
      fail: () => {
        this.setData({ loadError: '热门项目加载失败，请重试' })
        wx.showToast({ title: '商品项目加载失败', icon: 'none' })
      }
    })
  },

  handleRetryLoad() {
    this.reloadAll()
  },

  handleScanTable() {
    wx.scanCode({
      success: (res) => {
        if (res && res.result) {
          app.globalData.scannedCode = String(res.result).trim()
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
    if (item) {
      app.globalData.selectedSpace = item
      app.globalData.scannedCode = null
    }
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
