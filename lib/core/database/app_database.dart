import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [SyncQueueItems, LocalCacheEntries])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  Future<int> enqueueSync({
    required String clientUuid,
    required String service,
    required String method,
    required String endpoint,
    required String payloadJson,
    String? entityKey,
    int priority = 10,
  }) {
    return into(syncQueueItems).insert(
      SyncQueueItemsCompanion.insert(
        clientUuid: clientUuid,
        service: service,
        method: method,
        endpoint: endpoint,
        payloadJson: payloadJson,
        entityKey: Value(entityKey),
        priority: Value(priority),
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  Future<List<SyncQueueItem>> getPendingQueue({int limit = 50}) {
    return (select(syncQueueItems)
          ..where((t) => t.status.isIn(['pending', 'failed']))
          ..orderBy([
            (t) => OrderingTerm.asc(t.priority),
            (t) => OrderingTerm.asc(t.createdAt),
            (t) => OrderingTerm.asc(t.id),
          ])
          ..limit(limit))
        .get();
  }

  Stream<int> watchPendingCount() {
    final countExp = syncQueueItems.id.count();
    final query = selectOnly(syncQueueItems)..addColumns([countExp]);
    return query.watchSingle().map((row) => row.read(countExp) ?? 0);
  }

  Future<void> markSyncing(int id) {
    return (update(syncQueueItems)..where((t) => t.id.equals(id))).write(
      SyncQueueItemsCompanion(
        status: const Value('syncing'),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> markSyncedAndDelete(int id) {
    return (delete(syncQueueItems)..where((t) => t.id.equals(id))).go();
  }

  Future<void> markSyncFailed(int id, int currentRetry, String error) {
    return (update(syncQueueItems)..where((t) => t.id.equals(id))).write(
      SyncQueueItemsCompanion(
        status: const Value('failed'),
        retryCount: Value(currentRetry + 1),
        lastError: Value(error),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> putCache({
    required String cacheKey,
    required String service,
    required String dataJson,
  }) {
    return into(localCacheEntries).insertOnConflictUpdate(
      LocalCacheEntriesCompanion.insert(
        cacheKey: cacheKey,
        service: service,
        dataJson: dataJson,
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<LocalCacheEntry?> getCache(String cacheKey) {
    return (select(localCacheEntries)..where((t) => t.cacheKey.equals(cacheKey)))
        .getSingleOrNull();
  }

  Future<void> clearAllUserData() async {
    await delete(syncQueueItems).go();
    await delete(localCacheEntries).go();
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'smansera_offline.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
