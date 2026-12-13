import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../config/api_config.dart';
import '../database/app_database.dart';
import '../network/api_client.dart';
import '../network/connectivity_service.dart';
import '../../features/auth/presentation/auth_controller.dart';

class SyncRunState {
  const SyncRunState({
    this.isSyncing = false,
    this.lastSyncedAt,
    this.lastError,
    this.syncedInLastRun = 0,
    this.totalToSync = 0,
    this.syncedInCurrentRun = 0,
    this.currentLabel,
    this.justCompletedCount = 0,
  });

  final bool isSyncing;
  final DateTime? lastSyncedAt;
  final String? lastError;
  final int syncedInLastRun;
  final int totalToSync;
  final int syncedInCurrentRun;
  final String? currentLabel;
  final int justCompletedCount;

  SyncRunState copyWith({
    bool? isSyncing,
    DateTime? lastSyncedAt,
    String? lastError,
    int? syncedInLastRun,
    int? totalToSync,
    int? syncedInCurrentRun,
    String? currentLabel,
    int? justCompletedCount,
    bool clearError = false,
    bool clearLabel = false,
  }) {
    return SyncRunState(
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastError: clearError ? null : (lastError ?? this.lastError),
      syncedInLastRun: syncedInLastRun ?? this.syncedInLastRun,
      totalToSync: totalToSync ?? this.totalToSync,
      syncedInCurrentRun: syncedInCurrentRun ?? this.syncedInCurrentRun,
      currentLabel: clearLabel ? null : (currentLabel ?? this.currentLabel),
      justCompletedCount: justCompletedCount ?? this.justCompletedCount,
    );
  }
}

class SyncEngine extends StateNotifier<SyncRunState> {
  SyncEngine({
    required this.db,
    required this.clients,
    required this.connectivity,
  }) : super(const SyncRunState());

  final AppDatabase db;
  final ApiClientBundle clients;
  final ConnectivityService connectivity;
  static const _uuid = Uuid();

  Future<String> enqueue({
    required BackendService service,
    required String method,
    required String endpoint,
    required Map<String, dynamic> payload,
    String? entityKey,
    int priority = 10,
  }) async {
    final clientUuid = _uuid.v4();
    final enrichedPayload = <String, dynamic>{
      ...payload,
      'client_uuid': clientUuid,
    };

    await db.enqueueSync(
      clientUuid: clientUuid,
      service: service.name,
      method: method.toUpperCase(),
      endpoint: endpoint,
      payloadJson: jsonEncode(enrichedPayload),
      entityKey: entityKey,
      priority: priority,
    );
    return clientUuid;
  }

  String _friendlyLabel(String endpoint) {
    if (endpoint.contains('sholat')) return 'Mengirim Presensi Sholat';
    if (endpoint.contains('presensi')) return 'Mengirim Presensi Siswa';
    if (endpoint.contains('penilaian') || endpoint.contains('nilai')) {
      return 'Mengirim Penilaian Siswa';
    }
    if (endpoint.contains('poin') || endpoint.contains('pelanggaran')) {
      return 'Mengirim Poin Siswa';
    }
    return 'Mengirim Data ke Server';
  }

  Future<int> syncNow() async {
    if (state.isSyncing) return 0;
    final online = await connectivity.isOnline();
    if (!online) return 0;

    final queue = await db.getPendingQueue();
    if (queue.isEmpty) return 0;

    state = state.copyWith(
      isSyncing: true,
      totalToSync: queue.length,
      syncedInCurrentRun: 0,
      justCompletedCount: 0,
      clearError: true,
    );
    int syncedCount = 0;

    try {
      for (final item in queue) {
        final service = BackendService.values.firstWhere(
          (s) => s.name == item.service,
          orElse: () => BackendService.sismik,
        );
        final dio = clients.clientFor(service);
        final payload = jsonDecode(item.payloadJson) as Map<String, dynamic>;

        state = state.copyWith(currentLabel: _friendlyLabel(item.endpoint));
        await db.markSyncing(item.id);
        try {
          await dio.request<dynamic>(
            item.endpoint,
            data: payload,
            options: Options(
              method: item.method,
              headers: {'X-Client-Uuid': item.clientUuid},
            ),
          );
          await db.markSyncedAndDelete(item.id);
          syncedCount++;
          state = state.copyWith(syncedInCurrentRun: syncedCount);
        } catch (e) {
          final msg = ApiClientBundle.extractErrorMessage(e);
          await db.markSyncFailed(item.id, item.retryCount, msg);
          state = state.copyWith(lastError: msg);

          if (e is DioException &&
              (e.type == DioExceptionType.connectionError ||
                  e.type == DioExceptionType.connectionTimeout)) {
            break;
          }
        }
      }

      state = state.copyWith(
        isSyncing: false,
        lastSyncedAt: DateTime.now(),
        syncedInLastRun: syncedCount,
        justCompletedCount: syncedCount,
        clearLabel: true,
      );
      if (syncedCount > 0) {
        Future.delayed(const Duration(seconds: 4), () {
          if (mounted) {
            state = state.copyWith(justCompletedCount: 0);
          }
        });
      }
      return syncedCount;
    } catch (e) {
      state = state.copyWith(
        isSyncing: false,
        lastError: ApiClientBundle.extractErrorMessage(e),
        clearLabel: true,
      );
      return syncedCount;
    }
  }
}

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final syncEngineProvider = StateNotifierProvider<SyncEngine, SyncRunState>((ref) {
  final engine = SyncEngine(
    db: ref.watch(appDatabaseProvider),
    clients: ref.watch(apiClientsProvider),
    connectivity: ref.watch(connectivityServiceProvider),
  );

  ref.listen<AsyncValue<bool>>(isOnlineProvider, (prev, next) {
    final wasOnline = prev?.valueOrNull ?? false;
    final nowOnline = next.valueOrNull ?? false;
    if (!wasOnline && nowOnline) {
      engine.syncNow();
    }
  });

  Future.microtask(engine.syncNow);
  return engine;
});

final pendingSyncCountProvider = StreamProvider<int>((ref) {
  return ref.watch(appDatabaseProvider).watchPendingCount();
});
