import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../../core/config/api_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/sync/offline_repository.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../sismik/data/sismik_repository.dart';

class PustakaRepository {
  PustakaRepository({
    required this.offline,
    required this.clients,
    required this.connectivity,
  });

  final OfflineRepository offline;
  final ApiClientBundle clients;
  final ConnectivityService connectivity;

  // ==================== KATALOG & BERANDA ====================

  Future<CachedResult<Map<String, dynamic>>> fetchBeranda() {
    return offline.fetchJsonWithCache(
      service: BackendService.pustaka,
      endpoint: '/beranda',
      cacheKey: 'pustaka:beranda',
    );
  }

  Future<CachedResult<Map<String, dynamic>>> fetchKatalog({
    String q = '',
    int page = 1,
    bool tersedia = false,
    bool ebook = false,
  }) {
    final normalizedQ = q.trim();
    return offline.fetchJsonWithCache(
      service: BackendService.pustaka,
      endpoint: '/katalog',
      cacheKey: 'pustaka:katalog:p$page:t$tersedia:e$ebook:$normalizedQ',
      queryParameters: {
        if (normalizedQ.isNotEmpty) 'q': normalizedQ,
        'page': page,
        if (tersedia) 'tersedia': 1,
        if (ebook) 'ebook': 1,
      },
    );
  }

  Future<CachedResult<Map<String, dynamic>>> fetchBiblioDetail(int biblioId) {
    return offline.fetchJsonWithCache(
      service: BackendService.pustaka,
      endpoint: '/katalog/$biblioId',
      cacheKey: 'pustaka:biblio:$biblioId',
    );
  }

  // ==================== ANGGOTA & LITERASI ====================

  Future<CachedResult<Map<String, dynamic>>> fetchRiwayat() {
    return offline.fetchJsonWithCache(
      service: BackendService.pustaka,
      endpoint: '/riwayat',
      cacheKey: 'pustaka:riwayat',
    );
  }

  Future<Map<String, dynamic>> renewLoan(int loanId) async {
    final resp = await clients.pustaka.post<Map<String, dynamic>>('/pinjaman/$loanId/perpanjang');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> toggleFavorite(int biblioId) async {
    final resp = await clients.pustaka.post<Map<String, dynamic>>('/katalog/$biblioId/favorit');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> reserveBiblio(int biblioId) async {
    final resp = await clients.pustaka.post<Map<String, dynamic>>('/katalog/$biblioId/reservasi');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> submitReview(int biblioId, int rating, String? ulasan) async {
    final resp = await clients.pustaka.post<Map<String, dynamic>>(
      '/katalog/$biblioId/ulasan',
      data: {'rating': rating, 'ulasan': ulasan},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<CachedResult<Map<String, dynamic>>> fetchLiterasi() {
    return offline.fetchJsonWithCache(
      service: BackendService.pustaka,
      endpoint: '/literasi',
      cacheKey: 'pustaka:literasi',
    );
  }

  Future<({bool syncedImmediately, String? clientUuid})> submitJournal({
    required int biblioId,
    required String ringkasan,
  }) {
    return offline.writeWithSync(
      service: BackendService.pustaka,
      method: 'POST',
      endpoint: '/literasi/jurnal',
      payload: {'biblio_id': biblioId, 'ringkasan': ringkasan},
      entityKey: 'pustaka_jurnal:$biblioId',
      priority: 6,
    );
  }

  // ==================== DIGITAL PDF READER ====================

  Future<File> getOrDownloadPdf(int assetId) async {
    final dir = await getApplicationDocumentsDirectory();
    final pdfDir = Directory(p.join(dir.path, 'pustaka_ebooks'));
    if (!await pdfDir.exists()) {
      await pdfDir.create(recursive: true);
    }
    final file = File(p.join(pdfDir.path, 'asset_$assetId.pdf'));
    if (await file.exists() && await file.length() > 0) {
      return file;
    }

    final online = await connectivity.isOnline();
    if (!online) {
      throw Exception('E-book belum diunduh dan perangkat sedang offline.');
    }

    await clients.pustaka.download('/digital/$assetId/stream', file.path);
    return file;
  }

  Future<void> syncReadingProgress({
    required int assetId,
    required int halaman,
    required int totalHalaman,
    int detik = 30,
  }) async {
    await offline.writeWithSync(
      service: BackendService.pustaka,
      method: 'POST',
      endpoint: '/digital/$assetId/progres',
      payload: {
        'halaman': halaman,
        'total_halaman': totalHalaman,
        'detik': detik,
      },
      entityKey: 'pustaka_progres:$assetId',
      priority: 15,
    );
  }

  // ==================== STAF / PUSTAKAWAN ====================

  Future<Map<String, dynamic>> lookupMember(String anggota) async {
    final resp = await clients.pustaka.get<Map<String, dynamic>>('/staff/sirkulasi/anggota/$anggota');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> borrowItem({
    required int memberId,
    required String barcode,
  }) async {
    final resp = await clients.pustaka.post<Map<String, dynamic>>(
      '/staff/sirkulasi/pinjam',
      data: {'member_id': memberId, 'barcode': barcode.trim()},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> returnItem({
    required String barcode,
    String kondisi = 'baik',
  }) async {
    final resp = await clients.pustaka.post<Map<String, dynamic>>(
      '/staff/sirkulasi/kembali',
      data: {'barcode': barcode.trim(), 'kondisi': kondisi},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchOpnames() async {
    final resp = await clients.pustaka.get<Map<String, dynamic>>('/staff/opname');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> scanOpname({
    required int opnameId,
    required String barcode,
  }) async {
    final resp = await clients.pustaka.post<Map<String, dynamic>>(
      '/staff/opname/$opnameId/scan',
      data: {'barcode': barcode.trim()},
    );
    return resp.data ?? const <String, dynamic>{};
  }
}

final pustakaRepositoryProvider = Provider<PustakaRepository>((ref) {
  return PustakaRepository(
    offline: ref.watch(offlineRepositoryProvider),
    clients: ref.watch(apiClientsProvider),
    connectivity: ref.watch(connectivityServiceProvider),
  );
});
