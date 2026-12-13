import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/sismik_repository.dart';
import 'guru_penilaian_modals.dart';
import '../../../core/utils/app_clock.dart';

class _StatusMeta {
  final String code;
  final String label;
  final String description;
  final Color color;
  final IconData icon;

  const _StatusMeta({
    required this.code,
    required this.label,
    required this.description,
    required this.color,
    required this.icon,
  });
}

const List<_StatusMeta> _presensiStatusList = [
  _StatusMeta(
    code: 'H',
    label: 'Hadir',
    description: 'Mengikuti pembelajaran penuh',
    color: Color(0xFF059669),
    icon: Icons.check_circle_rounded,
  ),
  _StatusMeta(
    code: 'D',
    label: 'Dispensasi',
    description: 'Tugas sekolah / kegiatan resmi',
    color: Color(0xFF2563EB),
    icon: Icons.verified_user_rounded,
  ),
  _StatusMeta(
    code: 'I',
    label: 'Izin',
    description: 'Berhalangan dengan izin resmi',
    color: Color(0xFF0891B2),
    icon: Icons.info_rounded,
  ),
  _StatusMeta(
    code: 'S',
    label: 'Sakit',
    description: 'Berhalangan karena sakit',
    color: Color(0xFFD97706),
    icon: Icons.healing_rounded,
  ),
  _StatusMeta(
    code: 'A',
    label: 'Alfa',
    description: 'Tanpa keterangan',
    color: Color(0xFFDC2626),
    icon: Icons.cancel_rounded,
  ),
  _StatusMeta(
    code: 'B',
    label: 'Bolos',
    description: 'Meninggalkan jam pelajaran',
    color: Color(0xFF7C3AED),
    icon: Icons.directions_run_rounded,
  ),
];

_StatusMeta _metaForStatus(String code) {
  final upper = code.trim().toUpperCase();
  for (final item in _presensiStatusList) {
    if (item.code == upper) return item;
  }
  return const _StatusMeta(
    code: '-',
    label: 'Kosong',
    description: 'Tidak tercatat',
    color: AppTheme.muted,
    icon: Icons.remove_circle_outline_rounded,
  );
}

const List<String> _hariId = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

const List<String> _bulanId = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

String _formatTanggalId(String ymd) {
  final dt = DateTime.tryParse(ymd);
  if (dt == null) return ymd;
  final hari = _hariId[(dt.weekday - 1).clamp(0, 6)];
  final bln = _bulanId[(dt.month - 1).clamp(0, 11)];
  return '$hari, ${dt.day} $bln ${dt.year}';
}

String _formatShortDate(String ymd) {
  final dt = DateTime.tryParse(ymd);
  if (dt == null) return ymd;
  final bln = _bulanId[(dt.month - 1).clamp(0, 11)];
  return '${dt.day} $bln ${dt.year}';
}

String _formatPeriodeRange(Map<String, dynamic> periode) {
  final m = periode['tanggal_mulai']?.toString() ?? '';
  final a = periode['tanggal_akhir']?.toString() ?? '';
  if (m.isEmpty && a.isEmpty) return '-';
  if (a.isEmpty) return 'Mulai ${_formatShortDate(m)}';
  return '${_formatShortDate(m)} – ${_formatShortDate(a)}';
}

String _formatJamLabel(String raw) {
  final clean = raw.trim();
  if (clean.isEmpty) return '-';
  if (clean.toLowerCase().startsWith('jam')) return clean;
  return 'Jam ke-$clean';
}

/// Halaman utama Presensi Siswa Guru (`/guru/presensi-selector`):
/// 1. Pilih Mata Pelajaran & Rombel via modal Aurora
/// 2. Lihat rekap presensi per siswa & ketuk untuk melihat/mengubah riwayat pertemuan
/// 3. Buka form input presensi baru terintegrasi dengan jadwal JP aktif
class GuruPresensiScreen extends ConsumerStatefulWidget {
  const GuruPresensiScreen({super.key});

  /// Membuka form input presensi langsung untuk kelas, mapel, dan tanggal tertentu.
  static Route<bool> createInputRoute({
    required dynamic idRombel,
    required String namaRombel,
    required String mapel,
    String tipeRombel = 'reguler',
    String? initialDate,
    String? periodLabel,
  }) {
    final now = AppClock.now();
    final minDate =
        now.month >= 7 ? '${now.year}-07-01' : '${now.year}-01-01';
    final maxDate =
        now.month >= 7 ? '${now.year}-12-31' : '${now.year}-06-30';
    return MaterialPageRoute<bool>(
      builder: (_) => _BuatPresensiScreen(
        idRombel: idRombel,
        namaRombel: namaRombel,
        mapel: mapel,
        tipeRombel: tipeRombel,
        minDate: minDate,
        maxDate: maxDate,
        initialDate: initialDate,
        periodLabel: periodLabel,
      ),
    );
  }

  @override
  ConsumerState<GuruPresensiScreen> createState() => _GuruPresensiScreenState();
}

class _GuruPresensiScreenState extends ConsumerState<GuruPresensiScreen> {
  List<Map<String, dynamic>> _mapelList = [];
  List<Map<String, dynamic>> _rombelList = [];
  List<Map<String, dynamic>> _rekapList = [];
  List<Map<String, dynamic>> _periodes = [];
  Map<String, dynamic>? _periodik;

  String _jadwalTanggalStr = DateFormat('yyyy-MM-dd').format(AppClock.now());
  Map<String, dynamic>? _jadwalHariData;
  bool _loadingJadwalHari = false;

