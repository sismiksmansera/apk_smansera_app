import 'package:dio/dio.dart';
import '../config/api_config.dart';
import 'token_storage.dart';

class ApiClientBundle {
  ApiClientBundle(this.tokenStorage)
      : sismik = _createDio(BackendService.sismik, tokenStorage),
        delta = _createDio(BackendService.delta, tokenStorage),
        pustaka = _createDio(BackendService.pustaka, tokenStorage);

  final TokenStorage tokenStorage;
  final Dio sismik;
  final Dio delta;
  final Dio pustaka;

  Dio clientFor(BackendService service) {
    switch (service) {
      case BackendService.sismik:
        return sismik;
      case BackendService.delta:
        return delta;
      case BackendService.pustaka:
        return pustaka;
    }
  }

  static Dio _createDio(BackendService service, TokenStorage storage) {
    final dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrlFor(service),
        connectTimeout: ApiConfig.connectTimeout,
        receiveTimeout: ApiConfig.receiveTimeout,
        headers: const {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await storage.readToken(service);
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
      ),
    );

    return dio;
  }

  static String extractErrorMessage(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map<String, dynamic>) {
        final msg = data['message'] ?? data['error'];
        if (msg is String && msg.isNotEmpty) return msg;
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.receiveTimeout) {
        return 'Koneksi ke server terputus atau tidak stabil.';
      }
      return error.message ?? 'Terjadi kesalahan jaringan.';
    }
    return error.toString();
  }
}
