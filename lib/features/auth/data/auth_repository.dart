import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../../../core/config/api_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/token_storage.dart';
import '../../../core/utils/app_clock.dart';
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

  String _hashCred(String role, String username, String password) {
    // FNV-1a 64-bit ganda untuk verifikasi kredensial offline di dalam SecureStorage
    final input = '$role\x00${username.trim().toLowerCase()}\x00$password';
    var h1 = 0xcbf29ce484222325;
    var h2 = 0x84222325cbf29ce4;
    for (final unit in input.codeUnits) {
      h1 ^= unit;
      h1 = (h1 * 0x100000001b3) & 0x7fffffffffffffff;
      h2 ^= (unit + 31);
      h2 = (h2 * 0x100000001b3) & 0x7fffffffffffffff;
    }
    return '${h1.toRadixString(16)}:${h2.toRadixString(16)}';
  }

  bool _isNetworkError(Object e) {
    if (e is DioException) {
      return e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          (e.type == DioExceptionType.unknown && e.response == null);
    }
    return false;
  }

  Future<AuthState> login({
    required String username,
    required String password,
    required UserRole role,
  }) async {
    final trimmedUser = username.trim();
    late final Response<Map<String, dynamic>> response;
    try {
      response = await clients.sismik.post<Map<String, dynamic>>(
        '/login',
        data: {
          'username': trimmedUser,
          'password': password,
          'role': role.apiValue,
        },
      );
    } catch (e) {
      if (_isNetworkError(e)) {
        final vault = await tokenStorage.readOfflineVault();
        if (vault != null) {
          final expectedHash = vault['cred_hash']?.toString();
          final actualHash = _hashCred(role.apiValue, trimmedUser, password);
          if (expectedHash == actualHash) {
            final sismikToken = vault['sismik_token']?.toString() ?? '';
            final rawProfile = vault['user'] as Map<String, dynamic>?;
            if (sismikToken.isNotEmpty && rawProfile != null) {
              final deltaToken = vault['delta_token']?.toString();
              final pustakaToken = vault['pustaka_token']?.toString();
              final periodik = vault['periodik'] as Map<String, dynamic>?;
              final pustakaMember =
                  vault['pustaka_member'] as Map<String, dynamic>?;
              final offsetMs =
                  (vault['delta_time_offset_ms'] as num?)?.toInt() ?? 0;

              await tokenStorage.saveToken(BackendService.sismik, sismikToken);
              if (deltaToken != null && deltaToken.isNotEmpty) {
                await tokenStorage.saveToken(BackendService.delta, deltaToken);
              }
              if (pustakaToken != null && pustakaToken.isNotEmpty) {
                await tokenStorage.saveToken(
                    BackendService.pustaka, pustakaToken);
              }
              await tokenStorage.saveUserProfile(rawProfile);
              await tokenStorage.savePeriodik(periodik);
              await tokenStorage.savePustakaMember(pustakaMember);
              await tokenStorage.saveDeltaTimeOffsetMs(offsetMs);

              return AuthState(
                initialized: true,
                user: UserProfile.fromJson(rawProfile),
                periodik: periodik,
                pustakaMember: pustakaMember,
                sismikConnected: true,
                deltaConnected: deltaToken != null && deltaToken.isNotEmpty,
                pustakaConnected:
                    pustakaToken != null && pustakaToken.isNotEmpty,
                deltaTimeOffsetMs: offsetMs,
              );
            }
          }
          throw Exception(
            'Perangkat sedang offline. Username, role, atau password tidak cocok dengan akun yang tersimpan.',
          );
        }
        throw Exception(
          'Tidak ada koneksi internet dan belum ada riwayat login offline di perangkat ini.',
        );
      }
      rethrow;
    }

    final data = response.data ?? const <String, dynamic>{};
    final sismikToken = data['token']?.toString();
    final rawUser = data['user'] as Map<String, dynamic>?;
    if (sismikToken == null || sismikToken.isEmpty || rawUser == null) {
      throw Exception('Respons login SISMIK tidak valid.');
    }

    var user = UserProfile.fromJson(rawUser);
    final sekolah = data['sekolah'] as Map<String, dynamic>?;
    if (sekolah != null) {
      user = user.copyWith(
        sekolahNama: sekolah['nama_sekolah']?.toString() ?? user.sekolahNama,
        sekolahLogoUrl: sekolah['logo_url']?.toString() ?? user.sekolahLogoUrl,
      );
    }
    final periodik = data['periodik'] as Map<String, dynamic>?;
    AppClock.syncFromPayload(data['effective_time']);

    await tokenStorage.saveToken(BackendService.sismik, sismikToken);
    await tokenStorage.saveUserProfile(user.toJson());
    await tokenStorage.savePeriodik(periodik);

    final bridgeResult = await exchangeSsoBridges();
    final deltaToken = await tokenStorage.readToken(BackendService.delta);
    final pustakaToken = await tokenStorage.readToken(BackendService.pustaka);

    await tokenStorage.saveOfflineVault({
      'cred_hash': _hashCred(role.apiValue, trimmedUser, password),
      'sismik_token': sismikToken,
      if (deltaToken != null) 'delta_token': deltaToken,
      if (pustakaToken != null) 'pustaka_token': pustakaToken,
      'user': user.toJson(),
      if (periodik != null) 'periodik': periodik,
      if (bridgeResult.pustakaMember != null)
        'pustaka_member': bridgeResult.pustakaMember,
      'delta_time_offset_ms': bridgeResult.deltaTimeOffsetMs,
    });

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

  Future<({UserProfile user, Map<String, dynamic>? periodik})?>
      refreshUserProfile(UserProfile current) async {
    try {
      final resp = await clients.sismik.get<Map<String, dynamic>>('/me');
      final data = resp.data;
      if (data == null || data.isEmpty) return null;
      final sekolah = data['sekolah'] as Map<String, dynamic>?;
      final parsed = UserProfile.fromJson({
        ...current.toJson(),
        ...data,
        if (sekolah != null && sekolah['nama_sekolah'] != null)
          'sekolah_nama': sekolah['nama_sekolah'],
        if (sekolah != null && sekolah['logo_url'] != null)
          'sekolah_logo_url': sekolah['logo_url'],
      });
      final periodik = data['periodik'] as Map<String, dynamic>?;
    AppClock.syncFromPayload(data['effective_time']);
      await tokenStorage.saveUserProfile(parsed.toJson());
      if (periodik != null) {
        await tokenStorage.savePeriodik(periodik);
      }
      return (user: parsed, periodik: periodik);
    } catch (_) {
      return null;
    }
  }

  Future<UserProfile> uploadProfilePhoto({
    required UserProfile current,
    required Uint8List bytes,
    required String filename,
  }) async {
    final endpoint = switch (current.role) {
      UserRole.siswa => '/siswa/profil/upload-foto',
      UserRole.guruBk => '/guru-bk/profil/upload-foto',
      UserRole.guru => '/guru/profil/upload-foto',
    };
    final formData = FormData.fromMap({
      'foto': MultipartFile.fromBytes(bytes, filename: filename),
    });
    final resp = await clients.sismik.post<Map<String, dynamic>>(
      endpoint,
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
    );
    final data = resp.data ?? const <String, dynamic>{};
    if (data['success'] == false) {
      throw Exception(data['message']?.toString() ?? 'Gagal mengunggah foto.');
    }
    final newFoto = data['foto']?.toString();
    final newFotoUrl = data['foto_url']?.toString();
    final updated = current.copyWith(
      foto: newFoto ?? current.foto,
      fotoUrl: newFotoUrl ??
          (newFoto != null
              ? current.copyWith(foto: newFoto).resolvedFotoUrl
              : current.fotoUrl),
    );
    await tokenStorage.saveUserProfile(updated.toJson());
    return updated;
  }

  Future<void> logout() async {
    // Hapus sesi aktif lokal namun pertahankan brankas login offline & token
    // agar jika user login kembali secara offline lalu kembali online,
    // antrean sinkronisasi tetap dapat terkirim.
    await tokenStorage.clearSession();
    AppClock.reset();
  }
}