  Map<String, dynamic>? _selectedMapel;
  Map<String, dynamic>? _selectedRombel;
  bool _loadingInit = true;
  bool _loadingRombel = false;
  bool _loadingRekap = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMapel();
  }

  (String, String) _semesterDateRange() {
    final minServer = _periodik?['min_date']?.toString();
    final maxServer = _periodik?['max_date']?.toString();
    if (minServer != null &&
        minServer.isNotEmpty &&
        maxServer != null &&
        maxServer.isNotEmpty) {
      return (minServer, maxServer);
    }
    final now = AppClock.now();
    if (now.month >= 7) {
      return ('${now.year}-07-01', '${now.year}-12-31');
    }
    return ('${now.year}-01-01', '${now.year}-06-30');
  }

  Future<void> _loadMapel() async {
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchGuruSection(
            '/guru/presensi-selector',
            'sismik:guru:presensi_mapel',
          );
      final list = (res.data['mapel_list'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final periodesRaw = (res.data['periodes'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final periodikRaw = res.data['periodik'];
      final todayServer = periodikRaw is Map
          ? periodikRaw['today']?.toString()
          : null;
      if (mounted) {
        setState(() {
          _mapelList = list;
          _periodes = periodesRaw;
          if (periodikRaw is Map) {
            _periodik = Map<String, dynamic>.from(periodikRaw);
          }
          if (todayServer != null && todayServer.isNotEmpty) {
            _jadwalTanggalStr = todayServer;
          }
          _loadingInit = false;
        });
        await _loadJadwalTanggal();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadingInit = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _loadJadwalTanggal() async {
    setState(() => _loadingJadwalHari = true);
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .fetchJadwalTanggalPresensi(tanggal: _jadwalTanggalStr);
      if (mounted) {
        setState(() {
          _jadwalHariData = res;
          _loadingJadwalHari = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingJadwalHari = false);
    }
  }

  Future<void> _pickJadwalTanggal() async {
    final range = _semesterDateRange();
    final minDt = DateTime.tryParse(range.$1) ?? DateTime(2024);
    final maxDt = DateTime.tryParse(range.$2) ?? DateTime(2030);
    var initial = DateTime.tryParse(_jadwalTanggalStr) ?? AppClock.now();
    if (initial.isBefore(minDt)) initial = minDt;
    if (initial.isAfter(maxDt)) initial = maxDt;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: minDt,
      lastDate: maxDt,
    );
    if (picked != null && mounted) {
      setState(() {
        _jadwalTanggalStr = DateFormat('yyyy-MM-dd').format(picked);
      });
      await _loadJadwalTanggal();
    }
  }

  Future<void> _pickPeriodeShortcut() async {
    if (_periodes.isEmpty) {
      await _pickJadwalTanggal();
      return;
    }
    final chosen = await showAuroraOptionPickerModal<Map<String, dynamic>>(
      context: context,
      title: 'Periode Jadwal Terdaftar',
      subtitle: 'Pilih periode untuk melihat jadwal aktif pada tanggal mulainya',
      headerIcon: Icons.date_range_rounded,
      accentColor: AppTheme.primary,
      options: _periodes.reversed.map((p) {
        final kode = p['kode']?.toString() ?? '-';
        return AuroraPickerOption<Map<String, dynamic>>(
          value: p,
          label: 'Periode $kode',
          subtitle: _formatPeriodeRange(p),
          icon: Icons.event_note_rounded,
          accentColor: AppTheme.primary,
        );
      }).toList(),
    );
    if (chosen != null && mounted) {
      final mulai = chosen['tanggal_mulai']?.toString();
      if (mulai != null && mulai.length >= 10) {
        setState(() => _jadwalTanggalStr = mulai.substring(0, 10));
        await _loadJadwalTanggal();
      }
    }
  }

  Future<void> _loadRombel(Map<String, dynamic> mapel) async {
    setState(() {
      _selectedMapel = mapel;
      _selectedRombel = null;
      _rombelList = [];
      _rekapList = [];
      _loadingRombel = true;
      _error = null;
    });
    try {
      final idMapel = mapel['id'] ?? mapel['id_mapel'];
      final res = await ref.read(sismikRepositoryProvider).fetchGuruSection(
            '/guru/presensi-selector/rombel',
            'sismik:guru:presensi_rombel:$idMapel',
            query: {'id_mapel': idMapel},
          );
      final list = (res.data['rombel_list'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _rombelList = list;
          _loadingRombel = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadingRombel = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _loadRekap() async {
    if (_selectedMapel == null || _selectedRombel == null) return;
    setState(() {
      _loadingRekap = true;
      _error = null;
    });
    try {
      final idRombel = _selectedRombel!['id'];
      final namaMapel =
          _selectedMapel!['nama_mapel']?.toString() ??
          _selectedMapel!['mapel']?.toString() ??
          '';
      final res = await ref.read(sismikRepositoryProvider).fetchPresensiRekapData(
            idRombel: idRombel,
            mapel: namaMapel,
          );
      final list = (res['data'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _rekapList = list;
          _loadingRekap = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadingRekap = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _openCreatePresensi({
    dynamic idRombel,
    String? namaRombel,
    String? mapel,
    String? tipeRombel,
    String? initialDate,
  }) async {
    final targetRombelId = idRombel ?? _selectedRombel?['id'];
    final targetRombelNama =
        namaRombel ?? _selectedRombel?['nama_rombel']?.toString() ?? '-';
    final targetMapel = mapel ??
        _selectedMapel?['nama_mapel']?.toString() ??
        _selectedMapel?['mapel']?.toString() ??
        '';
    final targetTipe =
        tipeRombel ?? _selectedRombel?['tipe_rombel']?.toString() ?? 'reguler';
    if (targetRombelId == null || targetMapel.isEmpty) return;

    final range = _semesterDateRange();
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _BuatPresensiScreen(
          idRombel: targetRombelId,
          namaRombel: targetRombelNama,
          mapel: targetMapel,
          tipeRombel: targetTipe,
          minDate: range.$1,
          maxDate: range.$2,
          initialDate: initialDate,
          periodLabel: _periodik != null
              ? '${_periodik!['tahun_pelajaran'] ?? ''} • ${_periodik!['semester'] ?? ''}'
              : null,
        ),
      ),
    );
    if (changed == true) {
      _loadRekap();
    }
  }

  Widget _buildJadwalTanggalCard() {
    final periode = _jadwalHariData?['periode'] is Map
        ? Map<String, dynamic>.from(_jadwalHariData!['periode'] as Map)
        : null;
    final slots = (_jadwalHariData?['semua_jadwal_hari'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppTheme.primary.withValues(alpha: 0.2),
        ),
        boxShadow: AppTheme.softShadow(AppTheme.primary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.event_note_rounded,
                  size: 16,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Jadwal Aktif per Tanggal',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.muted,
                      ),
                    ),
                    Text(
                      _formatTanggalId(_jadwalTanggalStr),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                      ),
                    ),
                  ],
                ),
              ),
              if (_periodes.isNotEmpty)
                InkWell(
                  onTap: _pickPeriodeShortcut,
                  borderRadius: BorderRadius.circular(9),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Text(
                      'Periode',
                      style: TextStyle(
                        fontSize: 9.8,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 6),
              InkWell(
                onTap: _pickJadwalTanggal,
                borderRadius: BorderRadius.circular(9),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(
                    Icons.calendar_month_rounded,
                    size: 15,
                    color: AppTheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: periode != null
                  ? const Color(0xFFECFDF5)
                  : const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: periode != null
                    ? AppTheme.emerald.withValues(alpha: 0.3)
                    : const Color(0xFFFDE68A),
              ),
            ),
            child: Text(
              periode != null
                  ? 'Periode ${periode['kode']} (${_formatPeriodeRange(periode)})'
                  : 'Tidak ada periode jadwal aktif pada tanggal ini',
              style: TextStyle(
                fontSize: 9.8,
                fontWeight: FontWeight.w700,
                color: periode != null
                    ? const Color(0xFF065F46)
                    : const Color(0xFFB45309),
              ),
            ),
          ),
          if (_loadingJadwalHari)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Center(
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (slots.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Tidak ada jam mengajar terjadwal untuk Anda pada tanggal ini.',
                style: TextStyle(fontSize: 10, color: AppTheme.muted),
              ),
            )
          else ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: slots.map((s) {
                return InkWell(
                  onTap: () => _openCreatePresensi(
                    idRombel: s['id_rombel'],
                    namaRombel: s['nama_rombel']?.toString(),
                    mapel: s['nama_mapel']?.toString(),
                    tipeRombel: s['tipe_rombel']?.toString() ?? 'reguler',
                    initialDate: _jadwalTanggalStr,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppTheme.emerald.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${s['nama_rombel']} • ${_formatJamLabel(s['jam_text']?.toString() ?? '')}',
                          style: const TextStyle(
                            fontSize: 10.2,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF065F46),
                          ),
                        ),
                        Text(
                          '${s['nama_mapel']} (${s['jam_waktu'] ?? '-'})',
                          style: const TextStyle(
                            fontSize: 9,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openDetailSiswa(Map<String, dynamic> siswa) async {
    if (_selectedMapel == null || _selectedRombel == null) return;
    final namaMapel =
        _selectedMapel!['nama_mapel']?.toString() ??
        _selectedMapel!['mapel']?.toString() ??
        '';
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _DetailPresensiSiswaScreen(
          siswaId:
              (siswa['siswa_id'] as num?)?.toInt() ??
              (siswa['id'] as num).toInt(),
          namaSiswa: siswa['nama']?.toString() ?? '-',
          initials: siswa['initials']?.toString() ?? 'S',
          idRombel: _selectedRombel!['id'],
          namaRombel: _selectedRombel!['nama_rombel']?.toString() ?? '-',
          mapel: namaMapel,
        ),
      ),
    );
    if (changed == true) {
      _loadRekap();
    }
  }

  Color _badgeColor(String? warna) {
    switch (warna) {
      case 'success':
        return const Color(0xFF0D9488);
      case 'warning':
        return const Color(0xFFD97706);
      default:
        return Colors.red.shade700;
    }
  }

  @override
  Widget build(BuildContext context) {
    final mapelLabel =
        _selectedMapel?['nama_mapel']?.toString() ??
        _selectedMapel?['mapel']?.toString();
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Presensi Siswa',
        subtitle: _periodik != null
            ? '${_periodik!['tahun_pelajaran'] ?? ''} • ${_periodik!['semester'] ?? ''}'
            : 'Rekap kelas & input JP aktif',
        gradient: AppTheme.sismikGradient,
      ),
      floatingActionButton: (_selectedMapel != null && _selectedRombel != null)
          ? FloatingActionButton.extended(
              onPressed: _openCreatePresensi,
              backgroundColor: AppTheme.emerald,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.edit_calendar_rounded, size: 17),
              label: const Text(
                'Presensi Baru',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            )
          : null,
      body: _loadingInit
          ? const Center(child: CircularProgressIndicator())
          : ResponsiveBodyFrame(
              child: RefreshIndicator(
                onRefresh: _loadRekap,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 86),
                  children: [
                    _buildJadwalTanggalCard(),
                    Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: AppTheme.emerald.withValues(alpha: 0.2),
                        ),
                        boxShadow: AppTheme.softShadow(AppTheme.emerald),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AuroraPickerField<Map<String, dynamic>>(
                            label: 'Mata Pelajaran',
                            valueText: mapelLabel,
                            placeholder: 'Ketuk untuk memilih mata pelajaran',
                            prefixIcon: Icons.menu_book_rounded,
                            accentColor: AppTheme.primary,
                            currentValue: _selectedMapel,
                            modalTitle: 'Pilih Mata Pelajaran',
                            modalSubtitle: 'Daftar mapel pada jadwal aktif',
                            compact: true,
                            options: _mapelList
                                .map(
                                  (m) => AuroraPickerOption<Map<String, dynamic>>(
                                    value: m,
                                    label:
                                        m['nama_mapel']?.toString() ??
                                        m['mapel']?.toString() ??
                                        '-',
                                    icon: Icons.menu_book_rounded,
                                    accentColor: AppTheme.primary,
                                  ),
                                )
                                .toList(),
                            onSelected: _loadRombel,
                          ),
                          const SizedBox(height: 8),
                          AuroraPickerField<Map<String, dynamic>>(
                            label: _loadingRombel
                                ? 'Memuat Rombel...'
                                : 'Rombel / Kelas',
                            valueText:
                                _selectedRombel?['nama_rombel']?.toString(),
                            placeholder: _selectedMapel == null
                                ? 'Pilih mata pelajaran terlebih dahulu'
                                : 'Ketuk untuk memilih rombel',
                            prefixIcon: Icons.groups_rounded,
                            accentColor: AppTheme.emerald,
                            currentValue: _selectedRombel,
                            modalTitle: 'Pilih Rombel / Kelas',
                            modalSubtitle: mapelLabel,
                            compact: true,
                            enabled: !_loadingRombel && _rombelList.isNotEmpty,
                            options: _rombelList
                                .map(
                                  (r) => AuroraPickerOption<Map<String, dynamic>>(
                                    value: r,
                                    label:
                                        r['nama_rombel']?.toString() ?? '-',
                                    subtitle: r['tipe_rombel']?.toString() ==
                                            'sementara'
                                        ? 'Rombel Sementara'
                                        : 'Rombel Reguler',
                                    icon: Icons.groups_rounded,
                                    accentColor: AppTheme.emerald,
                                  ),
                                )
                                .toList(),
                            onSelected: (v) {
                              setState(() => _selectedRombel = v);
                              _loadRekap();
                            },
                          ),
                          if (_selectedMapel != null &&
                              _selectedRombel != null) ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed:
                                        _loadingRekap ? null : _loadRekap,
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 9,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(11),
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.refresh_rounded,
                                      size: 15,
                                    ),
                                    label: const Text(
                                      'Muat Rekap',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: _openCreatePresensi,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppTheme.emerald,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 9,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(11),
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.edit_calendar_rounded,
                                      size: 15,
                                    ),
                                    label: const Text(
                                      'Presensi Baru',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: Color(0xFF991B1B),
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 13),
                    if (_loadingRekap)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else if (_rekapList.isNotEmpty) ...[
                      ModernSectionHeader(
                        title: 'Rekap Presensi Siswa',
                        subtitle:
                            'Ketuk kartu siswa untuk lihat & koreksi per pertemuan',
                        accentColor: AppTheme.emerald,
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.emerald.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${_rekapList.length} Siswa',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.emerald,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      ..._rekapList.map((s) {
                        final pct =
                            num.tryParse('${s['persentase'] ?? 0}') ?? 0;
                        final color = _badgeColor(s['warna_kartu']?.toString());
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: color.withValues(alpha: 0.22),
                            ),
                            boxShadow: AppTheme.softShadow(color),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(15),
                              onTap: () => _openDetailSiswa(s),
                              child: Padding(
                                padding: const EdgeInsets.all(11),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        PenilaianStudentAvatar(
                                          fotoExists: s['foto_exists'] == true,
                                          fotoPath:
                                              s['foto_path']?.toString() ?? '',
                                          initials:
                                              s['initials']?.toString() ?? 'S',
                                          size: 36,
                                          backgroundColor: color.withValues(
                                            alpha: 0.14,
                                          ),
                                          textColor: color,
                                          borderColor: color.withValues(
                                            alpha: 0.3,
                                          ),
                                          onTap: () =>
                                              showStudentPhotoPreview(context, s),
                                        ),
                                        const SizedBox(width: 9),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                s['nama']?.toString() ?? '-',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 11.8,
                                                  color: AppTheme.ink,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              Text(
                                                'Total ${s['total_presensi'] ?? 0}× pertemuan tercatat',
                                                style: const TextStyle(
                                                  fontSize: 9.8,
                                                  color: AppTheme.muted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: color.withValues(
                                              alpha: 0.12,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            '$pct%',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              color: color,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: (pct.clamp(0, 100)) / 100.0,
                                        minHeight: 4,
                                        backgroundColor: const Color(0xFFF1F5F9),
                                        color: color,
                                      ),
                                    ),
                                    const SizedBox(height: 7),
                                    Wrap(
                                      spacing: 5,
                                      runSpacing: 4,
                                      children: [
                                        _PresensiStatusPill(
                                          code: 'H',
                                          count: s['hadir'] ?? 0,
                                          color: const Color(0xFF059669),
                                        ),
                                        _PresensiStatusPill(
                                          code: 'D',
                                          count: s['dispen'] ?? 0,
                                          color: const Color(0xFF2563EB),
                                        ),
                                        _PresensiStatusPill(
                                          code: 'I',
                                          count: s['izin'] ?? 0,
                                          color: const Color(0xFF0891B2),
                                        ),
                                        _PresensiStatusPill(
                                          code: 'S',
                                          count: s['sakit'] ?? 0,
                                          color: const Color(0xFFD97706),
                                        ),
                                        _PresensiStatusPill(
                                          code: 'A',
                                          count: s['alfa'] ?? 0,
                                          color: const Color(0xFFDC2626),
                                        ),
                                        _PresensiStatusPill(
                                          code: 'B',
                                          count: s['bolos'] ?? 0,
                                          color: const Color(0xFF7C3AED),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ] else if (_selectedRombel != null)
                      const EmptyModernState(
                        icon: Icons.event_available_rounded,
                        title: 'Belum Ada Rekap Presensi',
                        subtitle:
                            'Tekan tombol "Presensi Baru" untuk mulai mencatat kehadiran siswa per JP.',
                        color: AppTheme.emerald,
                      )
                    else
                      const EmptyModernState(
                        icon: Icons.fact_check_outlined,
                        title: 'Pilih Mata Pelajaran & Rombel',
                        subtitle:
                            'Rekap kehadiran dan form input presensi baru akan tersedia setelah rombel dipilih.',
                        color: AppTheme.primary,
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _DetailPresensiSiswaScreen extends ConsumerStatefulWidget {
  const _DetailPresensiSiswaScreen({
    required this.siswaId,
    required this.namaSiswa,
    required this.initials,
    required this.idRombel,
    required this.namaRombel,
    required this.mapel,
  });

  final int siswaId;
  final String namaSiswa;
  final String initials;
  final dynamic idRombel;
  final String namaRombel;
  final String mapel;

  @override
  ConsumerState<_DetailPresensiSiswaScreen> createState() =>
      _DetailPresensiSiswaScreenState();
}

class _DetailPresensiSiswaScreenState
    extends ConsumerState<_DetailPresensiSiswaScreen> {
  bool _loading = true;
  bool _changed = false;
  List<Map<String, dynamic>> _detail = [];
  final Set<int> _updatingIds = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .fetchPresensiDetailSiswa(
            siswaId: widget.siswaId,
            idRombel: widget.idRombel,
            mapel: widget.mapel,
          );
      final list = (res['detail'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _detail = list.reversed.toList();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _pickAndUpdateStatus(Map<String, dynamic> row) async {
    final presensiId = (row['id'] as num?)?.toInt();
    if (presensiId == null || _updatingIds.contains(presensiId)) return;
    final current = row['presensi']?.toString().trim().toUpperCase() ?? '';
    final tgl = row['tanggal_presensi']?.toString() ?? '-';
    final jam = row['jam_ke_str']?.toString() ?? '-';

    final chosen = await showAuroraOptionPickerModal<String>(
      context: context,
      title: 'Pilih Status Presensi',
      subtitle: '${_formatTanggalId(tgl)} • $jam',
      headerIcon: Icons.fact_check_rounded,
      accentColor: AppTheme.emerald,
      currentValue: current,
      searchable: false,
      options: _presensiStatusList
          .map(
            (m) => AuroraPickerOption<String>(
              value: m.code,
              badge: m.code,
              label: m.label,
              subtitle: m.description,
              accentColor: m.color,
            ),
          )
          .toList(),
    );

    if (chosen == null || chosen == current || !mounted) return;

    setState(() => _updatingIds.add(presensiId));
    try {
      await ref.read(sismikRepositoryProvider).updatePresensiStatus(
            presensiId: presensiId,
            status: chosen,
          );
      _changed = true;
      if (mounted) {
        setState(() {
          row['presensi'] = chosen;
          _updatingIds.remove(presensiId);
        });
        final meta = _metaForStatus(chosen);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Presensi ${_formatTanggalId(tgl)} diubah ke ${meta.label} (${meta.code})',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _updatingIds.remove(presensiId));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memperbarui status: $e')),
        );
      }
    }
  }

  Widget _buildSummaryBanner() {
    final counts = <String, int>{
      for (final m in _presensiStatusList) m.code: 0,
    };
    var totalRecorded = 0;
    for (final d in _detail) {
      final isEmpty = d['is_empty'] == true || d['id'] == null;
      if (isEmpty) continue;
      final code = d['presensi']?.toString().trim().toUpperCase() ?? '';
      if (counts.containsKey(code)) {
        counts[code] = (counts[code] ?? 0) + 1;
        totalRecorded++;
      }
    }
    final hadirEffective = (counts['H'] ?? 0) + (counts['D'] ?? 0);
    final pct = totalRecorded > 0 ? (hadirEffective * 100 / totalRecorded) : 0.0;
    final pctColor = pct >= 85
        ? const Color(0xFF059669)
        : (pct >= 70 ? const Color(0xFFD97706) : const Color(0xFFDC2626));

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF065F46), Color(0xFF0F766E), Color(0xFF0E7490)],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F766E).withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.35),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  widget.initials,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.namaSiswa,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      '${widget.mapel} • ${widget.namaRombel} • $totalRecorded pertemuan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${pct.toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: pctColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: (pct.clamp(0, 100)) / 100.0,
              minHeight: 5,
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              color: const Color(0xFF6EE7B7),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 5,
            children: _presensiStatusList.map((m) {
              final count = counts[m.code] ?? 0;
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: count > 0 ? 0.22 : 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.24),
                  ),
                ),
                child: Text(
                  '${m.code}: $count',
                  style: TextStyle(
                    fontSize: 9.8,
                    fontWeight: count > 0 ? FontWeight.w800 : FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: AuroraGlassAppBar(
          title: 'Detail Kehadiran',
          subtitle: '${widget.mapel} • ${widget.namaRombel}',
          gradient: AppTheme.sismikGradient,
          leading: AuroraGlassIconButton(
            icon: Icons.arrow_back_ios_new_rounded,
            onPressed: () => Navigator.of(context).pop(_changed),
          ),
          actions: [
            AuroraGlassIconButton(
              icon: Icons.refresh_rounded,
              tooltip: 'Muat Ulang',
              onPressed: _load,
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Color(0xFFDC2626)),
                      ),
                    ),
                  )
                : ResponsiveBodyFrame(
                    child: _detail.isEmpty
                        ? const EmptyModernState(
                            icon: Icons.history_toggle_off_rounded,
                            title: 'Belum Ada Riwayat Presensi',
                            subtitle:
                                'Pertemuan yang dicatat guru akan muncul di sini.',
                            color: AppTheme.emerald,
                          )
                        : Column(
                            children: [
                              _buildSummaryBanner(),
                              Expanded(
                                child: ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    14,
                                    4,
                                    14,
                                    24,
                                  ),
                                  itemCount: _detail.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 8),
                                  itemBuilder: (_, idx) {
                                    final d = _detail[idx];
                                    final isEmpty =
                                        d['is_empty'] == true ||
                                        d['id'] == null;
                                    final status =
                                        d['presensi']?.toString() ?? '-';
                                    final meta = _metaForStatus(status);
                                    final tgl =
                                        d['tanggal_presensi']?.toString() ??
                                        '-';
                                    final jamStr =
                                        d['jam_ke_str']?.toString() ?? '-';
                                    final presensiId =
                                        (d['id'] as num?)?.toInt();
                                    final updating = presensiId != null &&
                                        _updatingIds.contains(presensiId);
                                    final accent = isEmpty
                                        ? AppTheme.muted
                                        : meta.color;

                                    return Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white
                                            .withValues(alpha: 0.96),
                                        borderRadius: BorderRadius.circular(15),
                                        border: Border.all(
                                          color: accent.withValues(alpha: 0.24),
                                        ),
                                        boxShadow: AppTheme.softShadow(accent),
                                      ),
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          borderRadius:
                                              BorderRadius.circular(15),
                                          onTap: isEmpty
                                              ? null
                                              : () => _pickAndUpdateStatus(d),
                                          child: IntrinsicHeight(
                                            child: Row(
                                              children: [
                                                Container(
                                                  width: 4.5,
                                                  decoration: BoxDecoration(
                                                    color: accent,
                                                    borderRadius:
                                                        const BorderRadius.horizontal(
                                                      left: Radius.circular(15),
                                                    ),
                                                  ),
                                                ),
                                                Expanded(
                                                  child: Padding(
                                                    padding:
                                                        const EdgeInsets.fromLTRB(
                                                      11,
                                                      10,
                                                      11,
                                                      10,
                                                    ),
                                                    child: Row(
                                                      children: [
                                                        Container(
                                                          width: 32,
                                                          height: 32,
                                                          decoration:
                                                              BoxDecoration(
                                                            color: accent
                                                                .withValues(
                                                              alpha: 0.12,
                                                            ),
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                              10,
                                                            ),
                                                          ),
                                                          child: Icon(
                                                            meta.icon,
                                                            size: 16,
                                                            color: accent,
                                                          ),
                                                        ),
                                                        const SizedBox(width: 9),
                                                        Expanded(
                                                          child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                              Row(
                                                                children: [
                                                                  Flexible(
                                                                    child: Text(
                                                                      _formatTanggalId(
                                                                        tgl,
                                                                      ),
                                                                      maxLines:
                                                                          1,
                                                                      overflow:
                                                                          TextOverflow
                                                                              .ellipsis,
                                                                      style:
                                                                          const TextStyle(
                                                                        fontSize:
                                                                            11.5,
                                                                        fontWeight:
                                                                            FontWeight
                                                                                .w700,
                                                                        color: AppTheme.ink,
                                                                      ),
                                                                    ),
                                                                  ),
                                                                  const SizedBox(
                                                                    width: 6,
                                                                  ),
                                                                  Container(
                                                                    padding:
                                                                        const EdgeInsets
                                                                            .symmetric(
                                                                      horizontal:
                                                                          6,
                                                                      vertical:
                                                                          1.5,
                                                                    ),
                                                                    decoration:
                                                                        BoxDecoration(
                                                                      color: const Color(
                                                                        0xFFF1F5F9,
                                                                      ),
                                                                      borderRadius:
                                                                          BorderRadius
                                                                              .circular(
                                                                        6,
                                                                      ),
                                                                    ),
                                                                    child: Text(
                                                                      jamStr,
                                                                      style:
                                                                          const TextStyle(
                                                                        fontSize:
                                                                            9.2,
                                                                        fontWeight:
                                                                            FontWeight
                                                                                .w700,
                                                                        color: AppTheme.muted,
                                                                      ),
                                                                    ),
                                                                  ),
                                                                ],
                                                              ),
                                                              const SizedBox(
                                                                height: 3,
                                                              ),
                                                              Text(
                                                                isEmpty
                                                                    ? 'Pertemuan kosong / belum tercatat'
                                                                    : '${d['guru_pengajar'] ?? '-'} • ${d['nama_rombel'] ?? '-'}',
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                style:
                                                                    const TextStyle(
                                                                  fontSize:
                                                                      9.8,
                                                                  color: AppTheme.muted,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        const SizedBox(width: 8),
                                                        if (isEmpty)
                                                          Container(
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                              horizontal: 8,
                                                              vertical: 4,
                                                            ),
                                                            decoration:
                                                                BoxDecoration(
                                                              color: const Color(
                                                                0xFFF1F5F9,
                                                              ),
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                8,
                                                              ),
                                                            ),
                                                            child: const Text(
                                                              '-',
                                                              style: TextStyle(
                                                                fontSize: 10.5,
                                                                color: AppTheme
                                                                    .muted,
                                                              ),
                                                            ),
                                                          )
                                                        else
                                                          Container(
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                              horizontal: 9,
                                                              vertical: 6,
                                                            ),
                                                            decoration:
                                                                BoxDecoration(
                                                              color: accent
                                                                  .withValues(
                                                                alpha: 0.12,
                                                              ),
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                10,
                                                              ),
                                                              border:
                                                                  Border.all(
                                                                color: accent
                                                                    .withValues(
                                                                  alpha: 0.4,
                                                                ),
                                                              ),
                                                            ),
                                                            child: updating
                                                                ? SizedBox(
                                                                    width: 14,
                                                                    height: 14,
                                                                    child:
                                                                        CircularProgressIndicator(
                                                                      strokeWidth:
                                                                          2,
                                                                      color:
                                                                          accent,
                                                                    ),
                                                                  )
                                                                : Row(
                                                                    mainAxisSize:
                                                                        MainAxisSize
                                                                            .min,
                                                                    children: [
                                                                      Text(
                                                                        '${meta.code} • ${meta.label}',
                                                                        style:
                                                                            TextStyle(
                                                                          fontSize:
                                                                              10.2,
                                                                          fontWeight:
                                                                              FontWeight.w800,
                                                                          color:
                                                                              accent,
                                                                        ),
                                                                      ),
                                                                      const SizedBox(
                                                                        width:
                                                                            3,
                                                                      ),
                                                                      Icon(
                                                                        Icons
                                                                            .expand_more_rounded,
                                                                        size:
                                                                            14,
                                                                        color:
                                                                            accent,
                                                                      ),
                                                                    ],
                                                                  ),
                                                          ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                  ),
      ),
    );
  }
}

class _BuatPresensiScreen extends ConsumerStatefulWidget {
  const _BuatPresensiScreen({
    required this.idRombel,
    required this.namaRombel,
    required this.mapel,
    this.tipeRombel = 'reguler',
    required this.minDate,
    required this.maxDate,
    this.initialDate,
    this.periodLabel,
  });

  final dynamic idRombel;
  final String namaRombel;
  final String mapel;
  final String tipeRombel;
  final String minDate;
  final String maxDate;
  final String? initialDate;
  final String? periodLabel;

  @override
  ConsumerState<_BuatPresensiScreen> createState() =>
      _BuatPresensiScreenState();
}

class _BuatPresensiScreenState extends ConsumerState<_BuatPresensiScreen> {
  late dynamic _activeIdRombel;
  late String _activeNamaRombel;
  late String _activeMapel;
  late String _activeTipeRombel;

  String _selectedDateStr = DateFormat('yyyy-MM-dd').format(AppClock.now());
  List<String> _tanggalAktif = [];
  Set<String> _tanggalAktifSet = {};
  Map<String, Map<String, dynamic>> _tanggalAktifDetail = {};
  Map<String, dynamic>? _activePeriode;
  List<Map<String, dynamic>> _semuaJadwalHari = [];

  List<Map<String, dynamic>> _jpList = [];
  Map<String, dynamic>? _selectedJp;
  List<int> _manualJam = [1, 2];

  List<Map<String, dynamic>> _siswa = [];
  final Map<String, String> _statusByNisn = {};

  bool _loadingInit = true;
  bool _loadingJp = false;
  bool _loadingExisting = false;
  bool _saving = false;
  bool _hasExistingRecord = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _activeIdRombel = widget.idRombel;
    _activeNamaRombel = widget.namaRombel;
    _activeMapel = widget.mapel;
    _activeTipeRombel = widget.tipeRombel;
    _initScreen(preferredDate: widget.initialDate);
  }

  String _pickDefaultDate(List<String> activeDates) {
    final todayStr = DateFormat('yyyy-MM-dd').format(AppClock.now());
    if (activeDates.isEmpty) return todayStr;
    if (activeDates.contains(todayStr)) return todayStr;
    String? latestPast;
    for (final d in activeDates) {
      if (d.compareTo(todayStr) <= 0) {
        latestPast = d;
      }
    }
    return latestPast ?? activeDates.first;
  }

  Future<void> _initScreen({String? preferredDate}) async {
    setState(() {
      _loadingInit = true;
      _error = null;
    });
    try {
      final repo = ref.read(sismikRepositoryProvider);
      final results = await Future.wait([
        repo.fetchTanggalAktifDetailedPresensi(
          idRombel: _activeIdRombel,
          mapel: _activeMapel,
          tipe: _activeTipeRombel,
          min: widget.minDate,
          max: widget.maxDate,
        ),
        repo.fetchGuruSection(
          '/guru/presensi/siswa',
          'sismik:guru:presensi_siswa:$_activeTipeRombel:$_activeIdRombel:$_activeMapel',
          query: {
            'id_rombel': _activeIdRombel,
            'mapel': _activeMapel,
            'tipe': _activeTipeRombel,
          },
        ),
      ]);

      final taRes = results[0] as ({
        List<String> tanggal,
        Map<String, Map<String, dynamic>> detail
      });
      final activeDates = List<String>.from(taRes.tanggal)..sort();
      final dynamic siswaRes = results[1];
      final siswaRaw = (siswaRes.data['siswa'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();

      final initialDate = (preferredDate != null && preferredDate.isNotEmpty)
          ? preferredDate
          : _pickDefaultDate(activeDates);

      if (!mounted) return;
      setState(() {
        _tanggalAktif = activeDates;
        _tanggalAktifSet = activeDates.toSet();
        _tanggalAktifDetail = taRes.detail;
        _selectedDateStr = initialDate;
        _siswa = siswaRaw;
        _statusByNisn.clear();
        for (final s in siswaRaw) {
          final nisn = s['nisn']?.toString() ?? '';
          if (nisn.isNotEmpty) {
            _statusByNisn[nisn] = 'H';
          }
        }
        _loadingInit = false;
      });
      await _loadJpUntukTanggal();
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadingInit = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _switchTargetJadwal(Map<String, dynamic> slot) async {
    final newId = slot['id_rombel'];
    final newNama = slot['nama_rombel']?.toString() ?? '-';
    final newMapel = slot['nama_mapel']?.toString() ?? _activeMapel;
    final newTipe = slot['tipe_rombel']?.toString() ?? 'reguler';
    if (newId.toString() == _activeIdRombel.toString() &&
        newTipe == _activeTipeRombel &&
        newMapel == _activeMapel) {
      return;
    }
    setState(() {
      _activeIdRombel = newId;
      _activeNamaRombel = newNama;
      _activeMapel = newMapel;
      _activeTipeRombel = newTipe;
    });
    await _initScreen(preferredDate: _selectedDateStr);
  }

  String _currentJamCommaString() {
    if (_selectedJp != null) {
      final list = _selectedJp!['jam_list'] as List?;
      if (list != null && list.isNotEmpty) {
        return list.join(',');
      }
    }
    if (_manualJam.isNotEmpty) {
      final sorted = [..._manualJam]..sort();
      return sorted.join(',');
    }
    return '';
  }

  String _currentJamDisplayText() {
    if (_selectedJp != null) {
      final raw = _selectedJp!['jam_text']?.toString() ?? '';
      return raw.isNotEmpty
          ? _formatJamLabel(raw)
          : _formatJamLabel(_currentJamCommaString());
    }
    if (_manualJam.isNotEmpty) {
      final sorted = [..._manualJam]..sort();
      return 'Jam ke-${sorted.join(', ')}';
    }
    return 'Pilih Jam Pelajaran';
  }

  Future<void> _loadJpUntukTanggal() async {
    setState(() {
      _loadingJp = true;
      _jpList = [];
      _selectedJp = null;
      _hasExistingRecord = false;
    });
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .fetchJadwalTanggalPresensi(
            tanggal: _selectedDateStr,
            idRombel: _activeIdRombel,
            mapel: _activeMapel,
            tipe: _activeTipeRombel,
          );
      final slotRombel = (res['slot_rombel'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final semuaHari = (res['semua_jadwal_hari'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final periodeRaw = res['periode'];
      if (!mounted) return;
      setState(() {
        _activePeriode = periodeRaw is Map
            ? Map<String, dynamic>.from(periodeRaw)
            : null;
        _semuaJadwalHari = semuaHari;
        _jpList = slotRombel;
        _selectedJp = slotRombel.isNotEmpty ? slotRombel.first : null;
        _loadingJp = false;
      });
      await _loadExistingData();
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingJp = false;
          _jpList = [];
          _selectedJp = null;
        });
      }
    }
  }

  Future<void> _loadExistingData() async {
    final jamStr = _currentJamCommaString();
    if (jamStr.isEmpty || _siswa.isEmpty) return;
    setState(() => _loadingExisting = true);
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .fetchDataPresensiTanggal(
            idRombel: _activeIdRombel,
            mapel: _activeMapel,
            tipe: _activeTipeRombel,
            tanggal: _selectedDateStr,
            jam: jamStr,
          );
      final ada = res['ada'] == true;
      final raw = res['data'];
      if (!mounted) return;
      setState(() {
        _hasExistingRecord = ada;
        if (ada && raw is Map) {
          for (final s in _siswa) {
            final sid = s['id']?.toString() ?? '';
            final nisn = s['nisn']?.toString() ?? '';
            final rec = raw[sid] ?? raw[nisn];
            final code = (rec is Map
                    ? rec['presensi']?.toString()
                    : rec?.toString())
                ?.trim()
                .toUpperCase();
            if (nisn.isNotEmpty) {
              _statusByNisn[nisn] =
                  (code != null &&
                          ['H', 'D', 'I', 'S', 'A', 'B'].contains(code))
                      ? code
                      : 'H';
            }
          }
        } else {
          for (final s in _siswa) {
            final nisn = s['nisn']?.toString() ?? '';
            if (nisn.isNotEmpty) _statusByNisn[nisn] = 'H';
          }
        }
        _loadingExisting = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingExisting = false);
    }
  }

  Future<void> _openScheduledDatesModal() async {
    if (_tanggalAktif.isEmpty) {
      await _pickCalendarDate();
      return;
    }
    final todayStr = DateFormat('yyyy-MM-dd').format(AppClock.now());
    final ordered = _tanggalAktif.reversed.toList();
    final chosen = await showAuroraOptionPickerModal<String>(
      context: context,
      title: 'Pilih Tanggal Jadwal Aktif',
      subtitle:
          '$_activeMapel • $_activeNamaRombel (${ordered.length} pertemuan)',
      headerIcon: Icons.event_available_rounded,
      accentColor: AppTheme.emerald,
      currentValue: _selectedDateStr,
      options: ordered.map((d) {
        final isToday = d == todayStr;
        final isFuture = d.compareTo(todayStr) > 0;
        final info = _tanggalAktifDetail[d];
        final jamTxt = info?['jam_text']?.toString() ?? '';
        final jamWaktu = info?['jam_waktu']?.toString() ?? '';
        final kode = info?['kode']?.toString() ?? '';
        final parts = <String>[
          if (jamTxt.isNotEmpty)
            '${_formatJamLabel(jamTxt)}${jamWaktu.isNotEmpty ? ' ($jamWaktu)' : ''}',
          if (kode.isNotEmpty) 'Periode $kode',
          if (isToday) 'Hari Ini' else if (isFuture) 'Mendatang',
        ];
        return AuroraPickerOption<String>(
          value: d,
          label: _formatTanggalId(d),
          subtitle: parts.isNotEmpty ? parts.join(' • ') : d,
          icon: isToday ? Icons.today_rounded : Icons.calendar_today_rounded,
          accentColor: isToday
              ? const Color(0xFF059669)
              : (isFuture ? AppTheme.primary : const Color(0xFF0891B2)),
        );
      }).toList(),
    );

    if (chosen != null && chosen != _selectedDateStr && mounted) {
      setState(() => _selectedDateStr = chosen);
      await _loadJpUntukTanggal();
    }
  }

  Future<void> _pickCalendarDate() async {
    final minDt = DateTime.tryParse(widget.minDate) ?? DateTime(2024);
    final maxDt = DateTime.tryParse(widget.maxDate) ?? DateTime(2030);
    var initial = DateTime.tryParse(_selectedDateStr) ?? AppClock.now();
    if (initial.isBefore(minDt)) initial = minDt;
    if (initial.isAfter(maxDt)) initial = maxDt;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: minDt,
      lastDate: maxDt,
      selectableDayPredicate: _tanggalAktifSet.isEmpty
          ? null
          : (dt) =>
              _tanggalAktifSet.contains(DateFormat('yyyy-MM-dd').format(dt)),
    );
    if (picked != null && mounted) {
      final newStr = DateFormat('yyyy-MM-dd').format(picked);
      setState(() => _selectedDateStr = newStr);
      await _loadJpUntukTanggal();
    }
  }

  Future<void> _openManualJamModal() async {
    final selected = Set<int>.from(_manualJam);
    final result = await showAuroraCenterModal<List<int>>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD97706).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(
                          Icons.schedule_rounded,
                          size: 18,
                          color: Color(0xFFD97706),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pilih Jam Pelajaran (1 - 11)',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.ink,
                              ),
                            ),
                            Text(
                              'Pilih satu atau lebih jam untuk pertemuan di luar jadwal',
                              style: TextStyle(
                                fontSize: 10.2,
                                color: AppTheme.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: AppTheme.muted,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 1.9,
                    ),
                    itemCount: 11,
                    itemBuilder: (_, idx) {
                      final jp = idx + 1;
                      final active = selected.contains(jp);
                      return InkWell(
                        onTap: () {
                          setModalState(() {
                            if (active) {
                              selected.remove(jp);
                            } else {
                              selected.add(jp);
                            }
                          });
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          decoration: BoxDecoration(
                            gradient: active
                                ? const LinearGradient(
                                    colors: [
                                      Color(0xFF059669),
                                      Color(0xFF0D9488),
                                    ],
                                  )
                                : null,
                            color: active ? null : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: active
                                  ? Colors.transparent
                                  : AppTheme.cardBorder,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (active) ...[
                                const Icon(
                                  Icons.check_rounded,
                                  size: 13,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 3),
                              ],
                              Text(
                                'Jam $jp',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: active
                                      ? Colors.white
                                      : AppTheme.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: selected.isEmpty
                        ? null
                        : () {
                            final sorted = selected.toList()..sort();
                            Navigator.of(ctx).pop(sorted);
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.emerald,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    icon: const Icon(Icons.check_circle_rounded, size: 17),
                    label: Text(
                      selected.isEmpty
                          ? 'Pilih minimal 1 jam'
                          : 'Terapkan Jam (${(selected.toList()..sort()).join(', ')})',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (result != null && result.isNotEmpty && mounted) {
      setState(() => _manualJam = result);
      await _loadExistingData();
    }
  }

  Future<void> _save() async {
    final jamKe = _currentJamCommaString();
    if (jamKe.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih jam pelajaran terlebih dahulu')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final data = _siswa.map((s) {
        final nisn = s['nisn']?.toString() ?? '';
        return {
          'siswa_id': s['id'],
          'nisn': nisn,
          'nama_siswa': s['nama'] ?? '',
          'presensi': _statusByNisn[nisn] ?? 'H',
        };
      }).toList();

      final result = await ref.read(sismikRepositoryProvider).submitPresensi(
            mataPelajaran: _activeMapel,
            idRombel: _activeIdRombel,
            jamKe: jamKe,
            tanggal: _selectedDateStr,
            data: data,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.syncedImmediately
                  ? 'Presensi berhasil disimpan ke server'
                  : 'Tersimpan offline & masuk antrean sinkronisasi',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan presensi: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Map<String, int> _statusCounts() {
    final map = <String, int>{for (final m in _presensiStatusList) m.code: 0};
    for (final s in _siswa) {
      final nisn = s['nisn']?.toString() ?? '';
      final code = _statusByNisn[nisn] ?? 'H';
      map[code] = (map[code] ?? 0) + 1;
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    final isScheduledDate = _tanggalAktifSet.contains(_selectedDateStr);
    final counts = _statusCounts();

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: '$_activeMapel • $_activeNamaRombel',
        subtitle: widget.periodLabel ?? 'Catat Kehadiran Pertemuan',
        gradient: AppTheme.sismikGradient,
        actions: [
          TextButton.icon(
            onPressed: _siswa.isEmpty
                ? null
                : () {
                    setState(() {
                      for (final s in _siswa) {
                        final nisn = s['nisn']?.toString() ?? '';
                        if (nisn.isNotEmpty) _statusByNisn[nisn] = 'H';
                      }
                    });
                  },
            icon: const Icon(
              Icons.done_all_rounded,
              size: 16,
              color: Colors.white,
            ),
            label: const Text(
              'Semua H',
              style: TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _loadingInit || _siswa.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.96),
                  border: Border(
                    top: BorderSide(
                      color: AppTheme.cardBorder.withValues(alpha: 0.8),
                    ),
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x140F172A),
                      blurRadius: 12,
                      offset: Offset(0, -3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _formatTanggalId(_selectedDateStr),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.ink,
                            ),
                          ),
                          Text(
                            '${_currentJamDisplayText()} • ${_siswa.length} siswa',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 9.8,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.emerald,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: _saving
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save_rounded, size: 16),
                      label: Text(
                        _saving
                            ? 'Menyimpan...'
                            : (_hasExistingRecord
                                ? 'Perbarui Presensi'
                                : 'Simpan Presensi'),
                        style: const TextStyle(
                          fontSize: 11.8,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      body: _loadingInit
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Color(0xFFDC2626)),
                    ),
                  ),
                )
              : ResponsiveBodyFrame(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                    children: [
                      // Aurora Schedule & JP Picker Card
                      Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.96),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: AppTheme.emerald.withValues(alpha: 0.25),
                          ),
                          boxShadow: AppTheme.softShadow(AppTheme.emerald),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: _openScheduledDatesModal,
                                    borderRadius: BorderRadius.circular(13),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF0FDF4),
                                        borderRadius: BorderRadius.circular(13),
                                        border: Border.all(
                                          color: AppTheme.emerald.withValues(
                                            alpha: 0.35,
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 30,
                                            height: 30,
                                            decoration: BoxDecoration(
                                              color: AppTheme.emerald
                                                  .withValues(alpha: 0.14),
                                              borderRadius:
                                                  BorderRadius.circular(9),
                                            ),
                                            child: const Icon(
                                              Icons.calendar_month_rounded,
                                              size: 16,
                                              color: AppTheme.emerald,
                                            ),
                                          ),
                                          const SizedBox(width: 9),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    const Text(
                                                      'Tanggal Pertemuan',
                                                      style: TextStyle(
                                                        fontSize: 9.2,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: AppTheme.muted,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 5),
                                                    Container(
                                                      padding:
                                                          const EdgeInsets
                                                              .symmetric(
                                                        horizontal: 5,
                                                        vertical: 1,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: isScheduledDate
                                                            ? AppTheme.emerald
                                                                .withValues(
                                                                alpha: 0.14,
                                                              )
                                                            : const Color(
                                                                0xFFFEF3C7,
                                                              ),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(6),
                                                      ),
                                                      child: Text(
                                                        isScheduledDate
                                                            ? 'Terjadwal'
                                                            : 'Di luar jadwal',
                                                        style: TextStyle(
                                                          fontSize: 8.2,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: isScheduledDate
                                                              ? AppTheme.emerald
                                                              : const Color(
                                                                  0xFFB45309,
                                                                ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  _formatTanggalId(
                                                    _selectedDateStr,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 11.8,
                                                    fontWeight: FontWeight.w800,
                                                    color: AppTheme.ink,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const Icon(
                                            Icons.unfold_more_rounded,
                                            size: 16,
                                            color: AppTheme.emerald,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Tooltip(
                                  message: 'Buka Kalender',
                                  child: InkWell(
                                    onTap: _pickCalendarDate,
                                    borderRadius: BorderRadius.circular(13),
                                    child: Container(
                                      height: 50,
                                      width: 46,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(13),
                                        border: Border.all(
                                          color: AppTheme.cardBorder,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.date_range_rounded,
                                        size: 18,
                                        color: AppTheme.primary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 9),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6.5,
                              ),
                              decoration: BoxDecoration(
                                color: _activePeriode != null
                                    ? const Color(0xFFECFDF5)
                                    : const Color(0xFFFFFBEB),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _activePeriode != null
                                      ? AppTheme.emerald.withValues(alpha: 0.3)
                                      : const Color(0xFFFDE68A),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    _activePeriode != null
                                        ? Icons.verified_rounded
                                        : Icons.info_outline_rounded,
                                    size: 14,
                                    color: _activePeriode != null
                                        ? AppTheme.emerald
                                        : const Color(0xFFD97706),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _activePeriode != null
                                          ? 'Periode Aktif: ${_activePeriode!['kode']} (${_formatPeriodeRange(_activePeriode!)})'
                                          : 'Tanggal ini di luar rentang periode jadwal aktif',
                                      style: TextStyle(
                                        fontSize: 9.8,
                                        fontWeight: FontWeight.w700,
                                        color: _activePeriode != null
                                            ? const Color(0xFF065F46)
                                            : const Color(0xFFB45309),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_semuaJadwalHari.isNotEmpty) ...[
                              const SizedBox(height: 9),
                              Text(
                                'Rombel Terjadwal (${_formatTanggalId(_selectedDateStr)})',
                                style: const TextStyle(
                                  fontSize: 9.8,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.muted,
                                ),
                              ),
                              const SizedBox(height: 5),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: _semuaJadwalHari.map((slot) {
                                    final isCur = slot['id_rombel']
                                                .toString() ==
                                            _activeIdRombel.toString() &&
                                        (slot['tipe_rombel']?.toString() ??
                                                'reguler') ==
                                            _activeTipeRombel &&
                                        slot['nama_mapel']?.toString() ==
                                            _activeMapel;
                                    final jt = _formatJamLabel(
                                      slot['jam_text']?.toString() ?? '',
                                    );
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: InkWell(
                                        onTap: () => _switchTargetJadwal(slot),
                                        borderRadius: BorderRadius.circular(10),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isCur
                                                ? AppTheme.primary
                                                : const Color(0xFFF8FAFC),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            border: Border.all(
                                              color: isCur
                                                  ? AppTheme.primary
                                                  : AppTheme.cardBorder,
                                            ),
                                          ),
                                          child: Text(
                                            '${slot['nama_rombel']} • $jt',
                                            style: TextStyle(
                                              fontSize: 9.8,
                                              fontWeight: FontWeight.w700,
                                              color: isCur
                                                  ? Colors.white
                                                  : AppTheme.ink,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ],
                            const SizedBox(height: 11),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _jpList.isNotEmpty
                                      ? 'Jam Pelajaran Sesuai Jadwal Aktif'
                                      : 'Jam Pelajaran Pertemuan',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.muted,
                                  ),
                                ),
                                if (_loadingJp)
                                  const SizedBox(
                                    width: 13,
                                    height: 13,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 7),
                            if (_jpList.isNotEmpty)
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: _jpList.map((b) {
                                  final selected = identical(_selectedJp, b) ||
                                      _selectedJp?['jam_text'] == b['jam_text'];
                                  final jamWaktu =
                                      b['jam_waktu']?.toString() ?? '';
                                  return InkWell(
                                    onTap: () {
                                      setState(() => _selectedJp = b);
                                      _loadExistingData();
                                    },
                                    borderRadius: BorderRadius.circular(13),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 160),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        gradient: selected
                                            ? const LinearGradient(
                                                colors: [
                                                  Color(0xFF059669),
                                                  Color(0xFF0D9488),
                                                ],
                                              )
                                            : null,
                                        color: selected
                                            ? null
                                            : const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(13),
                                        border: Border.all(
                                          color: selected
                                              ? Colors.transparent
                                              : AppTheme.emerald.withValues(
                                                  alpha: 0.3,
                                                ),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            selected
                                                ? Icons.check_circle_rounded
                                                : Icons.schedule_rounded,
                                            size: 14,
                                            color: selected
                                                ? Colors.white
                                                : AppTheme.emerald,
                                          ),
                                          const SizedBox(width: 6),
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                _formatJamLabel(
                                                  b['jam_text']?.toString() ??
                                                      '-',
                                                ),
                                                style: TextStyle(
                                                  fontSize: 11.2,
                                                  fontWeight: FontWeight.w800,
                                                  color: selected
                                                      ? Colors.white
                                                      : AppTheme.ink,
                                                ),
                                              ),
                                              if (jamWaktu.isNotEmpty)
                                                Text(
                                                  jamWaktu,
                                                  style: TextStyle(
                                                    fontSize: 9.2,
                                                    color: selected
                                                        ? Colors.white
                                                            .withValues(
                                                            alpha: 0.88,
                                                          )
                                                        : AppTheme.muted,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }).toList(),
                              )
                            else
                              InkWell(
                                onTap: _openManualJamModal,
                                borderRadius: BorderRadius.circular(13),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFFBEB),
                                    borderRadius: BorderRadius.circular(13),
                                    border: Border.all(
                                      color: const Color(0xFFFDE68A),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.schedule_rounded,
                                        size: 17,
                                        color: Color(0xFFD97706),
                                      ),
                                      const SizedBox(width: 9),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _currentJamDisplayText(),
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF92400E),
                                              ),
                                            ),
                                            const Text(
                                              'Tidak ada jadwal di tanggal ini — ketuk untuk pilih Jam 1–11',
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                color: Color(0xFFB45309),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                        Icons.unfold_more_rounded,
                                        size: 16,
                                        color: Color(0xFFD97706),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: _hasExistingRecord
                                    ? const Color(0xFFECFDF5)
                                    : const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _hasExistingRecord
                                      ? AppTheme.emerald.withValues(alpha: 0.35)
                                      : AppTheme.primary.withValues(
                                          alpha: 0.25,
                                        ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    _hasExistingRecord
                                        ? Icons.edit_note_rounded
                                        : Icons.fiber_new_rounded,
                                    size: 15,
                                    color: _hasExistingRecord
                                        ? AppTheme.emerald
                                        : AppTheme.primary,
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Text(
                                      _loadingExisting
                                          ? 'Memeriksa data tersimpan...'
                                          : (_hasExistingRecord
                                              ? 'Presensi tanggal & jam ini sudah tercatat (Mode Perbarui)'
                                              : 'Pertemuan baru • Belum tercatat di server'),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: _hasExistingRecord
                                            ? const Color(0xFF065F46)
                                            : const Color(0xFF1E40AF),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 5,
                              runSpacing: 4,
                              children: _presensiStatusList.map((m) {
                                return _PresensiStatusPill(
                                  code: m.code,
                                  count: counts[m.code] ?? 0,
                                  color: m.color,
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      ..._siswa.map((s) {
                        final nisn = s['nisn']?.toString() ?? '';
                        final nama = s['nama']?.toString() ?? '-';
                        final selected = _statusByNisn[nisn] ?? 'H';
                        final activeMeta = _metaForStatus(selected);
                        final initials = nama.trim().isNotEmpty
                            ? nama
                                .trim()
                                .split(RegExp(r'\s+'))
                                .take(2)
                                .map((p) => p[0].toUpperCase())
                                .join()
                            : 'S';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.96),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: activeMeta.color.withValues(alpha: 0.25),
                            ),
                            boxShadow: AppTheme.softShadow(activeMeta.color),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  PenilaianStudentAvatar(
                                    fotoExists: s['foto_exists'] == true,
                                    fotoPath: s['foto_path']?.toString() ?? '',
                                    initials:
                                        (s['initials']?.toString().isNotEmpty ??
                                                false)
                                            ? s['initials'].toString()
                                            : initials,
                                    size: 34,
                                    backgroundColor: activeMeta.color.withValues(
                                      alpha: 0.14,
                                    ),
                                    textColor: activeMeta.color,
                                    borderColor: activeMeta.color.withValues(
                                      alpha: 0.3,
                                    ),
                                    onTap: () =>
                                        showStudentPhotoPreview(context, s),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          nama,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 11.4,
                                            color: AppTheme.ink,
                                          ),
                                        ),
                                        if (nisn.isNotEmpty)
                                          Text(
                                            'NISN: $nisn',
                                            style: const TextStyle(
                                              fontSize: 9.2,
                                              color: AppTheme.muted,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: activeMeta.color.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      activeMeta.label,
                                      style: TextStyle(
                                        fontSize: 9.2,
                                        fontWeight: FontWeight.w800,
                                        color: activeMeta.color,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: _presensiStatusList.map((m) {
                                  final isSel = selected == m.code;
                                  return Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 2,
                                      ),
                                      child: InkWell(
                                        onTap: () => setState(
                                          () => _statusByNisn[nisn] = m.code,
                                        ),
                                        borderRadius: BorderRadius.circular(9),
                                        child: AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 140,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 6.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isSel
                                                ? m.color
                                                : const Color(0xFFF8FAFC),
                                            borderRadius:
                                                BorderRadius.circular(9),
                                            border: Border.all(
                                              color: isSel
                                                  ? m.color
                                                  : AppTheme.cardBorder,
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            m.code,
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              color: isSel
                                                  ? Colors.white
                                                  : AppTheme.muted,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
    );
  }
}

class _PresensiStatusPill extends StatelessWidget {
  const _PresensiStatusPill({
    required this.code,
    required this.count,
    required this.color,
  });

  final String code;
  final dynamic count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final numVal = int.tryParse(count.toString()) ?? 0;
    final active = numVal > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: active ? color.withValues(alpha: 0.1) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: active ? color.withValues(alpha: 0.28) : AppTheme.cardBorder,
        ),
      ),
      child: Text(
        '$code:$numVal',
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          color: active ? color : const Color(0xFF94A3B8),
        ),
      ),
    );
  }
}
