import 'package:flutter/material.dart';
import '../core/constants/constants.dart';
import '../core/storage/local_storage.dart';
import '../models/order_model.dart';
import '../models/product_model.dart';
import '../services/cashier_service.dart';

class CashierProvider extends ChangeNotifier {
  final CashierService _service = CashierService();

  List<ProductModel> _products = [];
  List<ProductModel> get products => _products;

  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> get categories => _categories;

  final List<OrderLineItem> _cartItems = [];
  List<OrderLineItem> get cartItems => _cartItems;

  int get totalCartQuantity =>
      _cartItems.fold<int>(0, (sum, item) => sum + item.quantity);

  int quantityOfProduct(int productId) {
    final idx = _cartItems.indexWhere((i) => i.id == productId);
    return idx == -1 ? 0 : _cartItems[idx].quantity;
  }

  int? _selectedSpaceId;
  int? get selectedSpaceId => _selectedSpaceId;

  int? _selectedSessionId;
  int? get selectedSessionId => _selectedSessionId;

  String? _selectedSpaceCode;
  String? get selectedSpaceCode => _selectedSpaceCode;

  String? _selectedSpaceName;
  String? get selectedSpaceName => _selectedSpaceName;

  String? _customerName;
  String? get customerName => _customerName;

  String? _customerPhone;
  String? get customerPhone => _customerPhone;

  double _discountRate = 1.0;
  double get discountRate => _discountRate;

  double _productDiscountRate = 1.0;
  double get productDiscountRate => _productDiscountRate;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  static int _toCents(double value) => (value * 100).round();
  static double _fromCents(int cents) => cents / 100.0;

  int get _rawTotalCents {
    int sumCents = 0;
    for (var item in _cartItems) {
      sumCents += _toCents(item.price) * item.quantity;
    }
    return sumCents;
  }

  /// 与后端 BillingCheckoutAppService 严格对齐：服务类享 serviceDiscount，实物/商品类享 productDiscount
  int get _payableCents {
    final raw = _rawTotalCents;
    if (raw <= 0) return 0;
    final srvRate = _discountRate.clamp(0.0, 1.0);
    final prodRate = _productDiscountRate.clamp(0.0, 1.0);
    int sumCents = 0;
    for (var item in _cartItems) {
      final lineCents = _toCents(item.price) * item.quantity;
      final rate = item.type == 'SERVICE' ? srvRate : prodRate;
      sumCents += (lineCents * rate).round();
    }
    return sumCents.clamp(0, raw);
  }

  double get rawTotalAmount => _fromCents(_rawTotalCents);

  double get discountAmount => _fromCents((_rawTotalCents - _payableCents).clamp(0, _rawTotalCents));

  double get payableAmount => _fromCents(_payableCents);

  CashierProvider({bool autoLoad = false}) {
    final hasToken = (LocalStorage.getString('seahorse_token') ?? '').isNotEmpty;
    if (autoLoad || hasToken) {
      loadProducts();
      loadCategories();
    }
  }

