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
  });

  final bool isSyncing;
  final DateTime? lastSyncedAt;
  final String? lastError;
  final int syncedInLastRun;

  SyncRunState copyWith({
    bool? isSyncing,
    DateTime? lastSyncedAt,
    String? lastError,
    int? syncedInLastRun,
    bool clearError = false,
  }) {
    return SyncRunState(
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastError: clearError ? null : (lastError ?? this.lastError),
      syncedInLastRun: syncedInLastRun ?? this.syncedInLastRun,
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

  Future<int> syncNow() async {
    if (state.isSyncing) return 0;
    final online = await connectivity.isOnline();
    if (!online) return 0;

    state = state.copyWith(isSyncing: true, clearError: true);
    int syncedCount = 0;

    try {
      final queue = await db.getPendingQueue();
      for (final item in queue) {
        final service = BackendService.values.firstWhere(
          (s) => s.name == item.service,
          orElse: () => BackendService.sismik,
        );
        final dio = clients.clientFor(service);
        final payload = jsonDecode(item.payloadJson) as Map<String, dynamic>;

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
      );
      return syncedCount;
    } catch (e) {
      state = state.copyWith(
        isSyncing: false,
        lastError: ApiClientBundle.extractErrorMessage(e),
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

  return engine;
});

final pendingSyncCountProvider = StreamProvider<int>((ref) {
  return ref.watch(appDatabaseProvider).watchPendingCount();
});
