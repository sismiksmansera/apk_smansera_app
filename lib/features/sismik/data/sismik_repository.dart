import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/api_config.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/sync/sync_engine.dart';
import '../../auth/presentation/auth_controller.dart';

final offlineRepositoryProvider = Provider<OfflineRepository>((ref) {
  return OfflineRepository(
    db: ref.watch(appDatabaseProvider),
    clients: ref.watch(apiClientsProvider),
    connectivity: ref.watch(connectivityServiceProvider),
    syncEngine: ref.watch(syncEngineProvider.notifier),
  );
});

class SismikRepository {
  SismikRepository(this._offline, this._clients);

  final OfflineRepository _offline;
  final dynamic _clients;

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

  Future<Map<String, dynamic>> fetchSholatToken(String sesi) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/siswa/sholat/token',
      queryParameters: {'sesi': sesi},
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

  // ==================== PETUGAS SHOLAT ====================

  Future<Map<String, dynamic>> fetchPetugasSholatStatus() async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>('/sholat/petugas/status');
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> prosesScanSholat(String qr) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/sholat/petugas/scan',
      data: {'qr': qr},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  // ==================== GURU ====================

  Future<CachedResult<Map<String, dynamic>>> fetchGuruSection(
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

  Future<Map<String, dynamic>> fetchPresensiRekapData({
    required dynamic idRombel,
    required String mapel,
  }) async {
    final res = await _offline.fetchJsonWithCache(
      service: BackendService.sismik,
      endpoint: '/guru/presensi-selector/rekap-data',
      cacheKey: 'sismik:guru:rekap:$idRombel:$mapel',
      queryParameters: {'id_rombel': idRombel, 'mapel': mapel},
    );
    return res.data;
  }

  Future<Map<String, dynamic>> fetchPresensiDetailSiswa({
    required int siswaId,
    required dynamic idRombel,
    required String mapel,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/presensi-selector/detail-siswa',
      queryParameters: {
        'siswa_id': siswaId,
        'id_rombel': idRombel,
        'mapel': mapel,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updatePresensiStatus({
    required int presensiId,
    required String status,
  }) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/presensi-selector/update-presensi',
      data: {'presensi_id': presensiId, 'status': status},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> fetchJpUntukTanggal({
    required dynamic idRombel,
    required String mapel,
    required String tanggal,
  }) async {
    final resp = await _clients.sismik.get<dynamic>(
      '/guru/presensi/jp-untuk-tanggal',
      queryParameters: {
        'id_rombel': idRombel,
        'mapel': mapel,
        'tanggal': tanggal,
      },
    );
    final raw = resp.data is List ? resp.data as List : const [];
    return raw.whereType<Map<String, dynamic>>().toList();
  }

  Future<Map<String, dynamic>> fetchDataPresensiTanggal({
    required dynamic idRombel,
    required String mapel,
    required String tanggal,
    required String jam,
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/presensi/data-untuk-tanggal',
      queryParameters: {
        'id_rombel': idRombel,
        'mapel': mapel,
        'tanggal': tanggal,
        'jam': jam,
      },
    );
    return resp.data ?? const <String, dynamic>{};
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
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/input-penilaian/siswa-list',
      queryParameters: {
        'id_rombel': idRombel,
        'nama_mapel': namaMapel,
        'tipe_rombel': tipeRombel,
      },
    );
    return resp.data ?? const <String, dynamic>{};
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
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/penilaian/sesi',
      queryParameters: {'mapel': mapel, 'nama_rombel': namaRombel},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchSesiDetail({
    required dynamic idRombel,
    required String mapel,
    required String namaRombel,
    required String tanggal,
    String? materi,
    String tipeRombel = 'reguler',
  }) async {
    final resp = await _clients.sismik.get<Map<String, dynamic>>(
      '/guru/penilaian/sesi/detail',
      queryParameters: {
        'id_rombel': idRombel,
        'mapel': mapel,
        'nama_rombel': namaRombel,
        'tanggal': tanggal,
        'materi': materi ?? '',
        'tipe_rombel': tipeRombel,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateSesiNilai(
    Map<String, dynamic> payload,
  ) async {
    final resp = await _clients.sismik.post<Map<String, dynamic>>(
      '/guru/penilaian/sesi/update',
      data: payload,
    );
    return resp.data ?? const <String, dynamic>{};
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

  Future<({bool syncedImmediately, String? clientUuid})> submitPoinIndisipliner({
    required List<int> siswaIds,
    required List<int> butirIds,
    required String tanggal,
    String? keterangan,
  }) {
    return _offline.writeWithSync(
      service: BackendService.sismik,
      method: 'POST',
      endpoint: '/guru/poin/simpan',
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
}

final sismikRepositoryProvider = Provider<SismikRepository>((ref) {
  return SismikRepository(
    ref.watch(offlineRepositoryProvider),
    ref.watch(apiClientsProvider),
  );
});
