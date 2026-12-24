import 'dart:async';
import 'dart:math';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/platform_info.dart';

/// Unified FWPT platform fleet telemetry reporter for Seahorse App.
class FwptTelemetryService {
  static const String _endpoint = 'https://fwpt.cn/api/v1/inquiry/device-ping';
  static const String _deviceIdKey = 'fwpt_device_id';
  static const String _optOutKey = 'fwpt_telemetry_optout';
  static const String _appVersion = PlatformInfoUtils.currentVersion;

  static Timer? _timer;
  static bool _started = false;

  static void start() {
    if (_started) return;
    _started = true;
    Future<void>.delayed(const Duration(seconds: 4), () {
      unawaited(ping());
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 30), (_) {
      unawaited(ping());
    });
  }

  static String _randomHex32() {
    final rng = Random.secure();
    final sb = StringBuffer();
    for (var i = 0; i < 16; i++) {
      sb.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  static Future<String> _getOrCreateDeviceId(SharedPreferences prefs) async {
    final existing = prefs.getString(_deviceIdKey) ?? '';
    if (RegExp(r'^[a-zA-Z0-9._:-]{8,64}$').hasMatch(existing)) {
      return existing;
    }
    final fresh = _randomHex32();
    await prefs.setString(_deviceIdKey, fresh);
    return fresh;
  }

  static String _detectOs() {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform.name) {
      case 'android':
        return 'android';
      case 'iOS':
        return 'ios';
      case 'ohos':
        return 'harmonyos';
      case 'windows':
        return 'windows';
      case 'macOS':
        return 'macos';
      case 'linux':
        return 'linux';
      default:
        return 'other';
    }
  }

  static String _detectChannel() {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform.name) {
      case 'android':
        return 'android-apk';
      case 'iOS':
        return 'ios';
      case 'ohos':
        return 'harmonyos-hap';
      case 'windows':
        return 'desktop-windows';
      case 'macOS':
        return 'desktop-macos';
      case 'linux':
        return 'desktop-linux';
      default:
        return 'mobile';
    }
  }

  static Future<void> ping() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_optOutKey) == true) return;
      final deviceId = await _getOrCreateDeviceId(prefs);
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
          headers: const {'Content-Type': 'application/json'},
        ),
      );
      await dio.post<void>(
        _endpoint,
        data: <String, dynamic>{
          'appKey': 'seahorse',
          'deviceId': deviceId,
          'appVersion': _appVersion,
          'os': _detectOs(),
          'channel': _detectChannel(),
        },
      );
    } catch (_) {
      // Fail-open
    }
  }
}
