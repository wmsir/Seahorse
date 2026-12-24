import 'dart:async';
import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../storage/local_storage.dart';
import '../utils/platform_info.dart';

class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;

  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  static void Function(String message)? onUnauthorized;

  late Dio dio;
  static const String defaultServerUrl = 'https://fwpt.cn/api';
  static const String fallbackServerUrl = 'https://fwpt.cn/seahorse/api';
  String baseUrl = defaultServerUrl;
  bool _isHandlingUnauthorized = false;

  static String resolveFriendlyError(DioException e) {
    final data = e.response?.data;
    if (data is Map && data['message'] != null && data['message'].toString().trim().isNotEmpty) {
      return data['message'].toString().trim();
    }
    final status = e.response?.statusCode;
    if (status == 401) return '登录状态已过期，请重新登录';
    if (status == 403) return '当前账号无权执行该操作';
    if (status == 404) return '请求的业务数据或服务接口不存在';
    if (status == 408) return '服务响应超时，请稍后重试';
    if (status == 429) return '操作过于频繁，请稍后再试';
    if (status != null && status >= 500) return '服务暂时繁忙或不可用，请稍后重试';

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return '网络连接超时，请检查网络状况后重试';
      case DioExceptionType.connectionError:
        return '无法连接至服务器，请检查网络连接或服务地址配置';
      case DioExceptionType.badCertificate:
        return '安全证书校验失败，请检查网络环境';
      case DioExceptionType.cancel:
        return '请求已取消';
      case DioExceptionType.badResponse:
        return '服务响应异常，请稍后重试';
      default:
        return '网络连接异常，请稍后重试';
    }
  }

  void _triggerUnauthorizedOnce(String message) {
    if (_isHandlingUnauthorized) return;
    _isHandlingUnauthorized = true;
    LocalStorage.remove('seahorse_token');
    try {
      onUnauthorized?.call(message);
    } catch (_) {}
    Timer(const Duration(seconds: 2), () {
      _isHandlingUnauthorized = false;
    });
  }

  ApiClient._internal() {
    final savedUrl = LocalStorage.getString('seahorse_server_url');
    if (savedUrl != null && savedUrl.trim().isNotEmpty) {
      var normalized = savedUrl.trim();
      while (normalized.endsWith('/')) {
        normalized = normalized.substring(0, normalized.length - 1);
      }
      baseUrl = normalized;
    }

    dio = Dio(BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 12),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ));

    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        final token = LocalStorage.getString('seahorse_token');
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        final storeId = LocalStorage.getString('seahorse_store_id');
        options.headers['X-Store-Id'] = (storeId != null && storeId.isNotEmpty) ? storeId : 'S001';
        final tenantId = LocalStorage.getString('seahorse_tenant_id');
        options.headers['X-Tenant-Id'] = (tenantId != null && tenantId.isNotEmpty) ? tenantId : 'T001';

        // 真实移动终端设备与系统标识注入 (HTTP 请求头必须严格使用 ASCII 字符，避免 FormatException)
        final String platformName = Platform.isAndroid ? 'Android' : (Platform.isIOS ? 'iOS' : 'MobileApp');
        final String deviceDesc = Platform.isAndroid ? 'Android-App' : (Platform.isIOS ? 'iOS-App' : 'MobileApp');
        options.headers['X-Client-Platform'] = platformName;
        options.headers['X-Device-Type'] = deviceDesc;
        options.headers['User-Agent'] = 'SeahorseApp/${PlatformInfoUtils.currentVersion} ($platformName)';

        return handler.next(options);
      },
      onResponse: (response, handler) {
        final data = response.data;
        if (data is Map && data['code'] == 401) {
          final msg = data['message']?.toString().trim();
          _triggerUnauthorizedOnce((msg != null && msg.isNotEmpty) ? msg : '登录状态已过期，请重新登录');
        }
        return handler.next(response);
      },
      onError: (DioException e, handler) {
        final friendlyMessage = resolveFriendlyError(e);
        if (e.response?.statusCode == 401) {
          _triggerUnauthorizedOnce(friendlyMessage);
        }
        final wrapped = e.copyWith(message: friendlyMessage);
        return handler.next(wrapped);
      },
    ));
  }

  void updateBaseUrl(String newUrl) {
    var url = newUrl.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    baseUrl = url;
    dio.options.baseUrl = url;
  }
}
