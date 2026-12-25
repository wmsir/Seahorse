import 'package:dio/dio.dart';
import '../core/storage/local_storage.dart';
import '../core/constants/constants.dart';
import '../core/network/api_client.dart';
import '../models/order_model.dart';
import '../models/product_model.dart';
class CashierService {
  final ApiClient _client = ApiClient();
  final List<OrderModel> _recentOrders = [];

  Future<List<ProductModel>> getProducts({String? storeId}) async {
    try {
      final response = await _client.dio.get('/product/list', queryParameters: {
        if (storeId != null && storeId.isNotEmpty) 'storeId': storeId,
      });
      if (response.statusCode == 200 && response.data != null) {
        final dynamic raw = response.data;
        final list = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
        if (list is List) {
          return list.map((e) => ProductModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
        }
      }
    } catch (e) {
      print('CashierService getProducts from server error: $e');
      rethrow;
    }
    return [];
  }

  /// 保存或录入新商品至云端服务端
  Future<ProductModel?> saveProduct(ProductModel product, {String? storeId}) async {
    try {
      final payload = product.toJson();
      final effStoreId = (storeId != null && storeId.isNotEmpty)
          ? storeId
          : (LocalStorage.getString('seahorse_store_id') ?? 'S001');
      final effTenantId = LocalStorage.getString('seahorse_tenant_id') ?? 'T001';
      payload['storeId'] = effStoreId;
      payload['tenantId'] = effTenantId;
      final response = await _client.dio.post('/product/save', data: payload);
      if (ApiClient.isSuccess(response) && response.data != null) {
        final dynamic raw = response.data;
        final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
        if (data is Map) {
          return ProductModel.fromJson(Map<String, dynamic>.from(data));
        }
      }
    } catch (e) {
      print('CashierService saveProduct error: $e');
    }
    return null;
  }

  /// 删除商品或服务项目
  Future<bool> deleteProduct(dynamic id) async {
    try {
      final response = await _client.dio.delete('/product/$id');
      return ApiClient.isSuccess(response);
    } catch (e) {
      print('CashierService deleteProduct server response: $e');
    }
    return false;
  }

  /// 获取项目与商品分类列表
  Future<List<Map<String, dynamic>>> getCategories({String? industry, String? storeId, String? tenantId}) async {
    try {
      final Map<String, dynamic> params = {};
      if (industry != null && industry.isNotEmpty) params['industry'] = industry;
      if (storeId != null && storeId.isNotEmpty) params['storeId'] = storeId;
      if (tenantId != null && tenantId.isNotEmpty) params['tenantId'] = tenantId;

      final response = await _client.dio.get(
        '/product/categories',
        queryParameters: params.isNotEmpty ? params : null,
      );
      if (response.statusCode == 200 && response.data != null) {
        final dynamic raw = response.data;
        final list = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
        if (list is List) {
          return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      }
    } catch (e) {
      print('CashierService getCategories error: $e');
    }
    return [];
  }

  /// 创建或更新分类
  Future<Map<String, dynamic>?> saveCategory(Map<String, dynamic> categoryData) async {
    try {
      final response = await _client.dio.post('/product/category/save', data: categoryData);
      if (ApiClient.isSuccess(response) && response.data != null) {
        final dynamic raw = response.data;
        final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
        if (data is Map) {
          return Map<String, dynamic>.from(data);
        }
      }
    } catch (e) {
      print('CashierService saveCategory error: $e');
    }
    return null;
  }

  /// 删除分类
  Future<bool> deleteCategory(dynamic id) async {
    try {
      final response = await _client.dio.delete('/product/category/$id');
      return ApiClient.isSuccess(response);
    } catch (e) {
      print('CashierService deleteCategory error: $e');
    }
    return false;
  }



  /// 执行移动收银结账
  Future<OrderModel> checkout({
    required String storeId,
    int? spaceId,
    int? sessionId,
    String? spaceCode,
    String? spaceName,
    int? memberId,
    String? customerName,
    String? customerPhone,
    String? timeCardNo,
    int? timeCardSkuId,
    required List<OrderLineItem> items,
    required double totalAmount,
    double discountAmount = 0.0,
    required double payableAmount,
    required PaymentMethod paymentMethod,
  }) async {
    final now = DateTime.now();
    final orderNo = 'ORD${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}${now.millisecondsSinceEpoch % 100000}';

    final roundedTotal = (totalAmount * 100).round() / 100.0;
    final roundedDiscount = (discountAmount * 100).round() / 100.0;
    final roundedPayable = (payableAmount * 100).round() / 100.0;

    String backendChannel;
    switch (paymentMethod) {
      case PaymentMethod.memberCard:
        backendChannel = 'STORED_VALUE';
        break;
      case PaymentMethod.timesCard:
        backendChannel = 'TIME_CARD';
        break;
      case PaymentMethod.wechat:
        backendChannel = 'WECHAT';
        break;
      case PaymentMethod.alipay:
        backendChannel = 'ALIPAY';
        break;
      case PaymentMethod.cash:
        backendChannel = 'CASH';
        break;
    }

    try {
      final savedCashierName = LocalStorage.getString('seahorse_real_name');
      final savedUser = LocalStorage.getString('seahorse_user');
      final cashierDisplayName = (savedCashierName != null && savedCashierName.trim().isNotEmpty)
          ? savedCashierName.trim()
          : ((savedUser != null && savedUser.trim().isNotEmpty) ? savedUser.trim() : '前台收银员');
      final resolvedSkuId = timeCardSkuId ?? int.tryParse(timeCardNo ?? '');

      final checkoutCmd = {
        'orderNo': orderNo,
        if (memberId != null) 'memberId': memberId,
        if (spaceId != null) 'spaceId': spaceId,
        if (sessionId != null) 'sessionId': sessionId,
        'totalAmount': roundedTotal,
        'actualAmount': roundedPayable,
        'discountAmount': roundedDiscount,
        'spaceName': spaceName ?? '移动收银台',
        'customerName': customerName ?? '散客顾客',
        'customerPhone': customerPhone ?? '',
        'cashierName': cashierDisplayName,
        if (timeCardNo != null && timeCardNo.isNotEmpty) 'timeCardNo': timeCardNo,
        'splitItems': [
          {
            'channel': backendChannel,
            'amount': roundedPayable,
            if (backendChannel == 'CASH') 'tenderedAmount': roundedPayable,
            if (backendChannel == 'TIME_CARD' && resolvedSkuId != null) 'timeCardSkuId': resolvedSkuId,
            if (backendChannel == 'TIME_CARD') 'timeCardDeductCount': 1,
            if (timeCardNo != null && timeCardNo.isNotEmpty) 'timeCardNo': timeCardNo,
          }
        ],
        'items': items.map((it) => {
          'productId': it.id,
          'productName': it.title,
          'productType': it.type == 'RETAIL' ? 'PHYSICAL' : it.type,
          'price': it.price,
          'quantity': it.quantity,
        }).toList(),
      };
      final response = await _client.dio.post('/billing/checkout', data: checkoutCmd);
      if (!ApiClient.isSuccess(response)) {
        throw Exception(ApiClient.extractErrorMessage(response, fallback: '结账校验未通过，未完成结算'));
      }
      String confirmedOrderNo = orderNo;
      if (response.data is Map) {
        final body = response.data['data'];
        if (body is Map && body['order'] is Map && body['order']['orderNo'] != null) {
          confirmedOrderNo = body['order']['orderNo'].toString();
        }
      }

      final order = OrderModel(
        orderNo: confirmedOrderNo,
        storeId: storeId,
        spaceCode: spaceCode,
        spaceName: spaceName,
        customerName: customerName,
        customerPhone: customerPhone,
        items: items,
        totalAmount: roundedTotal,
        discountAmount: roundedDiscount,
        payableAmount: roundedPayable,
        paymentMethod: paymentMethod,
        status: 'PAID',
        createTime: now,
        payTime: now,
      );

      _recentOrders.insert(0, order);
      return order;
    } on DioException catch (e) {
      throw Exception(e.message ?? ApiClient.resolveFriendlyError(e));
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('结账处理失败：$e');
    }
  }

  /// 获取门店常用服务要求与特殊备注标签 (多端云端双向同步)
  Future<List<String>> getCommonRemarks(String storeId, [String? industry]) async {
    try {
      final response = await _client.dio.get('/store/common-remarks', queryParameters: {
        'storeId': storeId,
        if (industry != null) 'industry': industry,
      });
      if (response.statusCode == 200 && response.data != null) {
        final raw = response.data;
        final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
        if (data is List) {
          return data.map((e) => e.toString()).toList();
        }
      }
    } catch (e) {
      print('CashierService getCommonRemarks error: $e');
    }
    return [];
  }

  /// 保存门店常用服务要求与特殊备注标签 (手机端/浏览器双向同步)
  Future<bool> saveCommonRemarks(String storeId, List<String> remarks) async {
    try {
      final response = await _client.dio.post('/store/common-remarks', data: {
        'storeId': storeId,
        'remarks': remarks,
      });
      return ApiClient.isSuccess(response);
    } catch (e) {
      print('CashierService saveCommonRemarks error: $e');
      return false;
    }
  }

  /// 获取门店服务人员称谓展示规则 (NICKNAME_FIRST, NICKNAME, REAL_NAME, BOTH)
  Future<String> getStaffDisplayMode(String storeId) async {
    try {
      final response = await _client.dio.get('/store/staff-display-mode', queryParameters: {
        'storeId': storeId,
      });
      if (response.statusCode == 200 && response.data != null) {
        final raw = response.data;
        final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
        if (data is Map && data['staffDisplayMode'] != null) {
          return data['staffDisplayMode'].toString();
        }
      }
    } catch (e) {
      print('CashierService getStaffDisplayMode error: $e');
    }
    return 'NICKNAME_FIRST';
  }

  List<OrderModel> getRecentOrders() => _recentOrders;
}
