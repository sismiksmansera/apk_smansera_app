import 'dart:convert';
import 'package:dio/dio.dart';
import '../config/api_config.dart';
import '../database/app_database.dart';
import '../network/api_client.dart';
import '../network/connectivity_service.dart';
import 'sync_engine.dart';

class CachedResult<T> {
  const CachedResult({
    required this.data,
    required this.fromCache,
    this.cachedAt,
  });

  final T data;
  final bool fromCache;
  final DateTime? cachedAt;
}

class OfflineRepository {
  OfflineRepository({
    required this.db,
    required this.clients,
    required this.connectivity,
    required this.syncEngine,
  });

  final AppDatabase db;
  final ApiClientBundle clients;
  final ConnectivityService connectivity;
  final SyncEngine syncEngine;

  /// Network-first dengan fallback snapshot SQLite lokal saat offline.
  Future<CachedResult<Map<String, dynamic>>> fetchJsonWithCache({
    required BackendService service,
    required String endpoint,
    required String cacheKey,
    Map<String, dynamic>? queryParameters,
  }) async {
    final online = await connectivity.isOnline();
    if (online) {
      try {
        final resp = await clients.clientFor(service).get<dynamic>(
              endpoint,
              queryParameters: queryParameters,
            );
        final raw = resp.data;
        final map = raw is Map<String, dynamic>
            ? raw
            : <String, dynamic>{'items': raw};
        await db.putCache(
          cacheKey: cacheKey,
          service: service.name,
          dataJson: jsonEncode(map),
        );
        return CachedResult(
          data: map,
          fromCache: false,
          cachedAt: DateTime.now(),
        );
      } catch (_) {
        // Fallback ke cache lokal jika request gagal
      }
    }

    final cached = await db.getCache(cacheKey);
    if (cached != null) {
      return CachedResult(
        data: jsonDecode(cached.dataJson) as Map<String, dynamic>,
        fromCache: true,
        cachedAt: cached.updatedAt,
      );
    }

    throw Exception('Data belum tersedia secara offline. Hubungkan ke internet terlebih dahulu.');
  }

  /// Write-through: kirim langsung jika online, atau antrekan ke sync_queue jika offline.
  Future<({bool syncedImmediately, String? clientUuid})> writeWithSync({
    required BackendService service,
    required String method,
    required String endpoint,
    required Map<String, dynamic> payload,
    String? entityKey,
    int priority = 10,
  }) async {
    final online = await connectivity.isOnline();
    if (online) {
      try {
        await clients.clientFor(service).request<dynamic>(
              endpoint,
              data: payload,
              options: Options(method: method.toUpperCase()),
            );
        return (syncedImmediately: true, clientUuid: null);
      } catch (_) {
        // Jika gagal jaringan, antrekan ke sync_queue
      }
    }

    final uuid = await syncEngine.enqueue(
      service: service,
      method: method,
      endpoint: endpoint,
      payload: payload,
      entityKey: entityKey,
      priority: priority,
    );
    return (syncedImmediately: false, clientUuid: uuid);
  }
}