  Future<bool> loadProducts({String? storeId}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final list = await _service.getProducts(storeId: storeId);
      _products = list;
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// 拉取服务端最新项目与商品分类列表
  Future<bool> loadCategories({String? industry, String? storeId, String? tenantId}) async {
    try {
      final list = await _service.getCategories(industry: industry, storeId: storeId, tenantId: tenantId);
      if (list.isNotEmpty) {
        _categories = list;
      } else {
        // 自动从当前已加载的商品中提取分类
        final Set<String> extracted = {};
        for (var p in _products) {
          if (p.category.isNotEmpty) extracted.add(p.category);
        }
        if (extracted.isNotEmpty) {
          _categories = extracted.map((name) => {'id': null, 'name': name}).toList();
        } else {
          _categories = [];
        }
      }
      notifyListeners();
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 保存或新建分类至服务端，仅在服务端确认成功后同步更新本地状态
  Future<Map<String, dynamic>?> saveCategoryToServer(Map<String, dynamic> data, {String? oldName}) async {
    final saved = await _service.saveCategory(data);
    if (saved == null) return null;
    final finalName = saved['name']?.toString() ?? data['name']?.toString() ?? '';
    final dynamic finalId = saved['id'] ?? data['id'];
    final categoryItem = {'id': finalId, 'name': finalName, 'available': true};

    final existingIdx = _categories.indexWhere((c) =>
      (finalId != null && c['id'] == finalId) ||
      (oldName != null && c['name'] == oldName) ||
      c['name'] == finalName
    );

    if (existingIdx != -1) {
      _categories[existingIdx] = categoryItem;
    } else {
      _categories.add(categoryItem);
    }

    if (oldName != null && oldName.isNotEmpty && oldName != finalName) {
      for (int i = 0; i < _products.length; i++) {
        if (_products[i].category == oldName) {
          _products[i] = _products[i].copyWith(
            category: finalName,
          );
        }
      }
    }
    notifyListeners();
    return categoryItem;
  }

  /// 删除分类并仅在服务端删除成功后从本地移除
  Future<bool> deleteCategoryFromServer(dynamic id, String categoryName) async {
    bool success = false;
    if (id != null) {
      success = await _service.deleteCategory(id);
    } else {
      success = true;
    }
    if (!success) return false;
    _categories.removeWhere((c) => (id != null && c['id'] == id) || c['name'] == categoryName);
    notifyListeners();
    return true;
  }

  /// 统计某分类下的在售商品与服务数量
  int getProductCountByCategory(String categoryName) {
    if (categoryName.isEmpty) return 0;
    return _products.where((p) =>
      p.category == categoryName ||
      (categoryName == 'ALL')
    ).length;
  }

  /// 依据条形码/编码精准或容错查找商品 (优化去除反向模糊匹配，防止同条码识别不一致)
  ProductModel? findProductByBarcode(String barcode) {
    if (barcode.trim().isEmpty) return null;
    final clean = barcode.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (clean.isEmpty) return null;

    // 1. 第一优先级：全等精准匹配 (忽略大小写及特殊字符)
    for (var p in _products) {
      final pCode = p.productCode.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
      if (pCode.isNotEmpty && pCode == clean) {
        return p;
      }
    }

    // 2. 第二优先级：针对 EAN-13 与 UPC-A 的前导 0 容错匹配 (例如 069xxx 与 69xxx 互转)
    final noLeadingZero = clean.replaceFirst(RegExp(r'^0+'), '');
    if (noLeadingZero.isNotEmpty && noLeadingZero != clean) {
      for (var p in _products) {
        final pCode = p.productCode.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
        final pNoZero = pCode.replaceFirst(RegExp(r'^0+'), '');
        if (pNoZero.isNotEmpty && (pCode == noLeadingZero || pNoZero == clean || pNoZero == noLeadingZero)) {
          return p;
        }
      }
    }

    // 3. 第三优先级：正向精准包含匹配 (仅当编码有效长度>=4位时才允许，绝不反向包含，杜绝短码被所有长条码误伤)
    if (clean.length >= 4) {
      for (var p in _products) {
        final pCode = p.productCode.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
        if (pCode.length >= clean.length && pCode.contains(clean)) {
          return p;
        }
      }
    }

    return null;
  }

  /// 登记或新增商品并同步状态
  void addProduct(ProductModel product) {
    final idx = _products.indexWhere((p) => p.id == product.id && p.id > 0);
    if (idx != -1) {
      _products[idx] = product;
    } else {
      final codeIdx = _products.indexWhere((p) => p.productCode.isNotEmpty && p.productCode == product.productCode);
      if (codeIdx != -1) {
        _products[codeIdx] = product;
      } else {
        _products.insert(0, product);
      }
    }
    notifyListeners();
  }

  /// 向服务端持久化保存商品（禁止服务端失败时假装添加成功）
  Future<ProductModel?> saveProductToServer(ProductModel product) async {
    final saved = await _service.saveProduct(product);
    if (saved != null) {
      addProduct(saved);
      return saved;
    }
    return null;
  }

  /// 从服务端删除商品或服务项，仅在服务端成功后同步移除本地缓存与购物车
  Future<bool> deleteProductFromServer(dynamic id, {String? productCode}) async {
    bool success = false;
    if (id != null && id > 0) {
      success = await _service.deleteProduct(id);
    } else {
      success = true;
    }
    if (!success) return false;
    _products.removeWhere((p) => (id != null && id > 0 && p.id == id) || (productCode != null && productCode.isNotEmpty && p.productCode == productCode));
    _cartItems.removeWhere((item) => (id != null && id > 0 && item.id == id));
    notifyListeners();
    return true;
  }

  void bindSpace({int? spaceId, int? sessionId, String? spaceCode, String? spaceName, String? customerName, String? customerPhone}) {
    _selectedSpaceId = spaceId;
    _selectedSessionId = sessionId;
    _selectedSpaceCode = spaceCode;
    _selectedSpaceName = spaceName;
    _customerName = customerName;
    _customerPhone = customerPhone;
    notifyListeners();
  }

  void addToCart(ProductModel product) {
    final existingIndex = _cartItems.indexWhere((i) => i.id == product.id);
    if (existingIndex != -1) {
      _cartItems[existingIndex].quantity += 1;
    } else {
      _cartItems.add(OrderLineItem(
        id: product.id,
        title: product.title,
        price: product.price,
        quantity: 1,
        type: product.type,
      ));
    }
    notifyListeners();
  }

  void updateQuantity(int itemId, int newQuantity) {
    final index = _cartItems.indexWhere((i) => i.id == itemId);
    if (index != -1) {
      if (newQuantity <= 0) {
        _cartItems.removeAt(index);
      } else {
        _cartItems[index].quantity = newQuantity;
      }
      notifyListeners();
    }
  }

  void setCustomer(String? name, String? phone, {double? discountRate, double? productDiscountRate}) {
    _customerName = name;
    _customerPhone = phone;
    if (discountRate != null) {
      _discountRate = discountRate;
      _productDiscountRate = productDiscountRate ?? discountRate;
    } else if (productDiscountRate != null) {
      _productDiscountRate = productDiscountRate;
    }
    notifyListeners();
  }

  void setDiscountRate(double rate, {double? productRate}) {
    _discountRate = rate;
    _productDiscountRate = productRate ?? rate;
    notifyListeners();
  }

  void clearCart() {
    _cartItems.clear();
    _selectedSpaceId = null;
    _selectedSessionId = null;
    _selectedSpaceCode = null;
    _selectedSpaceName = null;
    _customerName = null;
    _customerPhone = null;
    _discountRate = 1.0;
    _productDiscountRate = 1.0;
    notifyListeners();
  }

  /// 登出/切账号时彻底清空门店商品、分类与购物车缓存，防止跨租户串味
  void reset() {
    _products = [];
    _categories = [];
    _isLoading = false;
    clearCart();
  }

  void setCartItemsFromSession(List<OrderLineItem> items) {
    _cartItems.clear();
    _cartItems.addAll(items);
    notifyListeners();
  }

  Future<OrderModel> checkout({
    required String storeId,
    required PaymentMethod paymentMethod,
    int? memberId,
    String? customerName,
    String? customerPhone,
    String? timeCardNo,
    int? timeCardSkuId,
  }) async {
    final order = await _service.checkout(
      storeId: storeId,
      spaceId: _selectedSpaceId,
      sessionId: _selectedSessionId,
      spaceCode: _selectedSpaceCode,
      spaceName: _selectedSpaceName,
      memberId: memberId,
      customerName: customerName ?? _customerName,
      customerPhone: customerPhone ?? _customerPhone,
      timeCardNo: timeCardNo,
      timeCardSkuId: timeCardSkuId,
      items: List.from(_cartItems),
      totalAmount: rawTotalAmount,
      discountAmount: discountAmount,
      payableAmount: payableAmount,
      paymentMethod: paymentMethod,
    );

    // 本地立即就地扣减实物商品剩余物理库存，保持界面即时响应
    for (final item in _cartItems) {
      final pIdx = _products.indexWhere((p) => (p.id > 0 && p.id == item.id) || (p.title.isNotEmpty && p.title == item.title));
      if (pIdx != -1) {
        final p = _products[pIdx];
        if (p.isPhysical) {
          final newStock = (p.stock - item.quantity).clamp(0, 999999);
          _products[pIdx] = p.copyWith(stock: newStock);
        }
      }
    }
    notifyListeners();

    clearCart();
    return order;
  }
}
