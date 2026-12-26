import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/api_config.dart';

class TokenStorage {
  TokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  static const _kSismikToken = 'sismik_token';
  static const _kDeltaToken = 'delta_token';
  static const _kPustakaToken = 'pustaka_token';
  static const _kUserProfile = 'user_profile_json';
  static const _kPeriodik = 'periodik_json';
  static const _kPustakaMember = 'pustaka_member_json';
  static const _kDeltaTimeOffset = 'delta_time_offset_ms';
  static const _kOfflineVault = 'offline_auth_vault_json';

  Future<void> saveToken(BackendService service, String token) async {
    await _storage.write(key: _keyFor(service), value: token);
  }

  Future<String?> readToken(BackendService service) async {
    return _storage.read(key: _keyFor(service));
  }

  Future<void> deleteToken(BackendService service) async {
    await _storage.delete(key: _keyFor(service));
  }

  Future<void> saveUserProfile(Map<String, dynamic> profile) async {
    await _storage.write(key: _kUserProfile, value: jsonEncode(profile));
  }

  Future<Map<String, dynamic>?> readUserProfile() async {
    final raw = await _storage.read(key: _kUserProfile);
    if (raw == null || raw.isEmpty) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> savePeriodik(Map<String, dynamic>? periodik) async {
    if (periodik == null) {
      await _storage.delete(key: _kPeriodik);
    } else {
      await _storage.write(key: _kPeriodik, value: jsonEncode(periodik));
    }
  }

  Future<Map<String, dynamic>?> readPeriodik() async {
    final raw = await _storage.read(key: _kPeriodik);
    if (raw == null || raw.isEmpty) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> savePustakaMember(Map<String, dynamic>? member) async {
    if (member == null) {
      await _storage.delete(key: _kPustakaMember);
    } else {
      await _storage.write(key: _kPustakaMember, value: jsonEncode(member));
    }
  }

  Future<Map<String, dynamic>?> readPustakaMember() async {
    final raw = await _storage.read(key: _kPustakaMember);
    if (raw == null || raw.isEmpty) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> saveDeltaTimeOffsetMs(int offsetMs) async {
    await _storage.write(key: _kDeltaTimeOffset, value: offsetMs.toString());
  }

  Future<int> readDeltaTimeOffsetMs() async {
    final raw = await _storage.read(key: _kDeltaTimeOffset);
    return int.tryParse(raw ?? '') ?? 0;
  }

  Future<void> saveOfflineVault(Map<String, dynamic> vault) async {
    await _storage.write(key: _kOfflineVault, value: jsonEncode(vault));
  }

  Future<Map<String, dynamic>?> readOfflineVault() async {
    final raw = await _storage.read(key: _kOfflineVault);
    if (raw == null || raw.isEmpty) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  /// Menghapus sesi aktif saat logout sambil tetap mempertahankan brankas
  /// kredensial offline agar user yang sama dapat login kembali saat offline.
  Future<void> clearSession() async {
    await _storage.delete(key: _kSismikToken);
    await _storage.delete(key: _kDeltaToken);
    await _storage.delete(key: _kPustakaToken);
    await _storage.delete(key: _kUserProfile);
    await _storage.delete(key: _kPeriodik);
    await _storage.delete(key: _kPustakaMember);
    await _storage.delete(key: _kDeltaTimeOffset);
  }

  Future<void> clearAll() async {
    await _storage.deleteAll();
  }

  String _keyFor(BackendService service) {
    switch (service) {
      case BackendService.sismik:
        return _kSismikToken;
      case BackendService.delta:
        return _kDeltaToken;
      case BackendService.pustaka:
        return _kPustakaToken;
    }
  }
}
