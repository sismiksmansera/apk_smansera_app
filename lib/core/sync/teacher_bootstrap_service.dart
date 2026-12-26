import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../config/api_config.dart';
import '../database/app_database.dart';
import '../network/api_client.dart';
import '../network/connectivity_service.dart';
import '../utils/app_clock.dart';
import 'sync_engine.dart';

class BootstrapSyncState {
  const BootstrapSyncState({
    this.isDownloading = false,
    this.isReady = false,
    this.lastSyncedAt,
    this.jadwalCount = 0,
    this.rombelCount = 0,
    this.error,
  });

  final bool isDownloading;
  final bool isReady;
  final DateTime? lastSyncedAt;
  final int jadwalCount;
  final int rombelCount;
  final String? error;

  BootstrapSyncState copyWith({
    bool? isDownloading,
    bool? isReady,
    DateTime? lastSyncedAt,
    int? jadwalCount,
    int? rombelCount,
    String? error,
    bool clearError = false,
  }) {
    return BootstrapSyncState(
      isDownloading: isDownloading ?? this.isDownloading,
      isReady: isReady ?? this.isReady,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      jadwalCount: jadwalCount ?? this.jadwalCount,
      rombelCount: rombelCount ?? this.rombelCount,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class TeacherBootstrapService extends StateNotifier<BootstrapSyncState> {
  TeacherBootstrapService({
    required this.db,
    required this.clients,
    required this.connectivity,
  }) : super(const BootstrapSyncState());

  final AppDatabase db;
  final ApiClientBundle clients;
  final ConnectivityService connectivity;

  static const cacheKey = 'sismik:guru:bootstrap_pack';
  static const _hariNames = <int, String>{
    DateTime.monday: 'Senin',
    DateTime.tuesday: 'Selasa',
    DateTime.wednesday: 'Rabu',
    DateTime.thursday: 'Kamis',
    DateTime.friday: 'Jumat',
    DateTime.saturday: 'Sabtu',
    DateTime.sunday: 'Minggu',
  };

  /// Tarik paket data mengajar guru dari server (1 request ringan) jika belum ada / kadaluwarsa.
  Future<bool> syncIfNeeded({bool force = false}) async {
    if (state.isDownloading) return false;

    final existing = await db.getCache(cacheKey);
    if (!force && existing != null) {
      final age = DateTime.now().difference(existing.updatedAt);
      if (age.inHours < 6 && existing.dataJson.contains('"presensi_by_key"')) {
        _markReadyFromJson(existing.dataJson, existing.updatedAt);
        return true;
      }
    }

    final online = await connectivity.isOnline();
    if (!online) {
      if (existing != null) {
        _markReadyFromJson(existing.dataJson, existing.updatedAt);
        return true;
      }
      return false;
    }

    state = state.copyWith(isDownloading: true, clearError: true);
    try {
      final resp =
          await clients.sismik.get<Map<String, dynamic>>('/guru/sync/bootstrap');
      final data = resp.data;
      if (data == null || data.isEmpty) {
        state = state.copyWith(isDownloading: false);
        return false;
      }

      AppClock.syncFromPayload(data['effective_time']);

      final encoded = jsonEncode(data);
      await db.putCache(
        cacheKey: cacheKey,
        service: BackendService.sismik.name,
        dataJson: encoded,
      );

      // Isi cache selector mapel & rombel agar halaman presensi & nilai langsung siap offline.
      final mapelList = data['mapel_list'] as List? ?? const [];
      final periodik = data['periodik'];
      final selectorPayload = jsonEncode({
        'success': true,
        'mapel_list': mapelList,
        if (periodik != null) 'periodik': periodik,
      });
      await db.putCache(
        cacheKey: 'sismik:guru:presensi_mapel',
        service: BackendService.sismik.name,
        dataJson: selectorPayload,
      );
      await db.putCache(
        cacheKey: 'sismik:guru:nilai_mapel',
        service: BackendService.sismik.name,
        dataJson: selectorPayload,
      );

      final rombelByMapel = data['rombel_by_mapel'];
      if (rombelByMapel is Map) {
        for (final entry in rombelByMapel.entries) {
          final rp = jsonEncode({
            'success': true,
            'rombel_list': entry.value,
          });
          await db.putCache(
            cacheKey: 'sismik:guru:presensi_rombel:${entry.key}',
            service: BackendService.sismik.name,
            dataJson: rp,
          );
          await db.putCache(
            cacheKey: 'sismik:guru:nilai_rombel:${entry.key}',
            service: BackendService.sismik.name,
            dataJson: rp,
          );
        }
      }

      final jadwal = (data['jadwal'] as List? ?? const []);
      final siswaByKey = (data['siswa_by_key'] as Map? ?? const {});
      state = state.copyWith(
        isDownloading: false,
        isReady: true,
        lastSyncedAt: DateTime.now(),
        jadwalCount: jadwal.length,
        rombelCount: siswaByKey.keys.where((k) => !'$k'.contains(':')).length,
      );
      return true;
    } catch (e) {
      if (existing != null) {
        _markReadyFromJson(existing.dataJson, existing.updatedAt);
      } else {
        state = state.copyWith(
          isDownloading: false,
          error: ApiClientBundle.extractErrorMessage(e),
        );
      }
      return false;
    }
  }

  void _markReadyFromJson(String rawJson, DateTime updatedAt) {
    try {
      final map = jsonDecode(rawJson) as Map<String, dynamic>;
      final jadwal = (map['jadwal'] as List? ?? const []);
      final siswaByKey = (map['siswa_by_key'] as Map? ?? const {});
      state = state.copyWith(
        isDownloading: false,
        isReady: true,
        lastSyncedAt: updatedAt,
        jadwalCount: jadwal.length,
        rombelCount: siswaByKey.keys.where((k) => !'$k'.contains(':')).length,
      );
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> _readPack() async {
    final row = await db.getCache(cacheKey);
    if (row == null) return null;
    try {
      return jsonDecode(row.dataJson) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  bool _slotActiveOnDate(Map<String, dynamic> slot, String dateStr) {
    final mulai = slot['tanggal_mulai']?.toString();
    final akhir = slot['tanggal_akhir']?.toString();
    if (mulai != null && mulai.isNotEmpty && dateStr.compareTo(mulai) < 0) {
      return false;
    }
    if (akhir != null && akhir.isNotEmpty && dateStr.compareTo(akhir) > 0) {
      return false;
    }
    return true;
  }

  bool _jamBersambung(
    Map<String, dynamic> jamSetting,
    int sebelum,
    int sesudah,
  ) {
    if (sesudah != sebelum + 1) return false;
    final s1 = jamSetting['$sebelum'];
    final s2 = jamSetting['$sesudah'];
    final selesai = s1 is Map ? s1['selesai']?.toString() : null;
    final mulai = s2 is Map ? s2['mulai']?.toString() : null;
    if (selesai == null ||
        selesai.isEmpty ||
        mulai == null ||
        mulai.isEmpty) {
      return true;
    }
    return selesai.substring(0, selesai.length >= 5 ? 5 : selesai.length) ==
        mulai.substring(0, mulai.length >= 5 ? 5 : mulai.length);
  }

  List<List<int>> _splitConsecutiveRanges(
    List<int> jamList,
    Map<String, dynamic> jamSetting,
  ) {
    if (jamList.isEmpty) return const [];
    final sorted = [...jamList]..sort();
    final ranges = <List<int>>[];
    var current = <int>[sorted.first];
    for (var i = 1; i < sorted.length; i++) {
      if (_jamBersambung(jamSetting, sorted[i - 1], sorted[i])) {
        current.add(sorted[i]);
      } else {
        ranges.add(current);
        current = <int>[sorted[i]];
      }
    }
    ranges.add(current);
    return ranges;
  }

  Future<Set<String>> _pendingPresensiKeys() async {
    final pending = await db.getPendingQueue();
    final keys = <String>{};
    for (final item in pending) {
      if (item.entityKey != null && item.entityKey!.startsWith('guru_presensi:')) {
        keys.add(item.entityKey!);
      }
    }
    return keys;
  }

  /// Menandai slot jadwal di dashboard sebagai sudah presensi jika ada di antrean offline.
  Future<Map<String, dynamic>> overlayPendingPresensiOnDashboard(
    Map<String, dynamic> dash,
  ) async {
    final pendingKeys = await _pendingPresensiKeys();
    if (pendingKeys.isEmpty) return dash;
    final dateStr = dash['tanggal']?.toString() ?? AppClock.todayStr();
    final rawList = dash['jadwal_per_mapel_rombel'];
    if (rawList is! List) return dash;

    var sudahCount = 0;
    final updated = <Map<String, dynamic>>[];
    for (final item in rawList) {
      if (item is! Map) continue;
      final m = Map<String, dynamic>.from(item);
      final key = 'guru_presensi:${m['id_rombel']}:$dateStr:${m['jam_ke']}';
      if (pendingKeys.contains(key)) {
        m['sudah_presensi'] = true;
      }
      if (m['sudah_presensi'] == true) sudahCount++;
      updated.add(m);
    }

    final copy = Map<String, dynamic>.from(dash);
    copy['jadwal_per_mapel_rombel'] = updated;
    if (copy['stats'] is Map) {
      final st = Map<String, dynamic>.from(copy['stats'] as Map);
      st['sudah_presensi'] = sudahCount;
      copy['stats'] = st;
    }
    return copy;
  }

  /// Menghitung jadwal dashboard hari ini secara lokal dari bootstrap pack (saat offline).
  Future<Map<String, dynamic>?> buildOfflineDashboard(String dateStr) async {
    final pack = await _readPack();
    if (pack == null) return null;
    final dt = DateTime.tryParse(dateStr) ?? AppClock.now();
    final hari = _hariNames[dt.weekday] ?? 'Senin';
    final jamSetting = (pack['jam_setting'] is Map)
        ? Map<String, dynamic>.from(pack['jam_setting'] as Map)
        : const <String, dynamic>{};
    final jadwalRaw = (pack['jadwal'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((s) =>
            s['hari']?.toString().toLowerCase() == hari.toLowerCase() &&
            _slotActiveOnDate(s, dateStr))
        .toList();

    final grouped = <String, Map<String, dynamic>>{};
    for (final s in jadwalRaw) {
      final key = '${s['id_rombel']}-${s['id_mapel']}';
      grouped.putIfAbsent(key, () => {
            'id_rombel': s['id_rombel'],
            'nama_rombel': s['nama_rombel'],
            'nama_mapel': s['nama_mapel'],
            'jam_list': <int>[],
          });
      final jp = (s['jam_ke'] as num?)?.toInt();
      if (jp != null) {
        (grouped[key]!['jam_list'] as List<int>).add(jp);
      }
    }

    final pendingKeys = await _pendingPresensiKeys();
    final result = <Map<String, dynamic>>[];
    var totalJam = 0;
    var sudahCount = 0;

    for (final g in grouped.values) {
      final ranges =
          _splitConsecutiveRanges(g['jam_list'] as List<int>, jamSetting);
      for (final range in ranges) {
        final jamKeParam = range.join(',');
        final entityKey = 'guru_presensi:${g['id_rombel']}:$dateStr:$jamKeParam';
        final sudah = pendingKeys.contains(entityKey);
        if (sudah) sudahCount++;
        totalJam += range.length;
        final s1 = jamSetting['${range.first}'];
        final s2 = jamSetting['${range.last}'];
        result.add({
          'id_rombel': g['id_rombel'],
          'nama_rombel': g['nama_rombel'],
          'nama_mapel': g['nama_mapel'],
          'jam_list': range,
          'jam_ke': jamKeParam,
          'waktu_mulai': s1 is Map ? s1['mulai'] : null,
          'waktu_selesai': s2 is Map ? s2['selesai'] : null,
          'sudah_presensi': sudah,
          'sudah_penilaian': false,
          'sudah_izin': false,
        });
      }
    }

    return {
      'success': true,
      'offline_computed': true,
      'periodik': pack['periodik'],
      'tanggal': dateStr,
      'hari': hari,
      'is_testing': AppClock.isTesting,
      'jam_setting': jamSetting,
      'jadwal_per_mapel_rombel': result,
      'stats': {
        'jumlah_kelas': result.length,
        'total_jam': totalJam,
        'sudah_presensi': sudahCount,
        'persentase_presensi':
            result.isNotEmpty ? ((sudahCount / result.length) * 100).round() : 0,
      },
    };
  }

  /// Menghitung daftar tanggal aktif kelas/mapel secara lokal saat offline.
  Future<({List<String> tanggal, Map<String, Map<String, dynamic>> detail})?>
      getTanggalAktifOffline({
    required dynamic idRombel,
    required String mapel,
    required String min,
    required String max,
  }) async {
    final pack = await _readPack();
    if (pack == null) return null;
    final slots = (pack['jadwal'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((s) =>
            '${s['id_rombel']}' == '$idRombel' &&
            (s['nama_mapel']?.toString().toLowerCase() == mapel.toLowerCase()))
        .toList();
    if (slots.isEmpty) return null;

    final start = DateTime.tryParse(min);
    final end = DateTime.tryParse(max);
    if (start == null || end == null) return null;

    final dates = <String>[];
    final detail = <String, Map<String, dynamic>>{};
    final fmt = DateFormat('yyyy-MM-dd');

    for (var d = start; !d.isAfter(end); d = d.add(const Duration(days: 1))) {
      final dStr = fmt.format(d);
      final hari = _hariNames[d.weekday] ?? '';
      final matched = slots
          .where((s) =>
              s['hari']?.toString().toLowerCase() == hari.toLowerCase() &&
              _slotActiveOnDate(s, dStr))
          .toList();
      if (matched.isNotEmpty) {
        dates.add(dStr);
        detail[dStr] = {
          'hari': hari,
          'jp_count': matched.length,
          'offline': true,
        };
      }
    }
    return (tanggal: dates, detail: detail);
  }

  /// Menghitung slot JP untuk tanggal tertentu secara lokal saat offline.
  Future<List<Map<String, dynamic>>?> getJpUntukTanggalOffline({
    required dynamic idRombel,
    required String mapel,
    required String tanggal,
  }) async {
    final pack = await _readPack();
    if (pack == null) return null;
    final dt = DateTime.tryParse(tanggal);
    if (dt == null) return null;
    final hari = _hariNames[dt.weekday] ?? '';
    final jamSetting = (pack['jam_setting'] is Map)
        ? Map<String, dynamic>.from(pack['jam_setting'] as Map)
        : const <String, dynamic>{};

    final jamList = (pack['jadwal'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((s) =>
            '${s['id_rombel']}' == '$idRombel' &&
            s['nama_mapel']?.toString().toLowerCase() == mapel.toLowerCase() &&
            s['hari']?.toString().toLowerCase() == hari.toLowerCase() &&
            _slotActiveOnDate(s, tanggal))
        .map((s) => (s['jam_ke'] as num?)?.toInt())
        .whereType<int>()
        .toList();

    if (jamList.isEmpty) return const [];
    final ranges = _splitConsecutiveRanges(jamList, jamSetting);
    final pendingKeys = await _pendingPresensiKeys();

    return ranges.map((r) {
      final jamKe = r.join(',');
      final s1 = jamSetting['${r.first}'];
      final s2 = jamSetting['${r.last}'];
      final mulai = s1 is Map ? s1['mulai']?.toString() : null;
      final selesai = s2 is Map ? s2['selesai']?.toString() : null;
      final waktu = (mulai != null &&
              mulai.length >= 5 &&
              selesai != null &&
              selesai.length >= 5)
          ? '${mulai.substring(0, 5)} - ${selesai.substring(0, 5)}'
          : null;
      final entityKey = 'guru_presensi:$idRombel:$tanggal:$jamKe';
      return <String, dynamic>{
        'jam_ke': jamKe,
        'jam_list': r,
        'label': waktu != null ? 'JP $jamKe ($waktu)' : 'JP $jamKe',
        'waktu_mulai': mulai,
        'waktu_selesai': selesai,
        'sudah_presensi': pendingKeys.contains(entityKey),
      };
    }).toList();
  }

  /// Mengambil daftar siswa rombel dari bootstrap pack saat offline.
  Future<List<Map<String, dynamic>>?> getSiswaOffline({
    required dynamic idRombel,
    String mapel = '',
  }) async {
    final pack = await _readPack();
    if (pack == null) return null;
    final siswaByKey = pack['siswa_by_key'];
    if (siswaByKey is! Map) return null;
    final exactKey = '$idRombel:$mapel';
    final raw = siswaByKey[exactKey] ?? siswaByKey['$idRombel'];
    if (raw is! List) return null;
    return raw.whereType<Map<String, dynamic>>().toList();
  }

  /// Mengambil status presensi lokal yang tersimpan di antrean offline (jika ada).
  Future<Map<String, String>> getPendingPresensiMap({
    required dynamic idRombel,
    required String tanggal,
    required String jamKe,
  }) async {
    final pending = await db.getPendingQueue();
    final targetKey = 'guru_presensi:$idRombel:$tanggal:$jamKe';
    final result = <String, String>{};
    for (final item in pending) {
      if (item.entityKey == targetKey) {
        try {
          final payload = jsonDecode(item.payloadJson) as Map<String, dynamic>;
          final data = payload['data'] as List? ?? const [];
          for (final row in data) {
            if (row is Map) {
              final k = (row['nisn'] ?? row['siswa_id'])?.toString();
              final st = row['presensi']?.toString();
              if (k != null && st != null) result[k] = st;
            }
          }
        } catch (_) {}
      }
    }
    return result;
  }

  String _formatTanggalId(String raw) {
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    const bulan = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
    ];
    final hari = _hariNames[dt.weekday] ?? '';
    return '$hari, ${dt.day.toString().padLeft(2, '0')} ${bulan[dt.month - 1]} ${dt.year}';
  }

  /// Menyusun daftar riwayat presensi satu siswa saat offline (dari bootstrap + antrean lokal).
  Future<List<Map<String, dynamic>>> getDetailPresensiSiswaOffline({
    required int siswaId,
    required dynamic idRombel,
    required String mapel,
  }) async {
    final pack = await _readPack();
    final detail = <Map<String, dynamic>>[];
    final pendingUpdates = <int, String>{};

    final pending = await db.getPendingQueue();
    for (final item in pending) {
      if (item.entityKey != null &&
          item.entityKey!.startsWith('guru_presensi_update:')) {
        try {
          final p = jsonDecode(item.payloadJson) as Map<String, dynamic>;
          final pid = (p['presensi_id'] as num?)?.toInt();
          final st = p['status']?.toString();
          if (pid != null && st != null) pendingUpdates[pid] = st;
        } catch (_) {}
      }
    }

    if (pack != null) {
      final presensiByKey = pack['presensi_by_key'];
      if (presensiByKey is Map) {
        final key = '$idRombel:$mapel';
        final bySiswa = presensiByKey[key];
        if (bySiswa is Map) {
          final list = bySiswa['$siswaId'];
          if (list is List) {
            for (final raw in list) {
              if (raw is! Map) continue;
              final pid = (raw['id'] as num?)?.toInt();
              final tgl = raw['tgl']?.toString() ?? '';
              final st = (pid != null && pendingUpdates.containsKey(pid))
                  ? pendingUpdates[pid]!
                  : (raw['st']?.toString() ?? '-');
              detail.add({
                'id': pid,
                'tanggal_presensi': tgl,
                'tanggal_format': _formatTanggalId(tgl),
                'presensi': st,
                'mata_pelajaran': mapel,
                'guru_pengajar': raw['guru']?.toString() ?? '-',
                'nama_rombel': raw['rb']?.toString() ?? '-',
                'jam_ke_str': raw['jam']?.toString() ?? '-',
                'is_empty': false,
              });
            }
          }
        }
      }
    }

    // Tambahkan presensi baru dari antrean offline yang belum terkirim ke server
    final prefix = 'guru_presensi:$idRombel:';
    for (final item in pending) {
      if (item.entityKey == null || !item.entityKey!.startsWith(prefix)) continue;
      try {
        final p = jsonDecode(item.payloadJson) as Map<String, dynamic>;
        if (p['mata_pelajaran']?.toString() != mapel) continue;
        final tgl = p['tanggal']?.toString() ?? '';
        final jamKe = p['jam_ke']?.toString() ?? '-';
        final rows = p['data'] as List? ?? const [];
        for (final row in rows) {
          if (row is! Map) continue;
          final rowSid = (row['siswa_id'] as num?)?.toInt();
          if (rowSid != siswaId) continue;
          detail.add({
            'id': null,
            'tanggal_presensi': tgl,
            'tanggal_format': '${_formatTanggalId(tgl)} (Menunggu Sync)',
            'presensi': row['presensi']?.toString() ?? 'H',
            'mata_pelajaran': mapel,
            'guru_pengajar': 'Offline Queue',
            'nama_rombel': '-',
            'jam_ke_str': 'Jam ke-$jamKe',
            'is_empty': false,
          });
        }
      } catch (_) {}
    }

    detail.sort((a, b) => (a['tanggal_presensi']?.toString() ?? '')
        .compareTo(b['tanggal_presensi']?.toString() ?? ''));
    return detail;
  }

  /// Menyusun rekap presensi seluruh siswa rombel saat offline (dari bootstrap + antrean lokal).
  Future<List<Map<String, dynamic>>?> getRekapPresensiOffline({
    required dynamic idRombel,
    required String mapel,
  }) async {
    final siswaList = await getSiswaOffline(idRombel: idRombel, mapel: mapel);
    if (siswaList == null) return null;

    final rows = <Map<String, dynamic>>[];
    for (final s in siswaList) {
      final sid = (s['siswa_id'] ?? s['id'] as num?)?.toInt() ?? 0;
      final detail = sid > 0
          ? await getDetailPresensiSiswaOffline(
              siswaId: sid,
              idRombel: idRombel,
              mapel: mapel,
            )
          : const <Map<String, dynamic>>[];

      var hadir = 0, dispen = 0, izin = 0, sakit = 0, alfa = 0, bolos = 0;
      for (final d in detail) {
        switch (d['presensi']?.toString().trim().toUpperCase()) {
          case 'H':
            hadir++;
            break;
          case 'D':
            dispen++;
            break;
          case 'I':
            izin++;
            break;
          case 'S':
            sakit++;
            break;
          case 'A':
            alfa++;
            break;
          case 'B':
            bolos++;
            break;
        }
      }
      final total = detail.length;
      final pct = total > 0 ? (((hadir + dispen) / total) * 100).round() : 0;
      final warna = total == 0
          ? 'warning'
          : pct >= 75
              ? 'success'
              : pct >= 50
                  ? 'warning'
                  : 'danger';

      rows.add({
        'siswa_id': sid,
        'nisn': s['nisn'],
        'nis': s['nis'],
        'nama': s['nama'] ?? '-',
        'initials': s['initials'] ?? 'S',
        'foto_exists': false,
        'foto_path': '',
        'total_presensi': total,
        'persentase': pct,
        'warna_kartu': warna,
        'hadir': hadir,
        'dispen': dispen,
        'izin': izin,
        'sakit': sakit,
        'alfa': alfa,
        'bolos': bolos,
        'offline': true,
      });
    }
    return rows;
  }

  void clear() {
    state = const BootstrapSyncState();
  }
}

final teacherBootstrapProvider =
    StateNotifierProvider<TeacherBootstrapService, BootstrapSyncState>((ref) {
  return TeacherBootstrapService(
    db: ref.watch(appDatabaseProvider),
    clients: ref.watch(apiClientsProvider),
    connectivity: ref.watch(connectivityServiceProvider),
  );
});
