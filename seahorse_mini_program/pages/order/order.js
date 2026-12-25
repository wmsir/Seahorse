const app = getApp()
const { request, parseContextFromRaw } = require('../../utils/request')

Page({
  data: {
    products: [],
    filteredProducts: [],
    categories: ['全部'],
    activeCategory: '全部',
    cart: [],
    cartQtyMap: {},
    totalCount: 0,
    selectedSpace: null,
    notesInput: '',
    loading: false,
    loadError: '',
    submitting: false,
    callingService: false,
    lastCallTime: 0,
    totalAmount: '0.00'
  },

  onLoad() {
    this.loadProducts()
  },

  onShow() {
    if (app.globalData.scannedCode) {
      const code = app.globalData.scannedCode
      app.globalData.scannedCode = null
      this.matchSpaceByScannedCode(code)
    } else if (app.globalData.selectedSpace) {
      this.setData({ selectedSpace: app.globalData.selectedSpace })
    }
    if (app.globalData.pendingProduct) {
      const pending = app.globalData.pendingProduct
      app.globalData.pendingProduct = null
      this.appendToCart(pending)
    }
  },

  async onPullDownRefresh() {
    try {
      await this.loadProducts()
    } finally {
      wx.stopPullDownRefresh()
    }
  },

  applyCategoryFilter(products, activeCategory) {
    const cat = activeCategory || '全部'
    if (cat === '全部') return products
    return products.filter((p) => (p.categoryName || p.category || '默认分类') === cat)
  },

  syncCartState(cart) {
    const qtyMap = {}
    let totalCount = 0
    let totalCents = 0
    for (const entry of cart) {
      const qty = Math.max(1, Number(entry.quantity) || 1)
      qtyMap[String(entry.id)] = qty
      totalCount += qty
      totalCents += Math.round((Number(entry.price) || 0) * 100) * qty
    }
    this.setData({
      cart,
      cartQtyMap: qtyMap,
      totalCount,
      totalAmount: (totalCents / 100).toFixed(2)
    })
  },

  async loadProducts() {
    this.setData({ loading: true, loadError: '' })
    try {
      const list = await request({
        url: `/product/list?storeId=${encodeURIComponent(app.globalData.storeId)}`
      })
      const products = Array.isArray(list) ? list : []
      const catSet = ['全部']
      for (const p of products) {
        const c = (p.categoryName || p.category || '').trim()
        if (c && !catSet.includes(c)) catSet.push(c)
      }
      const nextCat = catSet.includes(this.data.activeCategory) ? this.data.activeCategory : '全部'
      this.setData({
        products,
        categories: catSet,
        activeCategory: nextCat,
        filteredProducts: this.applyCategoryFilter(products, nextCat),
        loading: false,
        loadError: ''
      })
    } catch (err) {
      const msg = (err && err.message) || '商品菜单加载失败，请下拉或点击重试'
      this.setData({ loading: false, loadError: msg })
      wx.showToast({ title: msg, icon: 'none' })
    }
  },

  handleSelectCategory(e) {
    const cat = e.currentTarget.dataset.cat || '全部'
    this.setData({
      activeCategory: cat,
      filteredProducts: this.applyCategoryFilter(this.data.products, cat)
    })
  },

  onNotesInput(e) {
    this.setData({ notesInput: (e.detail && e.detail.value) ? e.detail.value : '' })
  },

  async matchSpaceByScannedCode(rawCode) {
    const hint = parseContextFromRaw(rawCode)
    if (hint.storeId || hint.tenantId) {
      const storeChanged = hint.storeId && hint.storeId !== app.globalData.storeId
      app.applyStoreContext({ storeId: hint.storeId, tenantId: hint.tenantId })
      if (storeChanged) {
        this.loadProducts()
      }
    }
    try {
      const list = await request({
        url: `/space/list?storeId=${encodeURIComponent(app.globalData.storeId)}`
      })
      const spaces = Array.isArray(list) ? list : []
      const matched = spaces.find((s) => {
        if (hint.spaceId != null && Number(s.id) === hint.spaceId) return true
        const codeUpper = hint.spaceCode.toUpperCase()
        if (!codeUpper) return false
        return (
          String(s.spaceCode || '').toUpperCase() === codeUpper ||
          String(s.code || '').toUpperCase() === codeUpper ||
          String(s.spaceName || '').toUpperCase() === codeUpper
        )
      })
      if (matched) {
        if (matched.status === 'MAINTENANCE') {
          wx.showToast({ title: '该工位维护停用中，暂不可点单', icon: 'none' })
          return null
        }
        app.globalData.selectedSpace = matched
        this.setData({ selectedSpace: matched })
        wx.showToast({ title: `已绑定 ${matched.spaceName || matched.spaceCode}`, icon: 'success' })
        return matched
      }
      app.globalData.selectedSpace = null
      this.setData({ selectedSpace: null })
      wx.showToast({ title: '未找到扫码对应的桌台/工位，请核对后重试', icon: 'none', duration: 2500 })
      return null
    } catch (err) {
      wx.showToast({ title: (err && err.message) || '工位识别失败，请检查网络连接', icon: 'none' })
      return null
    }
  },

  handleScanBindSpace() {
    wx.scanCode({
      success: (res) => {
        if (res && res.result) {
          this.matchSpaceByScannedCode(res.result)
        }
      },
      fail: (err) => {
        const msg = (err && err.errMsg) ? String(err.errMsg) : ''
        if (msg.indexOf('cancel') !== -1) return
        wx.showToast({ title: '扫码失败，请重试或返回首页选择工位', icon: 'none' })
      }
    })
  },

  async handleCallService(e) {
    const serviceType = e.currentTarget.dataset.type || '呼叫服务员'
    if (this.data.callingService) return
    const space = this.data.selectedSpace
    if (!space) {
      wx.showToast({ title: '请先扫码或选择所在工位', icon: 'none' })
      return
    }
    const now = Date.now()
    if (now - this.data.lastCallTime < 10000) {
      wx.showToast({ title: '已通知服务管家，请稍候片刻', icon: 'none' })
      return
    }
    this.setData({ callingService: true })
    try {
      await request({
        url: '/space/call-service',
        method: 'POST',
        data: {
          spaceId: space.id,
          spaceCode: space.spaceCode || space.code || '',
          spaceName: space.spaceName || space.name || '包厢',
          serviceType,
          storeId: app.globalData.storeId,
          tenantId: app.globalData.tenantId,
          notes: this.data.notesInput.trim() || ''
        }
      })
      this.setData({ lastCallTime: Date.now() })
      wx.showToast({ title: `已呼叫：${serviceType}`, icon: 'success' })
    } catch (err) {
      wx.showToast({ title: (err && err.message) || '呼叫发送失败，请重试', icon: 'none' })
    } finally {
      this.setData({ callingService: false })
    }
  },

  appendToCart(item) {
    if (!item || item.id == null) return
    const cart = this.data.cart.map((c) => ({ ...c }))
    const idx = cart.findIndex((c) => String(c.id) === String(item.id))
    if (idx >= 0) {
      cart[idx].quantity = Math.min(99, (Number(cart[idx].quantity) || 1) + 1)
    } else {
      cart.push({
        id: item.id,
        name: item.name || item.title || '服务项目',
        price: Number(item.price) || 0,
        quantity: 1
      })
    }
    this.syncCartState(cart)
  },

  handleAddItem(e) {
    const item = e.currentTarget.dataset.item
    this.appendToCart(item)
  },

  handleDecrementItem(e) {
    const item = e.currentTarget.dataset.item
    if (!item || item.id == null) return
    const cart = this.data.cart.map((c) => ({ ...c }))
    const idx = cart.findIndex((c) => String(c.id) === String(item.id))
    if (idx === -1) return
    const nextQty = (Number(cart[idx].quantity) || 1) - 1
    if (nextQty <= 0) {
      cart.splice(idx, 1)
    } else {
      cart[idx].quantity = nextQty
    }
    this.syncCartState(cart)
  },

  handleClearCart() {
    if (this.data.cart.length === 0) return
    wx.showModal({
      title: '清空待追加清单',
      content: '确定要清空已选的全部项目吗？',
      success: (res) => {
        if (res.confirm) {
          this.syncCartState([])
        }
      }
    })
  },

  async resolveTargetSpace() {
    if (this.data.selectedSpace && this.data.selectedSpace.id) {
      return this.data.selectedSpace
    }
    if (app.globalData.scannedCode) {
      const code = app.globalData.scannedCode
      app.globalData.scannedCode = null
      const matched = await this.matchSpaceByScannedCode(code)
      if (matched) return matched
    }
    throw new Error('请先扫描桌台/包厢二维码或返回首页选择工位后再下单')
  },

  async handleSubmitAppend() {
    if (this.data.cart.length === 0 || this.data.submitting) return

    this.setData({ submitting: true })
    wx.showLoading({ title: '正在提交点单...' })

    try {
      const space = await this.resolveTargetSpace()
      const member = app.globalData.memberInfo || {}
      const customerName = member.realName || member.name || '小程序扫码贵宾'
      const customerPhone = member.phone || ''
      const orderNote = (this.data.notesInput || '').trim()

      const itemsPayload = this.data.cart.map((entry) => ({
        productId: Number(entry.id),
        quantity: Math.max(1, Number(entry.quantity) || 1),
        modifiers: orderNote || entry.name || ''
      }))

      // 统一调用免登扫码自助下单端点（服务端校验价格并同步播报）
      const result = await request({
        url: '/space/qr-order',
        method: 'POST',
        data: {
          storeId: app.globalData.storeId,
          spaceId: space.id,
          spaceCode: space.spaceCode || space.code || '',
          customerName,
          customerPhone,
          guestCount: 1,
          notes: orderNote,
          items: itemsPayload
        }
      })

      wx.hideLoading()
      this.syncCartState([])
      this.setData({ submitting: false, notesInput: '' })
      const serverPayable = result && result.payableAmount != null ? Number(result.payableAmount).toFixed(2) : null
      wx.showModal({
        title: '点单已送达门店',
        content: `已同步推送至【${space.spaceName || space.name || '当前工位'}】${serverPayable ? `，当前累计消费 ￥${serverPayable}` : ''}，服务人员将尽快为您安排！`,
        showCancel: false,
        success: () => {
          wx.switchTab({ url: '/pages/index/index' })
        }
      })
    } catch (err) {
      wx.hideLoading()
      this.setData({ submitting: false })
      wx.showToast({
        title: (err && err.message) ? err.message : '网络异常，下单失败',
        icon: 'none',
        duration: 2600
      })
    }
  }
})
