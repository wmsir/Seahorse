import '../core/storage/local_storage.dart';
import '../core/network/api_client.dart';
import '../models/member_model.dart';

class MemberService {
  final ApiClient _client = ApiClient();
  final List<MemberModel> _localMembers = [];

  void clearCache() {
    _localMembers.clear();
  }

  Future<List<MemberModel>> getMembers({String? query, String? tenantId, String? storeId}) async {
    try {
      final savedTenantId = LocalStorage.getString('seahorse_tenant_id');
      final String curTenantId = (tenantId != null && tenantId.isNotEmpty)
          ? tenantId
          : ((savedTenantId != null && savedTenantId.isNotEmpty) ? savedTenantId : 'T001');

      final savedStoreId = LocalStorage.getString('seahorse_store_id');
      final String curStoreId = (storeId != null && storeId.isNotEmpty)
          ? storeId
          : ((savedStoreId != null && savedStoreId.isNotEmpty) ? savedStoreId : 'S001');

      final Map<String, dynamic> params = {
        'tenantId': curTenantId,
        'storeId': curStoreId,
      };
      if (query != null && query.trim().isNotEmpty) {
        params['query'] = query.trim();
      }

      final response = await _client.dio.get('/member/search', queryParameters: params);
      List<MemberModel> mapped = [];
      bool serverOk = false;
      if (ApiClient.isSuccess(response) && response.data != null) {
        final dynamic raw = response.data;
        final list = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
        if (list is List) {
          serverOk = true;
          mapped = list.map((e) => MemberModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
        }
      }

      // 若当前分店未查到会员，仅在同一租户 (curTenantId) 内跨分店查询，严禁使用 tenantId=ALL 跨租户越权！
      if (mapped.isEmpty && (query == null || query.trim().isEmpty)) {
        try {
          final fallbackResp = await _client.dio.get('/member/search', queryParameters: {'tenantId': curTenantId});
          if (ApiClient.isSuccess(fallbackResp) && fallbackResp.data != null) {
            final dynamic raw = fallbackResp.data;
            final list = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
            if (list is List) {
              serverOk = true;
              mapped = list.map((e) => MemberModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
            }
          }
        } catch (_) {}
      }

      if (serverOk) {
        if (query == null || query.trim().isEmpty) {
          _localMembers.clear();
          _localMembers.addAll(mapped);
        }
        return mapped;
      }
    } catch (e) {
      print('MemberService getMembers from server: $e');
    }

    if (query != null && query.trim().isNotEmpty) {
      final q = query.trim().toLowerCase();
      return _localMembers.where((m) =>
        m.name.toLowerCase().contains(q) ||
        m.phone.contains(q) ||
        m.memberNo.toLowerCase().contains(q)
      ).toList();
    }
    return _localMembers;
  }

  /// 快速新会员建档
  Future<MemberModel> registerMember({
    required String name,
    required String phone,
    String gender = 'MALE',
    double initialBalance = 0.0,
    double initialGift = 0.0,
    String deductMode = 'PROPORTIONAL',
    String levelName = '普卡会员',
    String? storeId,
    String? tenantId,
  }) async {
    final savedTenantId = LocalStorage.getString('seahorse_tenant_id');
    final curTenantId = (tenantId != null && tenantId.isNotEmpty)
        ? tenantId
        : ((savedTenantId != null && savedTenantId.isNotEmpty) ? savedTenantId : 'T001');

    final savedStoreId = LocalStorage.getString('seahorse_store_id');
    final curStoreId = (storeId != null && storeId.isNotEmpty)
        ? storeId
        : ((savedStoreId != null && savedStoreId.isNotEmpty) ? savedStoreId : 'S001');

    final cmd = {
      'name': name,
      'phone': phone,
      'gender': gender,
      'birthday': '2000-01-01',
      'initialPrincipal': initialBalance,
      'initialGift': initialGift,
      'deductMode': deductMode,
      'level': levelName,
      'storeId': curStoreId,
      'tenantId': curTenantId,
    };

    try {
      final response = await _client.dio.post('/member/register', data: cmd);
      if (ApiClient.isSuccess(response) && response.data != null) {
        final dynamic raw = response.data;
        final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
        if (data is Map) {
          final created = MemberModel.fromJson(Map<String, dynamic>.from(data));
          await getMembers();
          return created;
        }
      }
      throw Exception(ApiClient.extractErrorMessage(response, fallback: '会员建档失败，请检查手机号是否已存在'));
    } catch (e) {
      print('MemberService registerMember API note: $e');
      rethrow;
    }
  }

  /// 会员卡充值
  Future<bool> recharge(int memberId, double amount, {double bonus = 0.0}) async {
    try {
      final response = await _client.dio.post('/member/recharge', data: {
        'memberId': memberId,
        'principalAmount': amount,
        'giftAmount': bonus,
      });
      if (ApiClient.isSuccess(response)) {
        await getMembers();
        return true;
      }
    } catch (e) {
      print('MemberService recharge API note: $e');
    }
    return false;
  }

  /// 次卡核销扣减（严格以服务端核销回执为准）
  Future<bool> deductTimesCard(int memberId, String cardNo) async {
    try {
      final response = await _client.dio.post('/member/time-card/deduct', data: {
        'memberId': memberId,
        'cardNo': cardNo,
        'count': 1,
      });
      if (!ApiClient.isSuccess(response)) {
        return false;
      }
      final memberIndex = _localMembers.indexWhere((m) => m.id == memberId);
      if (memberIndex != -1) {
        final member = _localMembers[memberIndex];
        final cardIndex = member.timesCards.indexWhere((c) => c.cardNo == cardNo);
        if (cardIndex != -1 && member.timesCards[cardIndex].remainingCount > 0) {
          member.timesCards[cardIndex].remainingCount -= 1;
        }
      }
      return true;
    } catch (e) {
      print('MemberService deductTimesCard API error: $e');
      return false;
    }
  }

  /// 修改会员档案资料（手机端与服务端保持一致）
  Future<bool> updateMember(int memberId, Map<String, dynamic> data) async {
    try {
      final response = await _client.dio.put('/member/$memberId', data: data);
      if (ApiClient.isSuccess(response)) {
        await getMembers();
        return true;
      }
    } catch (e) {
      print('MemberService updateMember API error: $e');
    }
    return false;
  }

  /// 获取会员在服务端的历史消费记录与履约流水
  Future<List<Map<String, dynamic>>> getMemberOrders(int memberId) async {
    try {
      final response = await _client.dio.get('/member/$memberId/orders');
      if (ApiClient.isSuccess(response) && response.data != null) {
        final dynamic raw = response.data;
        final list = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
        if (list is List) {
          return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      }
    } catch (e) {
      print('MemberService getMemberOrders API error: $e');
    }
    return [];
  }

  /// 调整会员积分
  Future<bool> adjustPoints(int memberId, int delta, String reason) async {
    try {
      final response = await _client.dio.post('/member/$memberId/adjust-points', data: {
        'pointsDelta': delta,
        'reason': reason,
      });
      if (ApiClient.isSuccess(response)) {
        await getMembers();
        return true;
      }
    } catch (e) {
      print('MemberService adjustPoints API error: $e');
    }
    return false;
  }
}
