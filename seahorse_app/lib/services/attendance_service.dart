import '../core/storage/local_storage.dart';
import '../core/network/api_client.dart';
import '../models/attendance_model.dart';

class AttendanceService {
  final ApiClient _client = ApiClient();
  AttendanceRecordModel? _todayRecord;
  AttendanceRecordModel? get todayRecord => _todayRecord;

  /// 发起移动端定位打卡（严格以服务端入库回执为准，杜绝离线伪造打卡成功）
  Future<AttendanceRecordModel?> submitCheckIn({
    required String staffName,
    required String phone,
    required String postName,
    required String type, // CHECK_IN | CHECK_OUT | FIELD_WORK
    required double latitude,
    required double longitude,
    required String locationName,
    required double distanceMeters,
    String? notes,
  }) async {
    final response = await _client.dio.post('/attendance/check-in', data: {
      'staffName': staffName,
      'phone': phone,
      'postName': postName,
      'type': type,
      'latitude': latitude,
      'longitude': longitude,
      'locationName': locationName,
      'distanceMeters': distanceMeters,
      'notes': notes,
    });

    if (!ApiClient.isSuccess(response) || response.data == null) {
      throw Exception(ApiClient.extractErrorMessage(response, fallback: '打卡提交失败，请检查网络后重试'));
    }

    final dynamic raw = response.data;
    final map = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
    if (map is Map) {
      final record = AttendanceRecordModel.fromJson(Map<String, dynamic>.from(map));
      _todayRecord = record;
      return record;
    }
    throw Exception('打卡服务返回数据格式异常，请稍后重试');
  }

  /// 获取当前员工今日打卡状态
  Future<AttendanceRecordModel?> getMyTodayRecord({required String phone, required String staffName}) async {
    try {
      final response = await _client.dio.get('/attendance/my-today', queryParameters: {
        'phone': phone,
        'staffName': staffName,
      });
      if (ApiClient.isSuccess(response) && response.data != null) {
        final dynamic raw = response.data;
        final map = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
        if (map is Map) {
          final record = AttendanceRecordModel.fromJson(Map<String, dynamic>.from(map));
          _todayRecord = record;
          return record;
        }
      }
    } catch (e) {
      print('AttendanceService getMyTodayRecord error: $e');
    }
    return _todayRecord;
  }

  /// 查询全员考勤流水
  Future<List<AttendanceRecordModel>> getAllRecords({String? storeId}) async {
    try {
      final curStoreId = storeId ?? LocalStorage.getString('seahorse_store_id') ?? 'S001';
      final response = await _client.dio.get('/attendance/records', queryParameters: {
        'storeId': curStoreId,
      });
      if (ApiClient.isSuccess(response) && response.data != null) {
        final dynamic raw = response.data;
        final list = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
        if (list is List) {
          return list.map((e) => AttendanceRecordModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
        }
      }
    } catch (e) {
      print('AttendanceService getAllRecords error: $e');
    }
    return [];
  }
}
