import 'package:intl/intl.dart';

/// Jam aplikasi terpusat yang tersinkronisasi dengan `EffectiveDateService`
/// di server SISMIK (mendukung Tanggal Testing & Jam Simulasi).
class AppClock {
  AppClock._();

  static Duration _offset = Duration.zero;
  static bool _isTesting = false;
  static bool _synced = false;

  static bool get isTesting => _isTesting;
  static bool get isSynced => _synced;

  /// Waktu efektif "sekarang" di aplikasi (mengikuti tanggal/jam testing jika aktif).
  static DateTime now() {
    final realNow = DateTime.now();
    if (!_synced) return realNow;
    return realNow.add(_offset);
  }

  /// Tanggal efektif tanpa komponen jam (00:00:00).
  static DateTime today() {
    final n = now();
    return DateTime(n.year, n.month, n.day);
  }

  /// Tanggal efektif dalam format `yyyy-MM-dd`.
  static String todayStr() => DateFormat('yyyy-MM-dd').format(now());

  /// Sinkronisasi dari payload `effective_time` (`{now, date, hari, is_testing}`).
  static void syncFromPayload(dynamic payload) {
    if (payload is! Map) return;
    final map = Map<String, dynamic>.from(payload);
    final testing = map['is_testing'] == true ||
        map['is_testing']?.toString().toLowerCase() == 'ya';

    DateTime? serverNow;
    final nowRaw = map['now']?.toString();
    if (nowRaw != null && nowRaw.isNotEmpty) {
      serverNow = DateTime.tryParse(nowRaw)?.toLocal();
    }
    if (serverNow == null) {
      final dateRaw = map['date']?.toString();
      if (dateRaw != null && dateRaw.isNotEmpty) {
        final d = DateTime.tryParse(dateRaw);
        if (d != null) {
          final real = DateTime.now();
          serverNow = DateTime(
            d.year,
            d.month,
            d.day,
            real.hour,
            real.minute,
            real.second,
          );
        }
      }
    }
    if (serverNow == null) return;

    _offset = serverNow.difference(DateTime.now());
    _isTesting = testing;
    _synced = true;
  }

  /// Sinkronisasi dari response dashboard (`/guru/dashboard`, `/siswa/dashboard`, `/guru-bk/dashboard`).
  static void syncFromDashboard(Map<String, dynamic> data) {
    if (data['effective_time'] is Map) {
      syncFromPayload(data['effective_time']);
      return;
    }
    final tgl = data['tanggal']?.toString();
    if (tgl != null && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(tgl)) {
      syncFromPayload({
        'date': tgl,
        'is_testing': data['is_testing'] == true,
      });
    }
  }

  static void reset() {
    _offset = Duration.zero;
    _isTesting = false;
    _synced = false;
  }
}
