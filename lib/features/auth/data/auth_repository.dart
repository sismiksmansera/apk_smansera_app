import '../../../core/config/api_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/token_storage.dart';
import '../domain/auth_state.dart';

class AuthRepository {
  AuthRepository({
    required this.clients,
    required this.tokenStorage,
  });

  final ApiClientBundle clients;
  final TokenStorage tokenStorage;

  Future<AuthState> restoreSession() async {
    final sismikToken = await tokenStorage.readToken(BackendService.sismik);
    final profileMap = await tokenStorage.readUserProfile();
    if (sismikToken == null || sismikToken.isEmpty || profileMap == null) {
      return const AuthState(initialized: true);
    }

    final deltaToken = await tokenStorage.readToken(BackendService.delta);
    final pustakaToken = await tokenStorage.readToken(BackendService.pustaka);
    final periodik = await tokenStorage.readPeriodik();
    final pustakaMember = await tokenStorage.readPustakaMember();
    final offsetMs = await tokenStorage.readDeltaTimeOffsetMs();

    return AuthState(
      initialized: true,
      user: UserProfile.fromJson(profileMap),
      periodik: periodik,
      pustakaMember: pustakaMember,
      sismikConnected: true,
      deltaConnected: deltaToken != null && deltaToken.isNotEmpty,
      pustakaConnected: pustakaToken != null && pustakaToken.isNotEmpty,
      deltaTimeOffsetMs: offsetMs,
    );
  }

  Future<AuthState> login({
    required String username,
    required String password,
    required UserRole role,
  }) async {
    final response = await clients.sismik.post<Map<String, dynamic>>(
      '/login',
      data: {
        'username': username.trim(),
        'password': password,
        'role': role.apiValue,
      },
    );

    final data = response.data ?? const <String, dynamic>{};
    final sismikToken = data['token']?.toString();
    final rawUser = data['user'] as Map<String, dynamic>?;
    if (sismikToken == null || sismikToken.isEmpty || rawUser == null) {
      throw Exception('Respons login SISMIK tidak valid.');
    }

    final user = UserProfile.fromJson(rawUser);
    final periodik = data['periodik'] as Map<String, dynamic>?;

    await tokenStorage.saveToken(BackendService.sismik, sismikToken);
    await tokenStorage.saveUserProfile(user.toJson());
    await tokenStorage.savePeriodik(periodik);

    final bridgeResult = await exchangeSsoBridges();

    return AuthState(
      initialized: true,
      user: user,
      periodik: periodik,
      pustakaMember: bridgeResult.pustakaMember,
      sismikConnected: true,
      deltaConnected: bridgeResult.deltaConnected,
      pustakaConnected: bridgeResult.pustakaConnected,
      deltaTimeOffsetMs: bridgeResult.deltaTimeOffsetMs,
    );
  }

  Future<({
    bool deltaConnected,
    bool pustakaConnected,
    Map<String, dynamic>? pustakaMember,
    int deltaTimeOffsetMs,
  })> exchangeSsoBridges() async {
    bool deltaConnected = false;
    bool pustakaConnected = false;
    Map<String, dynamic>? pustakaMember = await tokenStorage.readPustakaMember();
    int offsetMs = await tokenStorage.readDeltaTimeOffsetMs();

    try {
      final bridgeResp = await clients.sismik.post<Map<String, dynamic>>('/sso/bridge-payload');
      final bridge = bridgeResp.data ?? const <String, dynamic>{};

      final deltaPayload = bridge['delta'] as Map<String, dynamic>?;
      if (deltaPayload != null) {
        try {
          final deltaResp = await clients.delta.post<Map<String, dynamic>>(
            '/auth/sso',
            data: deltaPayload,
          );
          final jwt = deltaResp.data?['access_token']?.toString();
          if (jwt != null && jwt.isNotEmpty) {
            await tokenStorage.saveToken(BackendService.delta, jwt);
            deltaConnected = true;
            offsetMs = await syncDeltaServerTimeOffset();
          }
        } catch (_) {
          // Biarkan deltaConnected = false agar bisa di-retry otomatis saat online
        }
      }

      final pustakaPayload = bridge['pustaka'] as Map<String, dynamic>?;
      if (pustakaPayload != null) {
        try {
          final pustakaResp = await clients.pustaka.post<Map<String, dynamic>>(
            '/auth/sso',
            data: pustakaPayload,
          );
          final pToken = pustakaResp.data?['token']?.toString();
          if (pToken != null && pToken.isNotEmpty) {
            await tokenStorage.saveToken(BackendService.pustaka, pToken);
            pustakaMember = pustakaResp.data;
            await tokenStorage.savePustakaMember(pustakaMember);
            pustakaConnected = true;
          }
        } catch (_) {
          // Biarkan pustakaConnected = false agar bisa di-retry otomatis
        }
      }
    } catch (_) {
      // Bridge gagal jika offline atau sementara tidak terjangkau
    }

    return (
      deltaConnected: deltaConnected,
      pustakaConnected: pustakaConnected,
      pustakaMember: pustakaMember,
      deltaTimeOffsetMs: offsetMs,
    );
  }

  Future<int> syncDeltaServerTimeOffset() async {
    try {
      final localBefore = DateTime.now().millisecondsSinceEpoch;
      final resp = await clients.delta.get<Map<String, dynamic>>('/server-time');
      final localAfter = DateTime.now().millisecondsSinceEpoch;
      final serverMs = (resp.data?['server_time_ms'] as num?)?.toInt();
      if (serverMs != null) {
        final localMid = ((localBefore + localAfter) / 2).round();
        final offset = serverMs - localMid;
        await tokenStorage.saveDeltaTimeOffsetMs(offset);
        return offset;
      }
    } catch (_) {
      // Abaikan jika gagal
    }
    return tokenStorage.readDeltaTimeOffsetMs();
  }

  Future<void> logout() async {
    try {
      await clients.sismik.post('/logout');
    } catch (_) {}
    try {
      await clients.pustaka.post('/auth/logout');
    } catch (_) {}
    await tokenStorage.clearAll();
  }
}
