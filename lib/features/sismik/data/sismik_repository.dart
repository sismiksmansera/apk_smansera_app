import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/api_config.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/sync/sholat_offline_service.dart';
import '../../../core/sync/sync_engine.dart';
import '../../../core/sync/teacher_bootstrap_service.dart';
import '../../../core/utils/app_clock.dart';
import '../../auth/presentation/auth_controller.dart';

int safeJsonInt(dynamic v, [int fallback = 0]) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString().trim()) ??
      double.tryParse(v.toString().trim())?.toInt() ??
      fallback;
}

double safeJsonDouble(dynamic v, [double fallback = 0]) {
  return trySafeJsonDouble(v) ?? fallback;
}

double? trySafeJsonDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString().trim());
}

Map<String, dynamic> safeJsonMap(dynamic v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return Map<String, dynamic>.from(v);
  return const <String, dynamic>{};
}

List<Map<String, dynamic>> safeJsonMapList(dynamic v) {
  if (v is! List) return const <Map<String, dynamic>>[];
  return v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
}

List<String> safeJsonStringList(dynamic v) {
  if (v is! List) return const <String>[];
  return v.map((e) => e?.toString() ?? '').where((s) => s.isNotEmpty).toList();
}

final offlineRepositoryProvider = Provider<OfflineRepository>((ref) {
  return OfflineRepository(
    db: ref.watch(appDatabaseProvider),
    clients: ref.watch(apiClientsProvider),
    connectivity: ref.watch(connectivityServiceProvider),
    syncEngine: ref.watch(syncEngineProvider.notifier),
  );
});

class SismikRepository {
  SismikRepository(
    this._offline,
    this._clients, [
    this._bootstrap,
    this._sholatOffline,
  ]);

  final OfflineRepository _offline;
  final dynamic _clients;
  final TeacherBootstrapService? _bootstrap;
  final SholatOfflineService? _sholatOffline;

  // ==================== SISWA ====================

  Future<CachedResult<Map<String, dynamic>>> fetchSiswaDashboard() {
    return _offline.fetchJsonWithCache(
      service: BackendService.sismik,
      endpoint: '/siswa/dashboard',
      cacheKey: 'sismik:siswa:dashboard',
    );
  }

  Future<CachedResult<Map<String, dynamic>>> fetchSiswaSection(
    String path,
    String cacheKey, {
    Map<String, dynamic>? query,
  }) {
    return _offline.fetchJsonWithCache(
      service: BackendService.sismik,
      endpoint: path,
      cacheKey: cacheKey,
      queryParameters: query,
    );
  }

