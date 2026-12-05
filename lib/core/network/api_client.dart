import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import 'auth_interceptor.dart';
import '../update/app_update.dart';

class ApiClient {
  static final Dio _dio = _create();
  static Dio get dio => _dio;

  static Dio _create() {
    final dio = Dio(BaseOptions(
      baseUrl: ApiConstants.baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {'Content-Type': 'application/json'},
    ));
    // 모든 요청에 이 앱 버전을 붙임 (X-App-Version, 2026-12-05)
    // 지금 서버는 읽지 않음 → 나중에 예전 앱 요청을 서버에서 거절할 때 사용 (app_update.dart 주석)
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      final v = AppUpdate.version;
      if (v != null) options.headers['X-App-Version'] = v;
      handler.next(options);
    }));
    dio.interceptors.add(AuthInterceptor(dio));
    return dio;
  }
}
