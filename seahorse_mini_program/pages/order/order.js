const app = getApp()

function requestAsync(options) {
  return new Promise((resolve, reject) => {
    wx.request({
      ...options,
      header: {
        'Content-Type': 'application/json',
        'X-Tenant-Id': app.globalData.tenantId,
        'X-Store-Id': app.globalData.storeId,
        ...(options.header || {})
      },
      success: (res) => resolve(res),
      fail: (err) => reject(err)
    })
  })
}

function parseScannedSpaceHint(rawCode) {
  const code = String(rawCode || '').trim()
  if (!code) return { spaceId: null, spaceCode: '' }
  let spaceId = null
  let spaceCode = ''
  const idMatch = code.match(/[?&]spaceId=(\d+)/i) || code.match(/^SEAHORSE:SPACE:ID:(\d+)$/i)
  if (idMatch) {
    spaceId = Number(idMatch[1])
  }
  const codeMatch = code.match(/[?&]spaceCode=([^&#]+)/i) || code.match(/^SEAHORSE:SPACE:([^:\s]+)$/i)
  if (codeMatch) {
    spaceCode = decodeURIComponent(codeMatch[1]).trim()
  }
  if (!spaceId && !spaceCode) {
    if (/^\d+$/.test(code)) {
      spaceId = Number(code)
    }
    spaceCode = code
  }
  return { spaceId, spaceCode }
}

Page({
  data: {
    products: [],
    cart: [],
    cartQtyMap: {},
    totalCount: 0,
    selectedSpace: null,
    submitting: false,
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

  loadProducts() {
    requestAsync({
      url: `${app.globalData.baseUrl}/product/list?storeId=${app.globalData.storeId}`,
      method: 'GET'
    }).then((res) => {
      if (res.data?.code === 200 && Array.isArray(res.data.data)) {
        this.setData({ products: res.data.data })
      } else {
        wx.showToast({ title: res.data?.message || '商品菜单加载失败', icon: 'none' })
      }
    }).catch(() => {
      wx.showToast({ title: '网络异常，商品菜单加载失败', icon: 'none' })
    })
  },

  async matchSpaceByScannedCode(rawCode) {
    const hint = parseScannedSpaceHint(rawCode)
    try {
      const res = await requestAsync({
        url: `${app.globalData.baseUrl}/space/list?storeId=${app.globalData.storeId}`,
        method: 'GET'
      })
      const spaces = res.data?.code === 200 && Array.isArray(res.data.data) ? res.data.data : []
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
        app.globalData.selectedSpace = matched
        this.setData({ selectedSpace: matched })
        wx.showToast({ title: `已绑定 ${matched.spaceName || matched.spaceCode}`, icon: 'success' })
        return matched
      }
      app.globalData.selectedSpace = null
      this.setData({ selectedSpace: null })
      wx.showToast({ title: '未找到扫码对应的桌台/工位，请核对后重试', icon: 'none', duration: 2500 })
      return null
    } catch (e) {
      wx.showToast({ title: '工位识别失败，请检查网络连接', icon: 'none' })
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

  appendToCart(item) {
    if (!item || item.id == null) return
    const cart = this.data.cart.map((c) => ({ ...c }))
    const idx = cart.findIndex((c) => String(c.id) === String(item.id))
    if (idx >= 0) {
      cart[idx].quantity = (Number(cart[idx].quantity) || 1) + 1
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

  handleRemoveCartItem(e) {
    const id = e.currentTarget.dataset.id
    const cart = this.data.cart.filter((c) => String(c.id) !== String(id))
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

  async ensureActiveSessionId(space) {
    const activeRes = await requestAsync({
      url: `${app.globalData.baseUrl}/session/active-list`,
      method: 'GET'
    })
    if (activeRes.data?.code === 200 && Array.isArray(activeRes.data.data)) {
      const matched = activeRes.data.data.find(
        (s) => Number(s.spaceId) === Number(space.id) && s.status !== 'CLOSED' && s.status !== 'SETTLED_WAIT_CLEAN'
      )
      if (matched && matched.id) {
        return matched.id
      }
    }

    const openRes = await requestAsync({
      url: `${app.globalData.baseUrl}/session/open`,
      method: 'POST',
      data: {
        spaceId: space.id,
        customerName: (app.globalData.memberInfo && app.globalData.memberInfo.realName) || '小程序扫码贵宾',
        guestCount: 1,
        notes: '微信小程序自助开台点单'
      }
    })
    if (openRes.data?.code === 200 && openRes.data.data?.id) {
      return openRes.data.data.id
    }
    throw new Error(openRes.data?.message || '自动开台失败，请稍后重试')
  },

  async handleSubmitAppend() {
    if (this.data.cart.length === 0 || this.data.submitting) return

    this.setData({ submitting: true })
    wx.showLoading({ title: '追加下单中...' })

    try {
      const space = await this.resolveTargetSpace()
      const sessionId = await this.ensureActiveSessionId(space)

      const itemsPayload = this.data.cart.map((entry) => ({
        productId: Number(entry.id) || 1,
        quantity: Math.max(1, Number(entry.quantity) || 1),
        modifiers: entry.name || ''
      }))

      const appendRes = await requestAsync({
        url: `${app.globalData.baseUrl}/session/append`,
        method: 'POST',
        data: {
          sessionId,
          items: itemsPayload,
          operatorType: 'CUSTOMER',
          operatorName: (app.globalData.memberInfo && app.globalData.memberInfo.realName) || '小程序顾客'
        }
      })

      if (appendRes.data?.code !== 200) {
        throw new Error(appendRes.data?.message || '追加下单失败')
      }

      wx.hideLoading()
      this.syncCartState([])
      this.setData({ submitting: false })
      wx.showModal({
        title: '追加下单成功',
        content: `已同步推送至【${space.spaceName || space.name || '当前工位'}】，请稍候！`,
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
        duration: 2500
      })
    }
  }
})
