import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/token_storage.dart';
import '../../../core/sync/sholat_offline_service.dart';
import '../../../core/sync/sync_engine.dart';
import '../../../core/sync/teacher_bootstrap_service.dart';
import '../data/auth_repository.dart';
import '../domain/auth_state.dart';

final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return TokenStorage();
});

final apiClientsProvider = Provider<ApiClientBundle>((ref) {
  final storage = ref.watch(tokenStorageProvider);
  return ApiClientBundle(storage);
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    clients: ref.watch(apiClientsProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._repo, this._ref) : super(const AuthState()) {
    restore();
  }

  final AuthRepository _repo;
  final Ref _ref;

  void _triggerGuruBootstrap({bool force = false}) {
    final u = state.user;
    if (u == null) return;
    if (u.role == UserRole.guru) {
      _ref.read(teacherBootstrapProvider.notifier).syncIfNeeded(force: force);
    } else if (u.role == UserRole.siswa && u.isMuslim == true) {
      _ref.read(sholatOfflineServiceProvider).syncSiswaKartu(force: force);
    }
    if (u.isPetugasSholat == true) {
      _ref
          .read(sholatOfflineServiceProvider)
          .syncPetugasBootstrap(force: force);
    }
  }

  Future<void> restore() async {
    final restored = await _repo.restoreSession();
    state = restored;
    if (restored.isAuthenticated) {
      _triggerGuruBootstrap();
      await refreshUserProfile();
    }
  }

  Future<void> refreshUserProfile() async {
    final cur = state.user;
    if (cur == null) return;
    final refreshed = await _repo.refreshUserProfile(cur);
    if (refreshed != null) {
      state = state.copyWith(
        user: refreshed.user,
        periodik: refreshed.periodik ?? state.periodik,
      );
      _triggerGuruBootstrap();
    }
  }

  Future<UserProfile> uploadProfilePhoto({
    required Uint8List bytes,
    required String filename,
  }) async {
    final cur = state.user;
    if (cur == null) {
      throw Exception('Sesi pengguna tidak ditemukan.');
    }
    final updated = await _repo.uploadProfilePhoto(
      current: cur,
      bytes: bytes,
      filename: filename,
    );
    state = state.copyWith(user: updated);
    return updated;
  }

  Future<bool> login({
    required String username,
    required String password,
    required UserRole role,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final prevVault = await _ref.read(tokenStorageProvider).readOfflineVault();
      final prevUser = prevVault?['user'];
      final prevRole = prevUser is Map ? prevUser['role']?.toString() : null;
      final prevId = prevUser is Map ? prevUser['id']?.toString() : null;

      final loggedIn = await _repo.login(
        username: username,
        password: password,
        role: role,
      );
      final nextUser = loggedIn.user;
      if (prevRole != null &&
          prevId != null &&
          nextUser != null &&
          (prevRole != nextUser.role.apiValue ||
              prevId != nextUser.id.toString())) {
        await _ref.read(appDatabaseProvider).clearAllUserData();
      }
      state = loggedIn;
      _triggerGuruBootstrap(force: true);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiClientBundle.extractErrorMessage(e),
      );
      return false;
    }
  }

  Future<void> refreshSsoBridges() async {
    if (!state.isAuthenticated) return;
    final res = await _repo.exchangeSsoBridges();
    state = state.copyWith(
      deltaConnected: res.deltaConnected || state.deltaConnected,
      pustakaConnected: res.pustakaConnected || state.pustakaConnected,
      pustakaMember: res.pustakaMember ?? state.pustakaMember,
      deltaTimeOffsetMs: res.deltaTimeOffsetMs,
    );
  }

  Future<void> logout() async {
    state = state.copyWith(isLoading: true);
    await _repo.logout();
    _ref.read(teacherBootstrapProvider.notifier).clear();
    state = const AuthState(initialized: true);
  }
}

final authControllerProvider = StateNotifierProvider<AuthController, AuthState>((ref) {
  return AuthController(ref.watch(authRepositoryProvider), ref);
});
