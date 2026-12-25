import '../core/network/api_client.dart';
import '../models/leave_model.dart';
import '../core/storage/local_storage.dart';

class LeaveService {
  final ApiClient _client = ApiClient();

  static final List<LeaveApplicationModel> _localCache = [];

  static void clearLocalCache() {
    _localCache.clear();
  }

  /// 查询员工请假单据列表
  Future<List<LeaveApplicationModel>> getLeaveList({String? status, String? keyword}) async {
    try {
      final response = await _client.dio.get(
        '/leave/list',
        queryParameters: {
          if (status != null && status != 'ALL') 'status': status,
          if (keyword != null && keyword.isNotEmpty) 'keyword': keyword,
          'tenantId': LocalStorage.getString('seahorse_tenant_id') ?? '',
        },
      );

      if (ApiClient.isSuccess(response) && response.data != null) {
        final dynamic raw = response.data;
        final listData = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
        if (listData is List) {
          final fetched = listData
              .map((item) => LeaveApplicationModel.fromJson(Map<String, dynamic>.from(item as Map)))
              .toList();
          if ((status == null || status == 'ALL') && (keyword == null || keyword.isEmpty)) {
            _localCache
              ..clear()
              ..addAll(fetched);
          }
          return fetched;
        }
      }
    } catch (e) {
      print('LeaveService getLeaveList API error: $e');
    }

    return _localCache.where((item) {
      if (status != null && status != 'ALL' && item.status.toUpperCase() != status.toUpperCase()) {
        return false;
      }
      if (keyword != null && keyword.isNotEmpty) {
        final k = keyword.toLowerCase();
        return item.staffName.toLowerCase().contains(k) ||
            item.reason.toLowerCase().contains(k) ||
            item.postName.toLowerCase().contains(k);
      }
      return true;
    }).toList();
  }

  /// 员工发起请假申请（严格以服务端持久化成功为准，杜绝离线伪造成功）
  Future<LeaveApplicationModel> applyLeave({
    required int staffId,
    required String staffName,
    required String phone,
    required String postName,
    required String department,
    required String leaveType,
    required String startTime,
    required String endTime,
    required double totalHours,
    required double totalDays,
    required String reason,
  }) async {
    final response = await _client.dio.post(
      '/leave/apply',
      data: {
        'staffId': staffId,
        'staffName': staffName,
        'phone': phone,
        'postName': postName,
        'department': department,
        'leaveType': leaveType,
        'startTime': startTime,
        'endTime': endTime,
        'totalHours': totalHours,
        'totalDays': totalDays,
        'reason': reason,
      },
    );

    if (!ApiClient.isSuccess(response) || response.data == null) {
      throw Exception(ApiClient.extractErrorMessage(response, fallback: '提交请假申请失败，请稍后重试'));
    }
    final dynamic raw = response.data;
    final map = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
    if (map is Map) {
      final created = LeaveApplicationModel.fromJson(Map<String, dynamic>.from(map));
      _updateLocalItem(created);
      return created;
    }
    throw Exception('提交请假申请失败：服务端返回格式异常');
  }

  /// 员工撤回/撤销请假申请
  Future<LeaveApplicationModel> revokeLeave({
    required String leaveId,
    required String staffName,
    String? reason,
  }) async {
    final response = await _client.dio.post(
      '/leave/revoke',
      data: {
        'leaveId': leaveId,
        'reason': reason ?? '员工主动撤回',
        'operator': staffName,
      },
    );

    if (!ApiClient.isSuccess(response) || response.data == null) {
      throw Exception(ApiClient.extractErrorMessage(response, fallback: '撤回请假申请失败'));
    }
    final dynamic raw = response.data;
    final map = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
    if (map is Map) {
      final updated = LeaveApplicationModel.fromJson(Map<String, dynamic>.from(map));
      _updateLocalItem(updated);
      return updated;
    }
    throw Exception('撤回请假申请失败：服务端返回格式异常');
  }

  /// 员工编辑重新提交请假申请
  Future<LeaveApplicationModel> updateLeave({
    required String leaveId,
    required String leaveType,
    required String startTime,
    required String endTime,
    required double totalHours,
    required double totalDays,
    required String reason,
  }) async {
    final response = await _client.dio.post(
      '/leave/update',
      data: {
        'leaveId': leaveId,
        'leaveType': leaveType,
        'startTime': startTime,
        'endTime': endTime,
        'totalHours': totalHours,
        'totalDays': totalDays,
        'reason': reason,
      },
    );

    if (!ApiClient.isSuccess(response) || response.data == null) {
      throw Exception(ApiClient.extractErrorMessage(response, fallback: '更新请假申请失败'));
    }
    final dynamic raw = response.data;
    final map = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
    if (map is Map) {
      final updated = LeaveApplicationModel.fromJson(Map<String, dynamic>.from(map));
      _updateLocalItem(updated);
      return updated;
    }
    throw Exception('更新请假申请失败：服务端返回格式异常');
  }

  /// 主管/店长审批请假
  Future<LeaveApplicationModel> auditLeave({
    required String leaveId,
    required String action, // APPROVE | REJECT
    required String approver,
    String? auditNotes,
  }) async {
    final response = await _client.dio.post(
      '/leave/audit',
      data: {
        'leaveId': leaveId,
        'action': action,
        'approver': approver,
        'auditNotes': auditNotes ?? (action == 'APPROVE' ? '同意请假' : '驳回申请'),
      },
    );

    if (!ApiClient.isSuccess(response) || response.data == null) {
      throw Exception(ApiClient.extractErrorMessage(response, fallback: '审批操作失败，请稍后重试'));
    }
    final dynamic raw = response.data;
    final map = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
    if (map is Map) {
      final updated = LeaveApplicationModel.fromJson(Map<String, dynamic>.from(map));
      _updateLocalItem(updated);
      return updated;
    }
    throw Exception('审批操作失败：服务端返回格式异常');
  }

  void _updateLocalItem(LeaveApplicationModel item) {
    final i = _localCache.indexWhere((l) => l.id == item.id);
    if (i != -1) {
      _localCache[i] = item;
    } else {
      _localCache.insert(0, item);
    }
  }
}
