import 'package:dio/dio.dart';
import '../config/api_config.dart';
import 'token_storage.dart';

class ApiClientBundle {
  ApiClientBundle(this.tokenStorage) {
    sismik = _createDio(BackendService.sismik, tokenStorage);
    delta = _createDio(BackendService.delta, tokenStorage);
    pustaka = _createDio(BackendService.pustaka, tokenStorage);
  }

  final TokenStorage tokenStorage;
  late final Dio sismik;
  late final Dio delta;
  late final Dio pustaka;
  Future<bool>? _refreshingSso;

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

  Dio _createDio(BackendService service, TokenStorage storage) {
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
        onError: (err, handler) async {
          final status = err.response?.statusCode;
          final isBridgeable =
              service == BackendService.delta || service == BackendService.pustaka;
          final alreadyRetried = err.requestOptions.extra['_retried_sso'] == true;
          final isAuthEndpoint = err.requestOptions.path.contains('/auth/');

          if (status == 401 &&
              isBridgeable &&
              !alreadyRetried &&
              !isAuthEndpoint) {
            final ok = await _refreshBridgeToken(service);
            if (ok) {
              final newToken = await storage.readToken(service);
              if (newToken != null && newToken.isNotEmpty) {
                err.requestOptions.extra['_retried_sso'] = true;
                err.requestOptions.headers['Authorization'] = 'Bearer $newToken';
                try {
                  final retryResp = await dio.fetch<dynamic>(err.requestOptions);
                  return handler.resolve(retryResp);
                } catch (_) {
                  // Lanjutkan ke handler error standar bila retry tetap gagal.
                }
              }
            }
          }
          handler.next(err);
        },
      ),
    );

    return dio;
  }

  Future<bool> _refreshBridgeToken(BackendService target) {
    _refreshingSso ??= _doRefreshBridgeToken().whenComplete(() {
      _refreshingSso = null;
    });
    return _refreshingSso!;
  }

  Future<bool> _doRefreshBridgeToken() async {
    try {
      final bridgeResp =
          await sismik.post<Map<String, dynamic>>('/sso/bridge-payload');
      final bridge = bridgeResp.data ?? const <String, dynamic>{};
      bool anyUpdated = false;

      final deltaPayload = bridge['delta'];
      if (deltaPayload is Map<String, dynamic>) {
        try {
          final resp = await delta.post<Map<String, dynamic>>(
            '/auth/sso',
            data: deltaPayload,
          );
          final jwt = resp.data?['access_token']?.toString();
          if (jwt != null && jwt.isNotEmpty) {
            await tokenStorage.saveToken(BackendService.delta, jwt);
            anyUpdated = true;
          }
        } catch (_) {}
      }

      final pustakaPayload = bridge['pustaka'];
      if (pustakaPayload is Map<String, dynamic>) {
        try {
          final resp = await pustaka.post<Map<String, dynamic>>(
            '/auth/sso',
            data: pustakaPayload,
          );
          final tok = resp.data?['token']?.toString();
          if (tok != null && tok.isNotEmpty) {
            await tokenStorage.saveToken(BackendService.pustaka, tok);
            anyUpdated = true;
          }
        } catch (_) {}
      }

      return anyUpdated;
    } catch (_) {
      return false;
    }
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
