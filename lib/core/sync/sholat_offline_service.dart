import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../config/api_config.dart';
import '../database/app_database.dart';
import '../network/api_client.dart';
import '../network/connectivity_service.dart';
import '../utils/app_clock.dart';
import 'sync_engine.dart';

/// Pure-Dart SHA-256 & HMAC-SHA256 (RFC 6234 / RFC 2104) tanpa dependensi eksternal.
String _sha256Bytes(List<int> data) {
  const k = <int>[
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
    0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
    0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
    0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
    0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
    0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];

  int rotr(int x, int n) => ((x & 0xffffffff) >>> n) | ((x << (32 - n)) & 0xffffffff);

  final bitLen = data.length * 8;
  final padded = List<int>.from(data)..add(0x80);
  while ((padded.length % 64) != 56) {
    padded.add(0);
  }
  for (var i = 56; i >= 0; i -= 8) {
    padded.add((bitLen >> i) & 0xff);
  }

  var h0 = 0x6a09e667;
  var h1 = 0xbb67ae85;
  var h2 = 0x3c6ef372;
  var h3 = 0xa54ff53a;
  var h4 = 0x510e527f;
  var h5 = 0x9b05688c;
  var h6 = 0x1f83d9ab;
  var h7 = 0x5be0cd19;

  final w = List<int>.filled(64, 0);
  for (var i = 0; i < padded.length; i += 64) {
    for (var j = 0; j < 16; j++) {
      final off = i + j * 4;
      w[j] = ((padded[off] << 24) |
              (padded[off + 1] << 16) |
              (padded[off + 2] << 8) |
              padded[off + 3]) &
          0xffffffff;
    }
    for (var j = 16; j < 64; j++) {
      final s0 = rotr(w[j - 15], 7) ^ rotr(w[j - 15], 18) ^ (w[j - 15] >>> 3);
      final s1 = rotr(w[j - 2], 17) ^ rotr(w[j - 2], 19) ^ (w[j - 2] >>> 10);
      w[j] = (w[j - 16] + s0 + w[j - 7] + s1) & 0xffffffff;
    }

    var a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, h = h7;
    for (var j = 0; j < 64; j++) {
      final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
      final ch = (e & f) ^ ((~e & 0xffffffff) & g);
      final temp1 = (h + s1 + ch + k[j] + w[j]) & 0xffffffff;
      final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final temp2 = (s0 + maj) & 0xffffffff;

      h = g;
      g = f;
      f = e;
      e = (d + temp1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (temp1 + temp2) & 0xffffffff;
    }

    h0 = (h0 + a) & 0xffffffff;
    h1 = (h1 + b) & 0xffffffff;
    h2 = (h2 + c) & 0xffffffff;
    h3 = (h3 + d) & 0xffffffff;
    h4 = (h4 + e) & 0xffffffff;
    h5 = (h5 + f) & 0xffffffff;
    h6 = (h6 + g) & 0xffffffff;
    h7 = (h7 + h) & 0xffffffff;
  }

  final words = [h0, h1, h2, h3, h4, h5, h6, h7];
  return words.map((v) => v.toRadixString(16).padLeft(8, '0')).join();
}

List<int> _sha256Raw(List<int> data) {
  final hex = _sha256Bytes(data);
  return [
    for (var i = 0; i < hex.length; i += 2)
      int.parse(hex.substring(i, i + 2), radix: 16),
  ];
}

String hmacSha256Hex(String key, String message) {
  List<int> keyBytes = utf8.encode(key);
  if (keyBytes.length > 64) {
    keyBytes = _sha256Raw(keyBytes);
  }
  final paddedKey = List<int>.filled(64, 0);
  for (var i = 0; i < keyBytes.length; i++) {
    paddedKey[i] = keyBytes[i];
  }

  final oPad = List<int>.generate(64, (i) => paddedKey[i] ^ 0x5c);
  final iPad = List<int>.generate(64, (i) => paddedKey[i] ^ 0x36);

  final inner = _sha256Raw([...iPad, ...utf8.encode(message)]);
  return _sha256Bytes([...oPad, ...inner]);
}

class SholatOfflineService {
  SholatOfflineService({
    required this.db,
    required this.clients,
    required this.connectivity,
    required this.syncEngine,
  });

  final AppDatabase db;
  final ApiClientBundle clients;
  final ConnectivityService connectivity;
  final SyncEngine syncEngine;

  static const siswaKartuKey = 'sismik:siswa:sholat_kartu';
  static const petugasBootstrapKey = 'sismik:sholat:petugas_bootstrap';
  static const petugasStatusKey = 'sismik:sholat:petugas_status';
  static const int bucketSeconds = 300;
  static const Map<String, String> _sesiKode = {
    'duha': 'd',
    'dzuhur': 'z',
    'jumat': 'j',
    'halangan': 'h',
  };
  static const Map<String, String> _kodeToSesi = {
    'd': 'duha',
    'z': 'dzuhur',
    'j': 'jumat',
    'h': 'halangan',
  };

  /// Tarik kartu sholat siswa (berisi jadwal sesi + `qr_secret` personal).
  Future<Map<String, dynamic>?> syncSiswaKartu({bool force = false}) async {
    final existing = await db.getCache(siswaKartuKey);
    if (!force && existing != null) {
      final age = DateTime.now().difference(existing.updatedAt);
      if (age.inHours < 6) {
        try {
          return jsonDecode(existing.dataJson) as Map<String, dynamic>;
        } catch (_) {}
      }
    }

    final online = await connectivity.isOnline();
    if (!online) {
      if (existing != null) {
        try {
          return jsonDecode(existing.dataJson) as Map<String, dynamic>;
        } catch (_) {}
      }
      return null;
    }

    try {
      final resp =
          await clients.sismik.get<Map<String, dynamic>>('/siswa/sholat/kartu');
      final data = resp.data;
      if (data != null && data.isNotEmpty) {
        AppClock.syncFromPayload(data['effective_time']);
        await db.putCache(
          cacheKey: siswaKartuKey,
          service: BackendService.sismik.name,
          dataJson: jsonEncode(data),
        );
        return data;
      }
    } catch (_) {
      if (existing != null) {
        try {
          return jsonDecode(existing.dataJson) as Map<String, dynamic>;
        } catch (_) {}
      }
    }
    return null;
  }

  Future<Map<String, dynamic>?> getCachedSiswaKartu() async {
    final row = await db.getCache(siswaKartuKey);
    if (row == null) return null;
    try {
      final raw = jsonDecode(row.dataJson) as Map<String, dynamic>;
      return _refreshKartuStatusesForToday(raw);
    } catch (_) {
      return null;
    }
  }

  /// Jika cache kartu berasal dari hari lain atau jam berganti, hitung ulang status sesi dari jam_mulai/jam_selesai lokal.
  Map<String, dynamic> _refreshKartuStatusesForToday(Map<String, dynamic> raw) {
    final now = AppClock.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final isSameDate = raw['tanggal']?.toString() == todayStr;
    final kartu = raw['kartu'];
    if (kartu is! Map) return raw;
    final sesi = kartu['sesi'];
    if (sesi is! Map) return raw;

    final updatedSesi = <String, dynamic>{};
    sesi.forEach((key, val) {
      if (val is Map) {
        final m = Map<String, dynamic>.from(val);
        final currentSt = m['status']?.toString();
        final bolehHitung =
            !isSameDate || currentSt == 'belum_mulai' || currentSt == 'aktif';
        if (bolehHitung &&
            currentSt != 'nonaktif' &&
            currentSt != 'tidak_diatur' &&
            currentSt != 'libur') {
          if (isSameDate &&
              (currentSt == 'hadir' || currentSt == 'halangan')) {
            updatedSesi['$key'] = m;
            return;
          }
          final jamMulai = m['jam_mulai']?.toString();
          final jamSelesai = m['jam_selesai']?.toString();
          if (jamMulai != null &&
              jamSelesai != null &&
              jamMulai.length >= 5 &&
              jamSelesai.length >= 5) {
            m['status'] = _computeSessionStatus(jamMulai, jamSelesai, now, 0);
          }
        }
        updatedSesi['$key'] = m;
      }
    });

    final copy = Map<String, dynamic>.from(raw);
    final kartuCopy = Map<String, dynamic>.from(kartu);
    kartuCopy['sesi'] = updatedSesi;
    copy['kartu'] = kartuCopy;
    copy['tanggal'] = todayStr;
    return copy;
  }

  String _computeSessionStatus(
    String jamMulai,
    String jamSelesai,
    DateTime now,
    int graceMinutes,
  ) {
    final p1 = jamMulai.split(':');
    final p2 = jamSelesai.split(':');
    if (p1.length < 2 || p2.length < 2) return 'tidak_diatur';
    final start = DateTime(
      now.year,
      now.month,
      now.day,
      int.tryParse(p1[0]) ?? 0,
      int.tryParse(p1[1]) ?? 0,
    );
    final end = DateTime(
      now.year,
      now.month,
      now.day,
      int.tryParse(p2[0]) ?? 0,
      int.tryParse(p2[1]) ?? 0,
    ).add(Duration(minutes: graceMinutes));

    if (now.isBefore(start)) return 'belum_mulai';
    if (now.isAfter(end)) return 'selesai';
    return 'aktif';
  }

  /// Generate token QR dinamis 5-menit secara lokal saat offline (`SHLO.{id}.{Ymd}.{kode}.{bucket}.{sig}`).
  Map<String, dynamic> generateOfflineToken({
    required int siswaId,
    required String qrSecret,
    required String sesi,
    String? sesiSelesai,
  }) {
    final kode = _sesiKode[sesi];
    if (kode == null || qrSecret.isEmpty) {
      return {
        'status': 'error',
        'pesan': 'Kunci QR offline belum tersedia. Hubungkan internet sekali terlebih dahulu.',
      };
    }
    final now = AppClock.now();
    final ts = now.millisecondsSinceEpoch ~/ 1000;
    final bucket = ts ~/ bucketSeconds;
    final sisaDetik = math.max(1, bucketSeconds - (ts % bucketSeconds));
    final ymd = DateFormat('yyyyMMdd').format(now);
    final sig = hmacSha256Hex(qrSecret, '$siswaId|$ymd|$kode|$bucket')
        .substring(0, 24);
    final qr = 'SHLO.$siswaId.$ymd.$kode.$bucket.$sig';

    return {
      'status': 'aktif',
      'qr': qr,
      'sisa_detik': sisaDetik,
      'offline': true,
      if (sesiSelesai != null) 'sesi_selesai': sesiSelesai,
    };
  }

  // ==================== PETUGAS SCAN OFFLINE ====================

  /// Tarik data siswa muslim aktif & konfigurasi sesi untuk petugas scan (1 request ringan).
  Future<Map<String, dynamic>?> syncPetugasBootstrap({bool force = false}) async {
    final existing = await db.getCache(petugasBootstrapKey);
    if (!force && existing != null) {
      final age = DateTime.now().difference(existing.updatedAt);
      if (age.inHours < 6) {
        try {
          return jsonDecode(existing.dataJson) as Map<String, dynamic>;
        } catch (_) {}
      }
    }

    final online = await connectivity.isOnline();
    if (!online) {
      if (existing != null) {
        try {
          return jsonDecode(existing.dataJson) as Map<String, dynamic>;
        } catch (_) {}
      }
      return null;
    }

    try {
      final resp = await clients.sismik
          .get<Map<String, dynamic>>('/sholat/petugas/bootstrap');
      final data = resp.data;
      if (data != null && data.isNotEmpty) {
        AppClock.syncFromPayload(data['effective_time']);
        await db.putCache(
          cacheKey: petugasBootstrapKey,
          service: BackendService.sismik.name,
          dataJson: jsonEncode(data),
        );
        return data;
      }
    } catch (_) {
      if (existing != null) {
        try {
          return jsonDecode(existing.dataJson) as Map<String, dynamic>;
        } catch (_) {}
      }
    }
    return null;
  }

  Future<void> cachePetugasStatus(Map<String, dynamic> data) async {
    AppClock.syncFromDashboard(data);
    await db.putCache(
      cacheKey: petugasStatusKey,
      service: BackendService.sismik.name,
      dataJson: jsonEncode(data),
    );
  }

  Future<Map<String, dynamic>?> getCachedPetugasStatus() async {
    final row = await db.getCache(petugasStatusKey);
    if (row == null) return null;
    try {
      return jsonDecode(row.dataJson) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> getCachedPetugasBootstrap() async {
    final row = await db.getCache(petugasBootstrapKey);
    if (row == null) return null;
    try {
      return jsonDecode(row.dataJson) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Bangun status petugas scan saat offline dari bootstrap cache + antrean lokal.
  Future<Map<String, dynamic>?> buildOfflinePetugasStatus() async {
    final boot = await getCachedPetugasBootstrap();
    final statusCache = await getCachedPetugasStatus();
    if (boot == null &&
        (statusCache == null || statusCache['is_petugas'] != true)) {
      return null;
    }
    final now = AppClock.now();
    final tanggal = DateFormat('yyyy-MM-dd').format(now);
    final grace = (boot?['toleransi_menit'] as num?)?.toInt() ??
        (statusCache?['toleransi_menit'] as num?)?.toInt() ??
        0;
    final rawSesi = boot?['sesi_config'] ?? statusCache?['sesi_info'];
    final sesiConfig = rawSesi is Map
        ? Map<String, dynamic>.from(rawSesi)
        : const <String, dynamic>{};

    final sesiInfo = <String, dynamic>{};
    sesiConfig.forEach((kode, raw) {
      if (raw is! Map) return;
      final m = Map<String, dynamic>.from(raw);
      if (kode == 'jumat' && now.weekday != DateTime.friday) return;
      final aktif = m['aktif'] == true;
      if (kode == 'halangan' && !aktif) return;
      final jm = m['jam_mulai']?.toString();
      final js = m['jam_selesai']?.toString();
      final st = !aktif
          ? 'nonaktif'
          : (jm != null && js != null
              ? _computeSessionStatus(jm, js, now, grace)
              : 'tidak_diatur');
      sesiInfo['$kode'] = {
        ...m,
        'status': st,
        'hanya_putri': kode == 'dzuhur' && now.weekday == DateTime.friday,
        'hadir': 0,
      };
    });

    final pending = await db.getPendingQueue();
    final siswaList = (boot?['siswa_list'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final siswaById = {for (final s in siswaList) '${s['id']}': s};

    final riwayatPending = <Map<String, dynamic>>[];
    for (final item in pending) {
      if (item.entityKey != null &&
          (item.entityKey!.startsWith('sholat_scan:') ||
              item.entityKey!.startsWith('sholat_manual:'))) {
        final parts = item.entityKey!.split(':');
        if (item.entityKey!.startsWith('sholat_manual:') && parts.length >= 3) {
          final sid = parts[1];
          final sesi = parts[2];
          final s = siswaById[sid];
          final cfg = sesiInfo[sesi];
          if (cfg is Map) {
            cfg['hadir'] = ((cfg['hadir'] as num?)?.toInt() ?? 0) + 1;
          }
          riwayatPending.add({
            'nama': s?['nama'] ?? 'Siswa #$sid',
            'rombel': s?['rombel'] ?? '-',
            'sesi_label': (cfg is Map ? cfg['label'] : null) ?? sesi,
            'metode': 'manual (antrean offline)',
            'waktu_scan': DateFormat('HH:mm').format(item.createdAt),
          });
          continue;
        }
        if (parts.length >= 4 && parts[2] == tanggal) {
          final sid = parts[1];
          final sesi = parts[3];
          final s = siswaById[sid];
          final cfg = sesiInfo[sesi];
          if (cfg is Map) {
            cfg['hadir'] = ((cfg['hadir'] as num?)?.toInt() ?? 0) + 1;
          }
          riwayatPending.add({
            'nama': s?['nama'] ?? 'Siswa #$sid',
            'rombel': s?['rombel'] ?? '-',
            'sesi_label': (cfg is Map ? cfg['label'] : null) ?? sesi,
            'metode': 'qr (antrean offline)',
            'waktu_scan': DateFormat('HH:mm').format(item.createdAt),
          });
        }
      }
    }

    return {
      'success': true,
      'offline': true,
      'bootstrap_missing': boot == null,
      'is_petugas': true,
      'boleh_manual_lewat_waktu':
          (boot?['boleh_manual_lewat_waktu'] ??
                  statusCache?['boleh_manual_lewat_waktu']) ==
              true,
      'boleh_halangan':
          (boot?['boleh_halangan'] ?? statusCache?['boleh_halangan']) == true,
      'toleransi_menit': grace,
      'tanggal': tanggal,
      'hari_ini_label': DateFormat('EEEE, d MMMM yyyy').format(now),
      'is_jumat': now.weekday == DateTime.friday,
      'sesi_info': sesiInfo,
      'riwayat_hari_ini': riwayatPending,
    };
  }

  /// Validasi QR secara lokal saat offline, lalu simpan ke antrean `SyncEngine`.
  Future<Map<String, dynamic>> processOfflineScan(String qrRaw) async {
    final trimmed = qrRaw.trim();
    final parts = trimmed.split('.');
    if (parts.length != 6 ||
        (parts[0] != 'SHL1' && parts[0] != 'SHLO')) {
      return {
        'status': 'error',
        'pesan': 'QR tidak dikenali. Pastikan memindai QR presensi sholat siswa.',
      };
    }

    final siswaId = int.tryParse(parts[1]);
    final ymd = parts[2];
    final kode = parts[3];
    final bucket = int.tryParse(parts[4]);
    final sesi = _kodeToSesi[kode];

    if (siswaId == null || bucket == null || sesi == null) {
      return {'status': 'error', 'pesan': 'Format QR sholat tidak valid.'};
    }

    final now = AppClock.now();
    final todayYmd = DateFormat('yyyyMMdd').format(now);
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    if (ymd != todayYmd) {
      return {'status': 'error', 'pesan': 'QR bukan untuk hari ini.'};
    }

    final ts = now.millisecondsSinceEpoch ~/ 1000;
    final currentBucket = ts ~/ bucketSeconds;
    if (bucket > currentBucket || bucket < currentBucket - 1) {
      return {
        'status': 'error',
        'pesan':
            'QR sudah kedaluwarsa. Minta siswa menampilkan QR terbaru (berganti tiap 5 menit).',
      };
    }

    final boot = await getCachedPetugasBootstrap();
    final statusCache = boot == null ? await getCachedPetugasStatus() : null;
    if (boot == null &&
        (statusCache == null || statusCache['is_petugas'] != true)) {
      return {
        'status': 'error',
        'pesan':
            'Data siswa offline belum tersedia. Hubungkan ke internet sekali untuk sinkronisasi.',
      };
    }

    final siswaList = (boot?['siswa_list'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final siswa = siswaList.cast<Map<String, dynamic>?>().firstWhere(
          (s) => (s?['id'] as num?)?.toInt() == siswaId,
          orElse: () => null,
        );
    if (boot != null && siswa == null) {
      return {
        'status': 'error',
        'pesan': 'Siswa tidak ditemukan dalam daftar presensi sholat aktif.',
      };
    }
    final siswaInfo = siswa ??
        <String, dynamic>{
          'id': siswaId,
          'nama': 'Siswa #$siswaId',
          'rombel': '-',
        };

    final grace = (boot?['toleransi_menit'] as num?)?.toInt() ??
        (statusCache?['toleransi_menit'] as num?)?.toInt() ??
        0;
    final rawSesi = boot?['sesi_config'] ?? statusCache?['sesi_info'];
    final sesiConfig = rawSesi is Map
        ? Map<String, dynamic>.from(rawSesi)
        : const <String, dynamic>{};
    final sesiItem = sesiConfig[sesi] is Map
        ? Map<String, dynamic>.from(sesiConfig[sesi] as Map)
        : null;
    final sesiLabel = sesiItem?['label']?.toString() ?? sesi.toUpperCase();

    if (sesiItem == null || sesiItem['aktif'] != true) {
      return {'status': 'error', 'pesan': '$sesiLabel sedang dinonaktifkan.'};
    }

    final jm = sesiItem['jam_mulai']?.toString();
    final js = sesiItem['jam_selesai']?.toString();
    if (jm != null && js != null) {
      final st = _computeSessionStatus(jm, js, now, grace);
      if (st == 'belum_mulai') {
        return {'status': 'error', 'pesan': '$sesiLabel belum dimulai ($jm).'};
      }
      if (st == 'selesai') {
        return {'status': 'error', 'pesan': '$sesiLabel sudah berakhir ($js).'};
      }
    }

    final entityKey = 'sholat_scan:$siswaId:$todayStr:$sesi';
    final pending = await db.getPendingQueue();
    if (pending.any((item) => item.entityKey == entityKey)) {
      return {
        'status': 'duplikat',
        'pesan': '${siswaInfo['nama']} sudah dipindai (menunggu sinkronisasi).',
        'siswa': siswaInfo,
        'sesi_label': sesiLabel,
      };
    }

    await syncEngine.enqueue(
      service: BackendService.sismik,
      method: 'POST',
      endpoint: '/sholat/petugas/scan',
      payload: {
        'qr': trimmed,
        'scanned_at': DateFormat('yyyy-MM-dd HH:mm:ss').format(now),
        'scanned_ts': ts,
      },
      entityKey: entityKey,
      priority: 1,
    );

    return {
      'status': 'ok',
      'offline_queued': true,
      'pesan':
          'Scan ${siswaInfo['nama']} tersimpan offline — akan otomatis terkirim saat online.',
      'siswa': siswaInfo,
      'sesi_label': sesiLabel,
    };
  }

  Future<List<Map<String, dynamic>>> cariSiswaOffline(String query) async {
    final boot = await getCachedPetugasBootstrap();
    if (boot == null) return const [];
    final q = query.trim().toLowerCase();
    final list = (boot['siswa_list'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((s) =>
            (s['nama']?.toString().toLowerCase().contains(q) ?? false) ||
            (s['nisn']?.toString().toLowerCase().contains(q) ?? false))
        .take(15)
        .toList();
    return list;
  }
}

final sholatOfflineServiceProvider = Provider<SholatOfflineService>((ref) {
  return SholatOfflineService(
    db: ref.watch(appDatabaseProvider),
    clients: ref.watch(apiClientsProvider),
    connectivity: ref.watch(connectivityServiceProvider),
    syncEngine: ref.watch(syncEngineProvider.notifier),
  );
});