  Future<Map<String, dynamic>> fetchSholatKartu() async {
    if (_sholatOffline != null) {
      final online = await _offline.connectivity.isOnline();
      if (online) {
        final synced = await _sholatOffline.syncSiswaKartu(force: true);
        if (synced != null) return synced;
      }
      final cached = await _sholatOffline.getCachedSiswaKartu();
      if (cached != null) return cached;
    }
    final resp =
        await _clients.sismik.get<Map<String, dynamic>>('/siswa/sholat/kartu');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchSholatToken(String sesi) async {
    final online = await _offline.connectivity.isOnline();
    if (online) {
      try {
        final resp = await _clients.sismik.get<Map<String, dynamic>>(
          '/siswa/sholat/token',
          queryParameters: {'sesi': sesi},
        );
        if (resp.data != null) return resp.data!;
      } catch (_) {
        // Fallback ke token QR dinamis offline jika koneksi gagal
      }
    }
    if (_sholatOffline != null) {
      final cached = await _sholatOffline.getCachedSiswaKartu();
      if (cached != null) {
        final siswaId = (cached['siswa_id'] as num?)?.toInt() ?? 0;
        final secret = cached['qr_secret']?.toString() ?? '';
        final kartu = cached['kartu'] is Map ? cached['kartu'] as Map : null;
        final sesiMap =
            kartu?['sesi'] is Map ? kartu!['sesi'] as Map : null;
        final sesiItem =
            sesiMap?[sesi] is Map ? sesiMap![sesi] as Map : null;
        final status = sesiItem?['status']?.toString() ?? 'aktif';
        if (status != 'aktif') {
          return {
            'status': status,
            'pesan': status == 'belum_mulai'
                ? 'Sesi belum dimulai (${sesiItem?['jam_mulai'] ?? ''}).'
                : (status == 'selesai'
                    ? 'Sesi sudah berakhir (${sesiItem?['jam_selesai'] ?? ''}).'
                    : 'Sesi tidak tersedia saat ini.'),
          };
        }
        return _sholatOffline.generateOfflineToken(
          siswaId: siswaId,
          qrSecret: secret,
          sesi: sesi,
          sesiSelesai: sesiItem?['jam_selesai']?.toString(),
        );
      }
    }
    throw Exception('Tidak dapat terhubung ke server dan data sholat offline belum tersedia.');
  }

  Future<Map<String, dynamic>> fetchSiswaPresensiDetail({
    required String filterType,
    required String filterValue,
    String? tanggalMulai,
    String? tanggalSelesai,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/siswa/presensi/detail',
      queryParameters: {
        'filter_type': filterType,
        'filter_value': filterValue,
        if (tanggalMulai != null && tanggalMulai.isNotEmpty)
          'tanggal_mulai': tanggalMulai,
        if (tanggalSelesai != null && tanggalSelesai.isNotEmpty)
          'tanggal_selesai': tanggalSelesai,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchFormulirDetail(
    String slug, {
    bool edit = false,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/siswa/formulir/$slug',
      queryParameters: edit ? const {'edit': '1'} : null,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchFormulirRiwayat(String slug) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/siswa/formulir/$slug/riwayat',
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<({bool syncedImmediately, String? clientUuid})> submitPengaduan({
    required String kategori,
    required String subyekTerlapor,
    required String tanggalKejadian,
    String? lokasiKejadian,
    required String deskripsi,
  }) {
    return _offline.writeWithSync(
      service: BackendService.sismik,
      method: 'POST',
      endpoint: '/siswa/pengaduan',
      payload: {
        'kategori': kategori,
        'subyek_terlapor': subyekTerlapor,
        'tanggal_kejadian': tanggalKejadian,
        if (lokasiKejadian != null && lokasiKejadian.isNotEmpty)
          'lokasi_kejadian': lokasiKejadian,
        'deskripsi': deskripsi,
      },
      entityKey: 'siswa_pengaduan',
      priority: 5,
    );
  }

  Future<void> deletePengaduan(int id) async {
    await _clients.sismik.delete<Map<String, dynamic>>('/siswa/pengaduan/$id');
  }

  Future<({bool syncedImmediately, String? clientUuid})> submitTkaPt({
    required String perguruanTinggi,
    String? kodePt,
    required String programStudi,
    String? jenjang,
  }) {
    return _offline.writeWithSync(
      service: BackendService.sismik,
      method: 'POST',
      endpoint: '/siswa/tka/pt',
      payload: {
        'perguruan_tinggi': perguruanTinggi,
        if (kodePt != null) 'kode_pt': kodePt,
        'program_studi': programStudi,
        if (jenjang != null) 'jenjang': jenjang,
      },
      entityKey: 'siswa_tka_pt',
      priority: 5,
    );
  }

  Future<({bool syncedImmediately, String? clientUuid})> submitTkaMapel({
    required String mapel1,
    required String mapel2,
  }) {
    return _offline.writeWithSync(
      service: BackendService.sismik,
      method: 'POST',
      endpoint: '/siswa/tka',
      payload: {
        'mapel_pilihan_1': mapel1,
        'mapel_pilihan_2': mapel2,
      },
      entityKey: 'siswa_tka_mapel',
      priority: 5,
    );
  }

  Future<({bool syncedImmediately, String? clientUuid})> submitFormulir({
    required String slug,
    required Map<String, dynamic> answers,
  }) {
    return _offline.writeWithSync(
      service: BackendService.sismik,
      method: 'POST',
      endpoint: '/siswa/formulir/$slug',
      payload: answers,
      entityKey: 'siswa_formulir:$slug',
      priority: 6,
    );
  }

  Future<Map<String, dynamic>> submitFormulirOnline({
    required String slug,
    required Map<String, dynamic> answers,
    Map<String, ({List<int> bytes, String filename})> files = const {},
    bool isEdit = false,
  }) async {
    final endpoint =
        isEdit ? '/siswa/formulir/$slug/update' : '/siswa/formulir/$slug';
    if (files.isEmpty) {
      final resp = await _clients.sismik.post<Map<String, dynamic>>(
        endpoint,
        data: answers,
      );
      return resp.data ?? const <String, dynamic>{};
    }

    final formMap = <String, dynamic>{};
    answers.forEach((k, v) {
      if (v is List) {
        formMap[k] = v.map((e) => e.toString()).toList();
      } else if (v != null) {
        formMap[k] = v.toString();
      }
    });
    for (final entry in files.entries) {
      formMap[entry.key] = MultipartFile.fromBytes(
        entry.value.bytes,
        filename: entry.value.filename,
      );
    }
    final formData = FormData.fromMap(formMap);
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      endpoint,
      data: formData,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  // ==================== PETUGAS SHOLAT ====================

  Future<Map<String, dynamic>> fetchPetugasSholatStatus() async {
    final online = await _offline.connectivity.isOnline();
    Object? onlineError;
    if (online) {
      try {
        final resp = await _clients.sismik
            .get<Map<String, dynamic>>('/sholat/petugas/status');
        final data = resp.data ?? const <String, dynamic>{};
        if (_sholatOffline != null) {
          await _sholatOffline.cachePetugasStatus(data);
          if (data['is_petugas'] == true) {
            final existingBoot =
                await _sholatOffline.getCachedPetugasBootstrap();
            if (existingBoot == null) {
              // Pastikan daftar siswa offline & aturan sesi langsung tersedia
              await _sholatOffline.syncPetugasBootstrap();
            } else {
              _sholatOffline.syncPetugasBootstrap().ignore();
            }
          }
        }
        return data;
      } catch (e) {
        onlineError = e;
      }
    }
    if (_sholatOffline != null) {
      final offline = await _sholatOffline.buildOfflinePetugasStatus();
      if (offline != null) return offline;
    }
    if (onlineError != null) throw onlineError;
    final resp = await _clients.sismik
        .get<Map<String, dynamic>>('/sholat/petugas/status');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> prosesScanSholat(String qr) async {
    final online = await _offline.connectivity.isOnline();
    if (online) {
      try {
        final resp = await _clients.sismik.post<Map<String, dynamic>>(
          '/sholat/petugas/scan',
          data: {'qr': qr},
        );
        if (resp.data != null) return resp.data!;
      } catch (e) {
        if (e is DioException &&
            e.response != null &&
            e.response!.data is Map<String, dynamic>) {
          return e.response!.data as Map<String, dynamic>;
        }
        // Fallback ke antrean scan offline jika koneksi terputus
      }
    }
    if (_sholatOffline != null) {
      return _sholatOffline.processOfflineScan(qr);
    }
    throw Exception('Tidak dapat mengirim hasil scan saat offline.');
  }

  Future<List<Map<String, dynamic>>> cariSiswaSholat(String query) async {
    final online = await _offline.connectivity.isOnline();
    if (online) {
      try {
        final resp = await _clients.sismik.get<List<dynamic>>(
          '/sholat/petugas/cari-siswa',
          queryParameters: {'q': query},
        );
        return (resp.data ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
      } catch (_) {}
    }
    if (_sholatOffline != null) {
      return _sholatOffline.cariSiswaOffline(query);
    }
    return const [];
  }

  Future<Map<String, dynamic>> catatManualSholat({
    required int siswaId,
    required String sesi,
  }) async {
    final res = await _offline.writeWithSync(
      service: BackendService.sismik,
      method: 'POST',
      endpoint: '/sholat/petugas/catat-manual',
      payload: {'siswa_id': siswaId, 'sesi': sesi},
      entityKey: 'sholat_manual:$siswaId:$sesi',
      priority: 2,
    );
    return {
      'status': 'ok',
      'offline': !res.syncedImmediately,
      'pesan': res.syncedImmediately
          ? 'Presensi sholat manual tercatat.'
          : 'Presensi manual disimpan offline & akan dikirim otomatis saat online.',
    };
  }

  // ==================== GURU ====================

  Future<CachedResult<Map<String, dynamic>>> fetchGuruSection(
    String path,
    String cacheKey, {
    Map<String, dynamic>? query,
  }) async {
    try {
      final res = await _offline.fetchJsonWithCache(
        service: BackendService.sismik,
        endpoint: path,
        cacheKey: cacheKey,
        queryParameters: query,
      );
      if (path == '/guru/dashboard' && _bootstrap != null) {
        final todayStr = AppClock.todayStr();
        if (res.fromCache && res.data['tanggal']?.toString() != todayStr) {
          final computed = await _bootstrap.buildOfflineDashboard(todayStr);
          if (computed != null) {
            return CachedResult(
              data: computed,
              fromCache: true,
              cachedAt: res.cachedAt,
            );
          }
        }
        final overlaid =
            await _bootstrap.overlayPendingPresensiOnDashboard(res.data);
        if (!identical(overlaid, res.data)) {
          return CachedResult(
            data: overlaid,
            fromCache: res.fromCache,
            cachedAt: res.cachedAt,
          );
        }
      }
      return res;
    } catch (e) {
      if (_bootstrap != null) {
        if (path == '/guru/dashboard') {
          final computed =
              await _bootstrap.buildOfflineDashboard(AppClock.todayStr());
          if (computed != null) {
            return CachedResult(
              data: computed,
              fromCache: true,
              cachedAt: DateTime.now(),
            );
          }
        } else if (path == '/guru/presensi/siswa' && query != null) {
          final list = await _bootstrap.getSiswaOffline(
            idRombel: query['id_rombel'],
            mapel: query['mapel']?.toString() ?? '',
          );
          if (list != null) {
            return CachedResult(
              data: {'success': true, 'siswa': list},
              fromCache: true,
              cachedAt: DateTime.now(),
            );
          }
        }
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> fetchPresensiRekapData({
    required dynamic idRombel,
    required String mapel,
  }) async {
    try {
      final res = await _offline.fetchJsonWithCache(
        service: BackendService.sismik,
        endpoint: '/guru/presensi-selector/rekap-data',
        cacheKey: 'sismik:guru:rekap:$idRombel:$mapel',
        queryParameters: {'id_rombel': idRombel, 'mapel': mapel},
      );
      return res.data;
    } catch (_) {
      if (_bootstrap != null) {
        final rows = await _bootstrap.getRekapPresensiOffline(
          idRombel: idRombel,
          mapel: mapel,
        );
        if (rows != null) {
          return {'success': true, 'offline': true, 'data': rows};
        }
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> fetchPresensiDetailSiswa({
    required int siswaId,
    required dynamic idRombel,
    required String mapel,
  }) async {
    try {
      final res = await _offline.fetchJsonWithCache(
        service: BackendService.sismik,
        endpoint: '/guru/presensi-selector/detail-siswa',
        cacheKey: 'sismik:guru:presensi_detail:$siswaId:$idRombel:$mapel',
        queryParameters: {
          'siswa_id': siswaId,
          'id_rombel': idRombel,
          'mapel': mapel,
        },
      );
      return res.data;
    } catch (_) {
      if (_bootstrap != null) {
        final detail = await _bootstrap.getDetailPresensiSiswaOffline(
          siswaId: siswaId,
          idRombel: idRombel,
          mapel: mapel,
        );
        return {'success': true, 'offline': true, 'detail': detail};
      }
      return const {'success': true, 'offline': true, 'detail': []};
    }
  }

  Future<Map<String, dynamic>> updatePresensiStatus({
    required int presensiId,
    required String status,
  }) async {
    final res = await _offline.writeWithSync(
      service: BackendService.sismik,
      method: 'POST',
      endpoint: '/guru/presensi-selector/update-presensi',
      payload: {'presensi_id': presensiId, 'status': status},
      entityKey: 'guru_presensi_update:$presensiId',
      priority: 3,
    );
    return {
      'success': true,
      'offline_queued': !res.syncedImmediately,
      'message': res.syncedImmediately
          ? 'Presensi diperbarui.'
          : 'Perubahan presensi disimpan offline & akan dikirim otomatis saat online.',
    };
  }

  Future<({List<String> tanggal, Map<String, Map<String, dynamic>> detail})>
      fetchTanggalAktifDetailedPresensi({
    required dynamic idRombel,
    required String mapel,
    String tipe = 'reguler',
    required String min,
    required String max,
  }) async {
    try {
      final res = await _offline.fetchJsonWithCache(
        service: BackendService.sismik,
        endpoint: '/guru/presensi/tanggal-aktif',
        cacheKey: 'sismik:guru:tgl_aktif:$idRombel:$tipe:$mapel:$min:$max',
        queryParameters: {
          'id_rombel': idRombel,
          'mapel': mapel,
          'tipe': tipe,
          'min': min,
          'max': max,
        },
      );
      final map = res.data;
      final raw = map['tanggal'];
      final dates = raw is List
          ? raw.map((e) => e.toString()).toList()
          : const <String>[];
      final detailRaw = map['detail'];
      final detail = <String, Map<String, dynamic>>{};
      if (detailRaw is Map) {
        detailRaw.forEach((k, v) {
          if (v is Map) {
            detail[k.toString()] = Map<String, dynamic>.from(v);
          }
        });
      }
      return (tanggal: dates, detail: detail);
    } catch (_) {
      if (_bootstrap != null) {
        final offline = await _bootstrap.getTanggalAktifOffline(
          idRombel: idRombel,
          mapel: mapel,
          min: min,
          max: max,
        );
        if (offline != null) return offline;
      }
      return (tanggal: const <String>[], detail: const <String, Map<String, dynamic>>{});
    }
  }

  Future<List<String>> fetchTanggalAktifPresensi({
    required dynamic idRombel,
    required String mapel,
    String tipe = 'reguler',
    required String min,
    required String max,
  }) async {
    final res = await fetchTanggalAktifDetailedPresensi(
      idRombel: idRombel,
      mapel: mapel,
      tipe: tipe,
      min: min,
      max: max,
    );
    return res.tanggal;
  }

  Future<Map<String, dynamic>> fetchJadwalTanggalPresensi({
    required String tanggal,
    dynamic idRombel,
    String? mapel,
    String tipe = 'reguler',
  }) async {
    try {
      final res = await _offline.fetchJsonWithCache(
        service: BackendService.sismik,
        endpoint: '/guru/presensi/jadwal-tanggal',
        cacheKey: 'sismik:guru:jadwal_tgl:$tanggal:${idRombel ?? ''}:${mapel ?? ''}:$tipe',
        queryParameters: {
          'tanggal': tanggal,
          if (idRombel != null) 'id_rombel': idRombel,
          if (mapel != null && mapel.isNotEmpty) 'mapel': mapel,
          'tipe': tipe,
        },
      );
      return res.data;
    } catch (_) {
      if (_bootstrap != null) {
        final dash = await _bootstrap.buildOfflineDashboard(tanggal);
        if (dash != null) {
          return {
            'success': true,
            'tanggal': tanggal,
            'semua_jadwal_hari': dash['jadwal_per_mapel_rombel'] ?? const [],
          };
        }
      }
      return const <String, dynamic>{};
    }
  }

  Future<List<Map<String, dynamic>>> fetchJpUntukTanggal({
    required dynamic idRombel,
    required String mapel,
    String tipe = 'reguler',
    required String tanggal,
  }) async {
    try {
      final res = await _offline.fetchJsonWithCache(
        service: BackendService.sismik,
        endpoint: '/guru/presensi/jp-untuk-tanggal',
        cacheKey: 'sismik:guru:jp:$idRombel:$tipe:$mapel:$tanggal',
        queryParameters: {
          'id_rombel': idRombel,
          'mapel': mapel,
          'tipe': tipe,
          'tanggal': tanggal,
        },
      );
      final dynamic raw = res.data['items'] ?? res.data['data'] ?? const [];
      if (raw is List) {
        return raw.whereType<Map<String, dynamic>>().toList();
      }
      return const [];
    } catch (_) {
      if (_bootstrap != null) {
        final offline = await _bootstrap.getJpUntukTanggalOffline(
          idRombel: idRombel,
          mapel: mapel,
          tanggal: tanggal,
        );
        if (offline != null) return offline;
      }
      return const [];
    }
  }

  Future<Map<String, dynamic>> fetchDataPresensiTanggal({
    required dynamic idRombel,
    required String mapel,
    String tipe = 'reguler',
    required String tanggal,
    required String jam,
  }) async {
    try {
      final res = await _offline.fetchJsonWithCache(
        service: BackendService.sismik,
        endpoint: '/guru/presensi/data-untuk-tanggal',
        cacheKey: 'sismik:guru:presensi_data:$idRombel:$tipe:$mapel:$tanggal:$jam',
        queryParameters: {
          'id_rombel': idRombel,
          'mapel': mapel,
          'tipe': tipe,
          'tanggal': tanggal,
          'jam': jam,
        },
      );
      return res.data;
    } catch (_) {
      if (_bootstrap != null) {
        final siswa = await _bootstrap.getSiswaOffline(
          idRombel: idRombel,
          mapel: mapel,
        );
        final pendingMap = await _bootstrap.getPendingPresensiMap(
          idRombel: idRombel,
          tanggal: tanggal,
          jamKe: jam,
        );
        if (siswa != null) {
          return {
            'success': true,
            'offline': true,
            'siswa': siswa,
            'presensi_map': pendingMap,
          };
        }
      }
      return const <String, dynamic>{};
    }
  }

  Future<({bool syncedImmediately, String? clientUuid})> submitPresensi({
    required String mataPelajaran,
    required dynamic idRombel,
    required String jamKe,
    required String tanggal,
    required List<Map<String, dynamic>> data,
  }) {
    return _offline.writeWithSync(
      service: BackendService.sismik,
      method: 'POST',
      endpoint: '/guru/presensi',
      payload: {
        'mata_pelajaran': mataPelajaran,
        'id_rombel': idRombel,
        'jam_ke': jamKe,
        'tanggal': tanggal,
        'data': data,
      },
      entityKey: 'guru_presensi:$idRombel:$tanggal:$jamKe',
      priority: 2,
    );
  }

  Future<CachedResult<Map<String, dynamic>>> fetchLihatNilaiSelector() {
    return _offline.fetchJsonWithCache(
      service: BackendService.sismik,
      endpoint: '/guru/lihat-nilai-selector',
      cacheKey: 'sismik:guru:nilai_mapel',
    );
  }

  Future<CachedResult<Map<String, dynamic>>> fetchLihatNilaiRombel(
    dynamic idMapel,
  ) {
    return _offline.fetchJsonWithCache(
      service: BackendService.sismik,
      endpoint: '/guru/lihat-nilai-selector/rombel',
      cacheKey: 'sismik:guru:nilai_rombel:$idMapel',
      queryParameters: {'id_mapel': idMapel},
    );
  }

  Future<CachedResult<Map<String, dynamic>>> fetchLihatNilaiData({
    required dynamic idRombel,
    required String mapel,
    String tipeRombel = 'reguler',
  }) {
    return _offline.fetchJsonWithCache(
      service: BackendService.sismik,
      endpoint: '/guru/lihat-nilai-data',
      cacheKey: 'sismik:guru:nilai_data:$idRombel:$tipeRombel:$mapel',
      queryParameters: {
        'id_rombel': idRombel,
        'mapel': mapel,
        'tipe_rombel': tipeRombel,
      },
    );
  }

  Future<Map<String, dynamic>> fetchInputPenilaianSiswa({
    required dynamic idRombel,
    required String namaMapel,
    String tipeRombel = 'reguler',
  }) async {
    try {
      final res = await _offline.fetchJsonWithCache(
        service: BackendService.sismik,
        endpoint: '/guru/input-penilaian/siswa-list',
        cacheKey: 'sismik:guru:input_nilai:$idRombel:$tipeRombel:$namaMapel',
        queryParameters: {
          'id_rombel': idRombel,
          'nama_mapel': namaMapel,
          'tipe_rombel': tipeRombel,
        },
      );
      return res.data;
    } catch (_) {
      if (_bootstrap != null) {
        final siswa = await _bootstrap.getSiswaOffline(
          idRombel: idRombel,
          mapel: namaMapel,
        );
        if (siswa != null) {
          return {
            'success': true,
            'offline': true,
            'siswa': siswa,
          };
        }
      }
      return const <String, dynamic>{};
    }
  }

  Future<({bool syncedImmediately, String? clientUuid})> submitPenilaian({
    required Map<String, dynamic> payload,
  }) {
    return _offline.writeWithSync(
      service: BackendService.sismik,
      method: 'POST',
      endpoint: '/guru/penilaian/store',
      payload: payload,
      entityKey: 'guru_penilaian',
      priority: 3,
    );
  }

  Future<({bool syncedImmediately, String? clientUuid})> tambahNilaiSiswa({
    required String namaRombel,
    required String mapel,
    required int siswaId,
    required String tanggalPenilaian,
    required String materi,
    required double nilai,
    String keterangan = '',
    String jamKe = '',
  }) {
    return _offline.writeWithSync(
      service: BackendService.sismik,
      method: 'POST',
      endpoint: '/guru/penilaian/tambah-siswa',
      payload: {
        'nama_rombel': namaRombel,
        'mapel': mapel,
        'siswa_id': siswaId,
        'tanggal_penilaian': tanggalPenilaian,
        'materi': materi,
        'nilai': nilai,
        'keterangan': keterangan,
        'jam_ke': jamKe,
      },
      entityKey: 'guru_penilaian_siswa:$siswaId:$tanggalPenilaian',
      priority: 3,
    );
  }

  Future<({bool syncedImmediately, String? clientUuid})> updateNilai({
    required int id,
    required double nilai,
    required String materi,
    String keterangan = '',
    String? tanggalPenilaian,
  }) {
    return _offline.writeWithSync(
      service: BackendService.sismik,
      method: 'PUT',
      endpoint: '/guru/penilaian/$id',
      payload: {
        'nilai': nilai,
        'materi': materi,
        'keterangan': keterangan,
        if (tanggalPenilaian != null && tanggalPenilaian.isNotEmpty)
          'tanggal_penilaian': tanggalPenilaian,
      },
      entityKey: 'guru_penilaian_edit:$id',
      priority: 3,
    );
  }

  Future<Map<String, dynamic>> deleteNilai(int id) async {
    final resp = await _clients.sismik.delete<Map<String, dynamic>>(
      '/guru/penilaian/$id',
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchSesiNilai({
    required String mapel,
    required String namaRombel,
  }) async {
    try {
      final res = await _offline.fetchJsonWithCache(
        service: BackendService.sismik,
        endpoint: '/guru/penilaian/sesi',
        cacheKey: 'sismik:guru:penilaian_sesi:$namaRombel:$mapel',
        queryParameters: {'mapel': mapel, 'nama_rombel': namaRombel},
      );
      return res.data;
    } catch (_) {
      return const {'success': true, 'offline': true, 'sesi': []};
    }
  }

  Future<Map<String, dynamic>> fetchSesiDetail({
    required dynamic idRombel,
    required String mapel,
    required String namaRombel,
    required String tanggal,
    String? materi,
    String tipeRombel = 'reguler',
  }) async {
    try {
      final res = await _offline.fetchJsonWithCache(
        service: BackendService.sismik,
        endpoint: '/guru/penilaian/sesi/detail',
        cacheKey:
            'sismik:guru:penilaian_sesi_detail:$idRombel:$mapel:$tanggal:${materi ?? ''}',
        queryParameters: {
          'id_rombel': idRombel,
          'mapel': mapel,
          'nama_rombel': namaRombel,
          'tanggal': tanggal,
          'materi': materi ?? '',
          'tipe_rombel': tipeRombel,
        },
      );
      return res.data;
    } catch (_) {
      return const {'success': true, 'offline': true, 'data': []};
    }
  }

  Future<Map<String, dynamic>> updateSesiNilai(
    Map<String, dynamic> payload,
  ) async {
    final res = await _offline.writeWithSync(
      service: BackendService.sismik,
      method: 'POST',
      endpoint: '/guru/penilaian/sesi/update',
      payload: payload,
      entityKey: 'guru_penilaian_sesi_update',
      priority: 4,
    );
    return {
      'success': true,
      'offline_queued': !res.syncedImmediately,
      'message': res.syncedImmediately
          ? 'Sesi penilaian diperbarui.'
          : 'Perubahan sesi penilaian disimpan offline & akan dikirim otomatis saat online.',
    };
  }

  Future<Map<String, dynamic>> deleteSesiNilai({
    required String mapel,
    required String namaRombel,
    required String tanggal,
    String? materi,
  }) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/penilaian/sesi/delete',
      data: {
        'mapel': mapel,
        'nama_rombel': namaRombel,
        'tanggal': tanggal,
        'materi': materi ?? '',
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  // ==================== HASIL ASESMEN SEKOLAH ====================

  Future<CachedResult<Map<String, dynamic>>> fetchHasilAsesmenSelector() {
    return _offline.fetchJsonWithCache(
      service: BackendService.sismik,
      endpoint: '/guru/hasil-asesmen',
      cacheKey: 'sismik:guru:hasil_asesmen_mapel',
    );
  }

  Future<Map<String, dynamic>> fetchHasilAsesmenRombel(dynamic idMapel) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/hasil-asesmen/rombel',
      queryParameters: {'id_mapel': idMapel},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchHasilAsesmenJenis({
    required String mapel,
    required String rombel,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/hasil-asesmen/jenis',
      queryParameters: {'mapel': mapel, 'rombel': rombel},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchHasilAsesmenSemester({
    required String mapel,
    required String rombel,
    required String jenisAsesmen,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/hasil-asesmen/semester',
      queryParameters: {
        'mapel': mapel,
        'rombel': rombel,
        'jenis_asesmen': jenisAsesmen,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<CachedResult<Map<String, dynamic>>> fetchHasilAsesmenData({
    required String mapel,
    required String rombel,
    required String jenisAsesmen,
    required String semester,
  }) {
    return _offline.fetchJsonWithCache(
      service: BackendService.sismik,
      endpoint: '/guru/hasil-asesmen/data',
      cacheKey: 'sismik:guru:asesmen:$mapel:$rombel:$jenisAsesmen:$semester',
      queryParameters: {
        'mapel': mapel,
        'rombel': rombel,
        'jenis_asesmen': jenisAsesmen,
        'semester': semester,
      },
    );
  }

  Future<Map<String, dynamic>> fetchHasilAsesmenInputManualSiswa({
    required int kegiatanId,
    required dynamic idMapel,
    required dynamic idRombel,
    String tipeRombel = 'reguler',
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/hasil-asesmen/input-manual/siswa',
      queryParameters: {
        'kegiatan_id': kegiatanId,
        'id_mapel': idMapel,
        'id_rombel': idRombel,
        'tipe_rombel': tipeRombel,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> simpanHasilAsesmenManual(
    Map<String, dynamic> payload,
  ) async {
    final res = await _offline.writeWithSync(
      service: BackendService.sismik,
      method: 'POST',
      endpoint: '/guru/hasil-asesmen/input-manual/simpan',
      payload: payload,
      entityKey: 'guru_asesmen_manual:${payload['kegiatan_id'] ?? ''}:${payload['id_rombel'] ?? ''}',
      priority: 4,
    );
    return {
      'success': true,
      'offline_queued': !res.syncedImmediately,
      'message': res.syncedImmediately
          ? 'Nilai manual disimpan.'
          : 'Nilai manual disimpan offline & akan dikirim otomatis saat online.',
    };
  }

  Future<Map<String, dynamic>> updateHasilAsesmenManual({
    required int id,
    required double nilai,
  }) async {
    final res = await _offline.writeWithSync(
      service: BackendService.sismik,
      method: 'POST',
      endpoint: '/guru/hasil-asesmen/update-manual',
      payload: {'id': id, 'nilai': nilai},
      entityKey: 'guru_asesmen_manual_edit:$id',
      priority: 4,
    );
    return {
      'success': true,
      'offline_queued': !res.syncedImmediately,
      'message': res.syncedImmediately
          ? 'Nilai manual berhasil diperbarui.'
          : 'Perubahan nilai disimpan offline & akan dikirim otomatis saat online.',
    };
  }

  // ==================== NILAI RAPORT GURU ====================

  Future<CachedResult<Map<String, dynamic>>> fetchNilaiRaportSelector() {
    return _offline.fetchJsonWithCache(
      service: BackendService.sismik,
      endpoint: '/guru/nilai-raport',
      cacheKey: 'sismik:guru:raport_mapel',
    );
  }

  Future<Map<String, dynamic>> fetchNilaiRaportRombel(
    dynamic idMapel, {
    bool includeCrossTeacher = false,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/nilai-raport/rombel',
      queryParameters: {
        'id_mapel': idMapel,
        'include_cross_teacher': includeCrossTeacher ? 1 : 0,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchNilaiRaportJenisAsesmen({
    required String mapel,
    required List<Map<String, dynamic>> rombels,
  }) async {
    final rombelNames =
        rombels.map((r) => r['nama_rombel']?.toString() ?? '').join(',');
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/nilai-raport/jenis-asesmen',
      queryParameters: {'mapel': mapel, 'rombel': rombelNames},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchNilaiRaportFinalisasiStatus({
    required String mapel,
    required dynamic idMapel,
    required List<Map<String, dynamic>> rombels,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/nilai-raport/finalisasi-status',
      queryParameters: {
        'mapel': mapel,
        'id_mapel': idMapel,
        'rombels': _encodeRombelsQuery(rombels),
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> loadNilaiRaportFinalized({
    required String mapel,
    required dynamic idMapel,
    required List<Map<String, dynamic>> rombels,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/nilai-raport/load-finalized',
      queryParameters: {
        'mapel': mapel,
        'id_mapel': idMapel,
        'rombels': _encodeRombelsQuery(rombels),
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> loadNilaiRaportDraft({
    required String mapel,
    required dynamic idMapel,
    required List<Map<String, dynamic>> rombels,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/nilai-raport/draft',
      queryParameters: {
        'mapel': mapel,
        'id_mapel': idMapel,
        'rombels': _encodeRombelsQuery(rombels),
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> calculateNilaiRaport(
    Map<String, dynamic> payload,
  ) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/nilai-raport/calculate',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> saveNilaiRaportDraft(
    Map<String, dynamic> payload,
  ) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/nilai-raport/draft',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> finalisasiNilaiRaport(
    Map<String, dynamic> payload,
  ) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/nilai-raport/finalisasi',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> ajukanBukaFinalisasiRaport(
    Map<String, dynamic> payload,
  ) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/nilai-raport/ajukan-buka',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchNilaiRaportKompetensi({
    required dynamic idMapel,
    required String mapel,
    required String rombel,
    bool includeCrossTeacher = false,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/nilai-raport/kompetensi',
      queryParameters: {
        'id_mapel': idMapel,
        'mapel': mapel,
        'rombel': rombel,
        if (includeCrossTeacher) 'include_cross_teacher': 1,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> simpanNilaiRaportKompetensi(
    Map<String, dynamic> payload,
  ) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/nilai-raport/kompetensi/simpan',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchNilaiRaportSebelumnya({
    required String nisn,
    required String mapel,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/nilai-raport/nilai-sebelumnya',
      queryParameters: {'nisn': nisn, 'mapel': mapel},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  String _encodeRombelsQuery(List<Map<String, dynamic>> rombels) {
    final list = rombels
        .map(
          (r) =>
              '{"id_rombel":${r['id'] ?? r['id_rombel']},"nama_rombel":"${(r['nama_rombel'] ?? '').toString().replaceAll('"', '\\"')}","tipe_rombel":"${r['tipe_rombel'] ?? 'reguler'}","guru_id":${r['guru_id'] ?? 'null'}}',
        )
        .join(',');
    return '[$list]';
  }

  Future<({bool syncedImmediately, String? clientUuid})> submitPoinIndisipliner({
    required List<int> siswaIds,
    required List<int> butirIds,
    required String tanggal,
    String? keterangan,
    String endpointPrefix = '/guru',
  }) {
    return _offline.writeWithSync(
      service: BackendService.sismik,
      method: 'POST',
      endpoint: '$endpointPrefix/poin/simpan',
      payload: {
        'siswa_ids': siswaIds,
        'butir_ids': butirIds,
        'tanggal': tanggal,
        'keterangan': keterangan,
      },
      entityKey: 'guru_poin:$tanggal',
      priority: 4,
    );
  }

  Future<({bool syncedImmediately, String? clientUuid})> submitCatatanPiket({
    required Map<String, dynamic> payload,
  }) {
    return _offline.writeWithSync(
      service: BackendService.sismik,
      method: 'POST',
      endpoint: '/guru/tugas-tambahan/catatan-piket/store',
      payload: payload,
      entityKey: 'guru_catatan_piket',
      priority: 5,
    );
  }

  // ==================== TUGAS TAMBAHAN & TURUNANNYA ====================

  Future<Map<String, dynamic>> fetchTugasTambahanOverview() async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>('/guru/tugas-tambahan');
    return resp.data ?? const <String, dynamic>{};
  }

  // --- Ekstrakurikuler ---
  Future<Map<String, dynamic>> fetchAnggotaEkskul(int ekstraId) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/tugas-tambahan/anggota-ekskul',
      queryParameters: {'id': ekstraId},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateNilaiEkskul({
    required int anggotaId,
    required String? nilai,
  }) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/tugas-tambahan/ekskul-update-nilai',
      data: {'anggota_id': anggotaId, 'nilai': nilai},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> cariSiswaEkskul({
    required int ekstraId,
    String search = '',
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/tugas-tambahan/ekskul-cari-siswa',
      queryParameters: {'id': ekstraId, 'search': search},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> tambahAnggotaEkskul({
    required int ekstraId,
    required List<int> siswaIds,
  }) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/tugas-tambahan/ekskul-tambah-anggota',
      data: {'ekstrakurikuler_id': ekstraId, 'siswa_ids': siswaIds},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> hapusAnggotaEkskul(int anggotaId) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/tugas-tambahan/ekskul-hapus-anggota',
      data: {'anggota_id': anggotaId},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  // --- Koordinator Ekstrakurikuler ---
  Future<Map<String, dynamic>> fetchKoordinatorEkstra({
    String? tahun,
    String? semester,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/tugas-tambahan/koordinator-ekstra',
      queryParameters: {
        if (tahun != null && tahun.isNotEmpty) 'tahun': tahun,
        if (semester != null && semester.isNotEmpty) 'semester': semester,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> storeKoordinatorEkstra(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/tugas-tambahan/koordinator-ekstra/store',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateKoordinatorEkstra(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/tugas-tambahan/koordinator-ekstra/update',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> hapusKoordinatorEkstra(int id) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/tugas-tambahan/koordinator-ekstra/hapus',
      data: {'id': id},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  // --- Wali Kelas (Anggota Rombel, Catatan, Batch, Rekap, Kenaikan) ---
  Future<Map<String, dynamic>> fetchAnggotaRombel(int rombelId) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/tugas-tambahan/anggota-rombel',
      queryParameters: {'id': rombelId},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchCatatanWaliKelas({
    required int siswaId,
    required int rombelId,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/tugas-tambahan/catatan-wali-kelas',
      queryParameters: {'siswa_id': siswaId, 'rombel_id': rombelId},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> simpanCatatanWaliKelas(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/tugas-tambahan/catatan-wali-kelas/simpan',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> simpanBatchCatatanWaliKelas(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/tugas-tambahan/catatan-wali-kelas/simpan-batch',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> hapusCatatanWaliKelas(int id) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/tugas-tambahan/catatan-wali-kelas/hapus',
      data: {'id': id},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> simpanRekapKetidakhadiran(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/tugas-tambahan/catatan-wali-kelas/rekap-ketidakhadiran',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> resetRekapKetidakhadiran({
    required int siswaId,
    required int rombelId,
  }) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/tugas-tambahan/catatan-wali-kelas/reset-rekap-ketidakhadiran',
      data: {'siswa_id': siswaId, 'rombel_id': rombelId},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> simpanKenaikanKelas(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/tugas-tambahan/catatan-wali-kelas/kenaikan-kelas',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchDetailSiswa(int siswaId) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/tugas-tambahan/detail-siswa/$siswaId',
    );
    return resp.data ?? const <String, dynamic>{};
  }

  // --- Guru Wali (Siswa Bimbingan & Catatan) ---
  Future<Map<String, dynamic>> fetchSiswaBimbingan() async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/tugas-tambahan/siswa-bimbingan',
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchCatatanGuruWali(int siswaId) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/tugas-tambahan/catatan-guru-wali/$siswaId',
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> storeCatatanGuruWali(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/tugas-tambahan/catatan-guru-wali',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateCatatanGuruWali(int id, Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.put<Map<String, dynamic>>(
      '/guru/tugas-tambahan/catatan-guru-wali/$id',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> deleteCatatanGuruWali(int id) async {
    final resp = await _clients.sismik.delete<Map<String, dynamic>>(
      '/guru/tugas-tambahan/catatan-guru-wali/$id',
    );
    return resp.data ?? const <String, dynamic>{};
  }

  // --- Piket KBM ---
  Future<Map<String, dynamic>> fetchCatatanPiket() async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/tugas-tambahan/catatan-piket',
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> saveCatatanPiketOnline(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/tugas-tambahan/catatan-piket/store',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  // --- Prestasi Siswa ---
  Future<Map<String, dynamic>> fetchListPrestasi({
    required String type,
    required int sourceId,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/tugas-tambahan/prestasi',
      queryParameters: {'type': type, 'source_id': sourceId},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchPrestasiSiswaOptions({
    required String type,
    required int sourceId,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/tugas-tambahan/prestasi/siswa-options',
      queryParameters: {'type': type, 'source_id': sourceId},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> inputPrestasiOnline(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/tugas-tambahan/input-prestasi',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updatePrestasiOnline(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/tugas-tambahan/prestasi/update',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> hapusPrestasiOnline(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/tugas-tambahan/prestasi/hapus',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  // --- Ajang Talenta ---
  Future<Map<String, dynamic>> fetchKoordinatorAjang(String pathSegment) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/tugas-tambahan/$pathSegment',
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchPesertaAjang(int ajangId) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/tugas-tambahan/peserta-ajang',
      queryParameters: {'id': ajangId},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  // ==================== CP - TP & RPP ====================

  Future<Map<String, dynamic>> fetchCptpIndex() async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>('/guru/cptp');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> storeCapaian(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/cptp/capaian',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateCapaian(int id, Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.put<Map<String, dynamic>>(
      '/guru/cptp/capaian/$id',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> deleteCapaian(int id) async {
    final resp = await _clients.sismik.delete<Map<String, dynamic>>('/guru/cptp/capaian/$id');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> storeTujuan(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/cptp/tujuan',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateTujuan(int id, Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.put<Map<String, dynamic>>(
      '/guru/cptp/tujuan/$id',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> toggleValidasiTujuan(int id) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/cptp/tujuan/$id/validasi',
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> deleteTujuan(int id) async {
    final resp = await _clients.sismik.delete<Map<String, dynamic>>('/guru/cptp/tujuan/$id');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchRppIndex() async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>('/guru/rpp');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> cariRppReferensi({
    String q = '',
    String mapel = '',
    String fase = '',
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/rpp/cari',
      queryParameters: {
        if (q.isNotEmpty) 'q': q,
        if (mapel.isNotEmpty) 'mapel': mapel,
        if (fase.isNotEmpty) 'fase': fase,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> salinRppReferensi({
    required int rppId,
    required int rombelId,
  }) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/rpp/$rppId/salin',
      data: {'rombel_id': rombelId},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchRppMapelOptions() async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>('/guru/rpp/mapel-options');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchRppRombelOptions(int idMapel) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/rpp/rombel-options',
      queryParameters: {'id_mapel': idMapel},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchRppCapaianList({
    required int mapelId,
    required String fase,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/rpp/capaian-list',
      queryParameters: {'mata_pelajaran_id': mapelId, 'fase': fase},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchRppTujuanList(int cpId) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/rpp/tujuan-list',
      queryParameters: {'capaian_pembelajaran_id': cpId},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> generateRppAi(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/rpp/generate-ai',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchRppCetakLink(int id) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/rpp/$id/cetak-link',
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchGuruRekapSholat({
    String? rombel,
    String sesi = 'semua',
    String? dari,
    String? sampai,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/sholat/rekap',
      queryParameters: {
        if (rombel != null && rombel.isNotEmpty) 'rombel': rombel,
        'sesi': sesi,
        if (dari != null && dari.isNotEmpty) 'dari': dari,
        if (sampai != null && sampai.isNotEmpty) 'sampai': sampai,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> storeRpp(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/rpp',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateRpp(int id, Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.put<Map<String, dynamic>>(
      '/guru/rpp/$id',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> deleteRpp(int id) async {
    final resp = await _clients.sismik.delete<Map<String, dynamic>>('/guru/rpp/$id');
    return resp.data ?? const <String, dynamic>{};
  }

  // ==================== GURU BK ====================

  Future<Map<String, dynamic>> fetchGuruBkDashboard() async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>('/guru-bk/dashboard');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkSiswaBimbingan({
    String search = '',
    String tingkat = '',
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru-bk/siswa-bimbingan',
      queryParameters: {
        if (search.isNotEmpty) 'search': search,
        if (tingkat.isNotEmpty) 'tingkat': tingkat,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkCatatanBimbingan({String? nisn, int? siswaId}) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru-bk/catatan-bimbingan',
      queryParameters: {
        if (nisn != null && nisn.isNotEmpty) 'nisn': nisn,
        if (siswaId != null) 'siswa_id': siswaId,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkSemuaCatatan({
    String status = '',
    String search = '',
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru-bk/semua-catatan',
      queryParameters: {
        if (status.isNotEmpty && status != 'Semua') 'status': status,
        if (search.isNotEmpty) 'search': search,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkRekapStatus(String status) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>('/guru-bk/rekap-status/$status');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> storeBkCatatan(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>('/guru-bk/catatan-bimbingan', data: payload);
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> storeBkCatatanMulti(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>('/guru-bk/catatan-bimbingan/multi', data: payload);
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateBkCatatan(int id, Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.put<Map<String, dynamic>>('/guru-bk/catatan-bimbingan/$id', data: payload);
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> deleteBkCatatan(int id) async {
    final resp = await _clients.sismik.delete<Map<String, dynamic>>('/guru-bk/catatan-bimbingan/$id');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkPanggilanOrtu() async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>('/guru-bk/panggilan-ortu');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> storeBkPanggilanOrtu(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>('/guru-bk/panggilan-ortu', data: payload);
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateBkPanggilanOrtu(int id, Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.put<Map<String, dynamic>>('/guru-bk/panggilan-ortu/$id', data: payload);
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> deleteBkPanggilanOrtu(int id) async {
    final resp = await _clients.sismik.delete<Map<String, dynamic>>('/guru-bk/panggilan-ortu/$id');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkPelanggaran() async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>('/guru-bk/pelanggaran');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> storeBkPelanggaran(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>('/guru-bk/pelanggaran', data: payload);
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateBkPelanggaran(int id, Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.put<Map<String, dynamic>>('/guru-bk/pelanggaran/$id', data: payload);
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> deleteBkPelanggaran(int id) async {
    final resp = await _clients.sismik.delete<Map<String, dynamic>>('/guru-bk/pelanggaran/$id');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> searchBkSiswa(String q) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru-bk/search-siswa',
      queryParameters: {'q': q},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkJurnalHarian({String? from, String? to}) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru-bk/jurnal-harian',
      queryParameters: {
        if (from != null && from.isNotEmpty) 'from': from,
        if (to != null && to.isNotEmpty) 'to': to,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkJurnalManual() async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>('/guru-bk/jurnal-manual');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> storeBkJurnalManual(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>('/guru-bk/jurnal-manual', data: payload);
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateBkJurnalManual(int id, Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.put<Map<String, dynamic>>('/guru-bk/jurnal-manual/$id', data: payload);
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> deleteBkJurnalManual(int id) async {
    final resp = await _clients.sismik.delete<Map<String, dynamic>>('/guru-bk/jurnal-manual/$id');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkRiwayatAkademik({String? nisn, int? siswaId}) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru-bk/riwayat-akademik',
      queryParameters: {
        if (nisn != null && nisn.isNotEmpty) 'nisn': nisn,
        if (siswaId != null) 'siswa_id': siswaId,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkRekapRaport({
    String? angkatan,
    String? rombel,
    int? semesterKe,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru-bk/rekap-nilai-raport',
      queryParameters: {
        if (angkatan != null && angkatan.isNotEmpty) 'angkatan': angkatan,
        if (rombel != null && rombel.isNotEmpty) 'rombel': rombel,
        if (semesterKe != null && semesterKe > 0) 'semester_ke': semesterKe,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkRekapTka({
    String? angkatan,
    String? rombel,
    String? mapel,
    String? search,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru-bk/rekap-tka',
      queryParameters: {
        if (angkatan != null && angkatan.isNotEmpty) 'angkatan': angkatan,
        if (rombel != null && rombel.isNotEmpty) 'rombel': rombel,
        if (mapel != null && mapel.isNotEmpty) 'mapel': mapel,
        if (search != null && search.isNotEmpty) 'search': search,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkPotensiKuliah({
    String? angkatan,
    String? rombel,
    String? search,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru-bk/potensi-kuliah',
      queryParameters: {
        if (angkatan != null && angkatan.isNotEmpty) 'angkatan': angkatan,
        if (rombel != null && rombel.isNotEmpty) 'rombel': rombel,
        if (search != null && search.isNotEmpty) 'search': search,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkPotensiKuliahDetail(int siswaId) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>('/guru-bk/potensi-kuliah/$siswaId');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> toggleBkEligible(int siswaId) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>('/guru-bk/potensi-kuliah/$siswaId/eligible');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> saveBkValidasi(int siswaId, Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>('/guru-bk/potensi-kuliah/$siswaId/validasi', data: payload);
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> resetBkValidasi(int siswaId) async {
    final resp = await _clients.sismik.delete<Map<String, dynamic>>('/guru-bk/potensi-kuliah/$siswaId/validasi');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkCekPresensi({int? idRombel, String? tanggal}) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru-bk/cek-presensi',
      queryParameters: {
        if (idRombel != null) 'id_rombel': idRombel,
        if (tanggal != null && tanggal.isNotEmpty) 'tanggal': tanggal,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateBkCekPresensi(int presensiId, String status) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru-bk/cek-presensi/update',
      data: {'presensi_id': presensiId, 'status': status},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkPengaduan() async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>('/guru-bk/pengaduan');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateBkPengaduan(int id, Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>('/guru-bk/pengaduan/$id', data: payload);
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkFormulir() async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>('/guru-bk/formulir');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkFormulirShow(int id) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru-bk/formulir/show',
      queryParameters: {'id': id},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> submitBkFormulir(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>('/guru-bk/formulir/submit', data: payload);
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkTugasTambahan() async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>('/guru-bk/tugas-tambahan');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkSiswaWali() async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>('/guru-bk/siswa-wali');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkCatatanGuruWali(int siswaId) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>('/guru-bk/catatan-guru-wali/$siswaId');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> storeBkCatatanGuruWali(Map<String, dynamic> payload) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>('/guru-bk/catatan-guru-wali', data: payload);
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> deleteBkCatatanGuruWali(int id) async {
    final resp = await _clients.sismik.delete<Map<String, dynamic>>('/guru-bk/catatan-guru-wali/$id');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkKoordinatorEkstra() async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>('/guru-bk/koordinator-ekstra');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchBkAnggotaEkstra(int id) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>('/guru-bk/anggota-ekstra/$id');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateBkEkskulNilai(int id, String nilai) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru-bk/ekskul-update-nilai',
      data: {'id': id, 'nilai': nilai},
    );
    return resp.data ?? const <String, dynamic>{};
  }
}

final sismikRepositoryProvider = Provider<SismikRepository>((ref) {
  return SismikRepository(
    ref.watch(offlineRepositoryProvider),
    ref.watch(apiClientsProvider),
    ref.watch(teacherBootstrapProvider.notifier),
    ref.watch(sholatOfflineServiceProvider),
  );
});
