import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/sismik_repository.dart';
import 'guru_penilaian_modals.dart';
import 'guru_tugas_tambahan_widgets.dart';
import '../../../core/utils/app_clock.dart';

class GuruRekapSholatScreen extends ConsumerStatefulWidget {
  const GuruRekapSholatScreen({super.key});

  @override
  ConsumerState<GuruRekapSholatScreen> createState() =>
      _GuruRekapSholatScreenState();
}

class _GuruRekapSholatScreenState extends ConsumerState<GuruRekapSholatScreen> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _raw = const {};

  String _rombel = '';
  String _sesi = 'semua';
  String _dari = '';
  String _sampai = '';
  String _sortBy = 'nama';
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchGuruRekapSholat(
            rombel: _rombel.isEmpty ? null : _rombel,
            sesi: _sesi,
            dari: _dari.isEmpty ? null : _dari,
            sampai: _sampai.isEmpty ? null : _sampai,
          );
      if (!mounted) return;
      if (res['success'] != true) {
        setState(() {
          _error = res['message']?.toString() ?? 'Gagal memuat rekap sholat';
          _loading = false;
        });
        return;
      }
      setState(() {
        _raw = res;
        _rombel = res['nama_rombel']?.toString() ?? _rombel;
        _sesi = res['sesi_filter']?.toString() ?? _sesi;
        _dari = res['dari']?.toString() ?? _dari;
        _sampai = res['sampai']?.toString() ?? _sampai;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat rekap sholat rombel: $e';
        _loading = false;
      });
    }
  }

  void _applyQuickRange(String mode) {
    final now = AppClock.now();
    late DateTime start;
    var end = now;
    switch (mode) {
      case 'hari':
        start = now;
        break;
      case 'minggu':
        start = now.subtract(const Duration(days: 6));
        break;
      case 'bulan':
        start = DateTime(now.year, now.month, 1);
        break;
      default:
        start = DateTime(now.year, now.month - 1, 1);
        end = DateTime(now.year, now.month, 0);
    }
    setState(() {
      _dari = DateFormat('yyyy-MM-dd').format(start);
      _sampai = DateFormat('yyyy-MM-dd').format(end);
    });
    _load();
  }

  String _shortSesiLabel(String label) {
    return label.replaceFirst(RegExp(r'^Sholat\s+', caseSensitive: false), '');
  }

  Color _pctColor(int pct) {
    if (pct >= 80) return AppTheme.emerald;
    if (pct >= 50) return const Color(0xFFD97706);
    return const Color(0xFFDC2626);
  }

  void _openStudentDetailModal(
    Map<String, dynamic> siswa,
    Map<String, dynamic> data,
    Map<String, dynamic> labels,
  ) {
    final sid = '${safeJsonInt(siswa['id'])}';
    final matrix = safeJsonMap(safeJsonMap(data['matrix'])[sid]);
    final detailMap = safeJsonMap(safeJsonMap(data['detail_presensi'])[sid]);
    final absenList = safeJsonMapList(safeJsonMap(data['absen'])[sid]);
    final tanggalList = safeJsonStringList(data['tanggal']).reversed.toList();
    final sesiAktif = safeJsonStringList(data['sesi_aktif']);
    final adaHalangan = data['ada_halangan'] == true;

    final absenByKey = <String, Map<String, dynamic>>{};
    for (final a in absenList) {
      absenByKey['${a['tanggal']}|${a['sesi']}'] = a;
    }

    showAuroraCenterModal<void>(
      context: context,
      maxWidth: 480,
      maxHeightFraction: 0.88,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
            decoration: const BoxDecoration(gradient: AppTheme.sismikGradient),
            child: Row(
              children: [
                PenilaianStudentAvatar(
                  fotoExists: siswa['foto_exists'] == true,
                  fotoPath: siswa['foto_path']?.toString() ?? '',
                  initials: siswa['initials']?.toString() ?? 'S',
                  size: 42,
                  onTap: () => showStudentPhotoPreview(ctx, siswa),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        siswa['nama']?.toString() ?? '-',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                      Text(
                        'NISN ${siswa['nisn'] ?? '-'} • Kehadiran ${safeJsonInt(siswa['persen'])}%',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
          Flexible(
            child: tanggalList.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Belum ada catatan tanggal pelaksanaan pada rentang ini.',
                      style: TextStyle(color: AppTheme.muted),
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.all(14),
                    itemCount: tanggalList.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final tgl = tanggalList[idx];
                      final rowMatrix = safeJsonMap(matrix[tgl]);
                      final rowDetail = safeJsonMap(detailMap[tgl]);
                      final dt = DateTime.tryParse(tgl);
                      final tglLabel = dt != null
                          ? DateFormat('dd/MM/yyyy').format(dt)
                          : tgl;

                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tglLabel,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: AppTheme.ink,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final s in sesiAktif)
                                  _buildDateSesiChip(
                                    tglLabel: tglLabel,
                                    sesiLabel: _shortSesiLabel(
                                      labels[s]?.toString() ?? s,
                                    ),
                                    waktu: rowMatrix[s]?.toString(),
                                    detail: rowDetail.containsKey(s)
                                        ? safeJsonMap(rowDetail[s])
                                        : null,
                                    absen: absenByKey['$tgl|$s'],
                                    isHalanganHari:
                                        rowMatrix.containsKey('halangan'),
                                  ),
                                if (adaHalangan &&
                                    rowMatrix.containsKey('halangan'))
                                  _buildHalanganChip(
                                    tglLabel: tglLabel,
                                    waktu: rowMatrix['halangan']?.toString(),
                                    detail: rowDetail.containsKey('halangan')
                                        ? safeJsonMap(rowDetail['halangan'])
                                        : null,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateSesiChip({
    required String tglLabel,
    required String sesiLabel,
    String? waktu,
    Map<String, dynamic>? detail,
    Map<String, dynamic>? absen,
    required bool isHalanganHari,
  }) {
    if (waktu != null && waktu.isNotEmpty) {
      return InkWell(
        onTap: detail != null
            ? () => _openDeviceInfoModal(tglLabel, sesiLabel, detail)
            : null,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFDCFCE7),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle_rounded,
                  size: 14, color: Color(0xFF15803D)),
              const SizedBox(width: 4),
              Text(
                '$sesiLabel: $waktu',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF15803D),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (absen != null) {
      final st = absen['status']?.toString() ?? '';
      final isDone = st == 'terlaksana';
      final isKelas = st == 'tidak_hadir_kelas';
      final bg = isDone
          ? const Color(0xFFD1FAE5)
          : isKelas
              ? const Color(0xFFE0E7FF)
              : const Color(0xFFFEE2E2);
      final fg = isDone
          ? const Color(0xFF047857)
          : isKelas
              ? const Color(0xFF4338CA)
              : const Color(0xFFDC2626);
      final suffix = isDone
          ? ' (Konsekuensi ✓)'
          : isKelas
              ? ' (Tdk hadir kelas)'
              : st == 'belum'
                  ? ' (Belum konsekuensi)'
                  : ' (Tidak hadir)';
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          '$sesiLabel$suffix',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        ),
      );
    }
    if (isHalanganHari) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFFCE7F3),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          '$sesiLabel: Halangan',
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFFBE185D),
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$sesiLabel: –',
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: AppTheme.muted,
        ),
      ),
    );
  }

  Widget _buildHalanganChip({
    required String tglLabel,
    String? waktu,
    Map<String, dynamic>? detail,
  }) {
    return InkWell(
      onTap: detail != null
          ? () => _openDeviceInfoModal(tglLabel, 'Halangan', detail)
          : null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFFCE7F3),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          '♥ Halangan${(waktu ?? '').isNotEmpty ? ': $waktu' : ''}',
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFFBE185D),
          ),
        ),
      ),
    );
  }

  void _openDeviceInfoModal(
    String tglLabel,
    String sesiLabel,
    Map<String, dynamic> detail,
  ) {
    showAuroraCenterModal<void>(
      context: context,
      maxWidth: 380,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Info Presensi $sesiLabel',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
              ),
            ),
            Text(
              tglLabel,
              style: const TextStyle(fontSize: 12, color: AppTheme.muted),
            ),
            const SizedBox(height: 14),
            _infoRow('Waktu Catat', detail['waktu_lengkap'] ?? detail['waktu']),
            _infoRow(
              'Metode',
              detail['metode']?.toString() == 'manual' ? 'Manual' : 'Scan QR',
            ),
            _infoRow('Dicatat Oleh', detail['discan_oleh']),
            _infoRow('Perangkat', detail['perangkat']),
            _infoRow('IP Address', detail['ip_address']),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Tutup'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String k, dynamic v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              k,
              style: const TextStyle(fontSize: 12, color: AppTheme.muted),
            ),
          ),
          Expanded(
            child: Text(
              (v?.toString().trim().isNotEmpty ?? false) ? v.toString() : '-',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final periodik = safeJsonMap(_raw['periodik']);
    final rombelList = safeJsonMapList(_raw['rombel_list']);
    final labels = safeJsonMap(_raw['labels']);
    final data = _raw['data'] is Map ? safeJsonMap(_raw['data']) : null;

    final allSiswa = data != null ? safeJsonMapList(data['siswa']) : const <Map<String, dynamic>>[];
    final sesiAktif = data != null ? safeJsonStringList(data['sesi_aktif']) : const <String>[];
    final hariPelaksanaan = data != null ? safeJsonMap(data['hari_pelaksanaan']) : const <String, dynamic>{};

    final withPenyebut = allSiswa.where((s) {
      final pen = safeJsonMap(s['penyebut']);
      return pen.values.fold<int>(0, (a, b) => a + safeJsonInt(b)) > 0;
    }).toList();
    final rataRata = withPenyebut.isNotEmpty
        ? (withPenyebut.fold<int>(0, (a, s) => a + safeJsonInt(s['persen'])) /
                withPenyebut.length)
            .round()
        : 0;
    final diBawah80 =
        withPenyebut.where((s) => safeJsonInt(s['persen']) < 80).length;
    final totalTidakHadir = allSiswa.fold<int>(
      0,
      (a, s) => a + safeJsonInt(s['tidak_hadir']),
    );

    final q = _query.trim().toLowerCase();
    final filtered = allSiswa.where((s) {
      if (q.isEmpty) return true;
      return (s['nama']?.toString().toLowerCase().contains(q) ?? false) ||
          (s['nisn']?.toString().toLowerCase().contains(q) ?? false);
    }).toList();

    if (_sortBy == 'persen') {
      filtered.sort(
          (a, b) => safeJsonInt(a['persen']).compareTo(safeJsonInt(b['persen'])));
    } else if (_sortBy == 'tidak') {
      filtered.sort((a, b) =>
          safeJsonInt(b['tidak_hadir']).compareTo(safeJsonInt(a['tidak_hadir'])));
    } else {
      filtered.sort((a, b) =>
          (a['nama']?.toString() ?? '').compareTo(b['nama']?.toString() ?? ''));
    }

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Rekap Sholat Rombel',
        subtitle: periodik.isNotEmpty
            ? 'TP ${periodik['tahun_pelajaran'] ?? ''} • ${periodik['semester'] ?? ''}'
            : null,
        gradient: AppTheme.sismikGradient,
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
              ? EmptyModernState(
                  icon: Icons.mosque_outlined,
                  title: 'Rekap Sholat Tidak Tersedia',
                  subtitle: _error!,
                  action: FilledButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Coba Lagi'),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ResponsiveBodyFrame(
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        _buildFilterCard(rombelList, labels),
                        const SizedBox(height: 14),
                        if (data == null)
                          const EmptyModernState(
                            icon: Icons.touch_app_rounded,
                            title: 'Pilih Kelas Terlebih Dahulu',
                            subtitle:
                                'Pilih rombel pada filter di atas untuk melihat rekap presensi sholat.',
                          )
                        else ...[
                          _buildKpiGrid(
                            allSiswa.length,
                            rataRata,
                            diBawah80,
                            totalTidakHadir,
                          ),
                          const SizedBox(height: 14),
                          if (sesiAktif.isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppTheme.cardBorder),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      for (final s in sesiAktif)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: AppTheme.emerald
                                                .withValues(alpha: 0.1),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            '${labels[s] ?? s}: ${safeJsonInt(hariPelaksanaan[s])} hari',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.emerald,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Hari ${labels['halangan'] ?? 'Halangan'} siswi tidak dihitung sebagai tidak hadir. Ketuk siswa untuk melihat rincian per tanggal.',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: TugasSearchField(
                                  controller: _searchCtrl,
                                  hintText: 'Cari nama atau NISN...',
                                  onChanged: (v) => setState(() => _query = v),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: AuroraPickerField<String>(
                                  label: 'Urutkan',
                                  valueText: _sortBy == 'persen'
                                      ? '% Terendah'
                                      : _sortBy == 'tidak'
                                          ? 'Absen Terbanyak'
                                          : 'Nama (A-Z)',
                                  prefixIcon: Icons.sort_rounded,
                                  compact: true,
                                  options: const [
                                    AuroraPickerOption(
                                        value: 'nama', label: 'Nama (A–Z)'),
                                    AuroraPickerOption(
                                        value: 'persen',
                                        label: '% hadir terendah'),
                                    AuroraPickerOption(
                                        value: 'tidak',
                                        label: 'Tidak hadir terbanyak'),
                                  ],
                                  currentValue: _sortBy,
                                  onSelected: (v) =>
                                      setState(() => _sortBy = v),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (filtered.isEmpty)
                            const EmptyModernState(
                              icon: Icons.person_search_rounded,
                              title: 'Tidak Ada Siswa Muslim',
                              subtitle:
                                  'Tidak ada data siswa yang cocok pada rombel atau pencarian ini.',
                            )
                          else
                            for (var i = 0; i < filtered.length; i++)
                              _buildStudentCard(
                                i + 1,
                                filtered[i],
                                sesiAktif,
                                labels,
                                data,
                              ),
                        ],
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildFilterCard(
    List<Map<String, dynamic>> rombelList,
    Map<String, dynamic> labels,
  ) {
    final curRombelObj = rombelList.firstWhere(
      (r) => r['nama_rombel']?.toString() == _rombel,
      orElse: () => const {},
    );
    final rombelLabel = _rombel.isEmpty
        ? null
        : '$_rombel${(curRombelObj['peran']?.toString() ?? '').isNotEmpty ? ' — ${curRombelObj['peran']}' : ''}';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: AppTheme.softShadow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: AuroraPickerField<String>(
                  label: 'Kelas / Rombel',
                  valueText: rombelLabel,
                  prefixIcon: Icons.class_rounded,
                  compact: true,
                  options: [
                    for (final r in rombelList)
                      AuroraPickerOption<String>(
                        value: r['nama_rombel']?.toString() ?? '',
                        label: r['nama_rombel']?.toString() ?? '-',
                        subtitle: r['peran']?.toString(),
                      ),
                  ],
                  currentValue: _rombel,
                  onSelected: (v) {
                    setState(() => _rombel = v);
                    _load();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AuroraPickerField<String>(
                  label: 'Sesi Sholat',
                  valueText: _sesi == 'semua'
                      ? 'Semua Sesi'
                      : (labels[_sesi]?.toString() ?? _sesi),
                  prefixIcon: Icons.mosque_rounded,
                  compact: true,
                  options: [
                    const AuroraPickerOption(
                        value: 'semua', label: 'Semua sesi sholat'),
                    AuroraPickerOption(
                        value: 'duha',
                        label: labels['duha']?.toString() ?? 'Sholat Duha'),
                    AuroraPickerOption(
                        value: 'dzuhur',
                        label: labels['dzuhur']?.toString() ?? 'Sholat Dzuhur'),
                    AuroraPickerOption(
                        value: 'jumat',
                        label:
                            '${labels['jumat'] ?? "Sholat Jum'at"} (putra)'),
                  ],
                  currentValue: _sesi,
                  onSelected: (v) {
                    setState(() => _sesi = v);
                    _load();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _dateBox('Dari', _dari, (picked) {
                  setState(() {
                    _dari = picked;
                    if (_sampai.compareTo(_dari) < 0) _sampai = _dari;
                  });
                  _load();
                }),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _dateBox('Sampai', _sampai, (picked) {
                  setState(() => _sampai = picked);
                  _load();
                }),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _quickBtn('Hari ini', () => _applyQuickRange('hari')),
                const SizedBox(width: 6),
                _quickBtn('7 hari terakhir', () => _applyQuickRange('minggu')),
                const SizedBox(width: 6),
                _quickBtn('Bulan ini', () => _applyQuickRange('bulan')),
                const SizedBox(width: 6),
                _quickBtn('Bulan lalu', () => _applyQuickRange('bulanlalu')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateBox(String label, String val, ValueChanged<String> onPicked) {
    return InkWell(
      onTap: () async {
        final d = await showDatePicker(
          context: context,
          initialDate: DateTime.tryParse(val) ?? AppClock.now(),
          firstDate: DateTime(2024),
          lastDate: DateTime(2035),
        );
        if (d != null) {
          onPicked(DateFormat('yyyy-MM-dd').format(d));
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          prefixIcon: const Icon(Icons.calendar_today_rounded, size: 16),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Text(val, style: const TextStyle(fontSize: 12.5)),
      ),
    );
  }

  Widget _quickBtn(String text, VoidCallback onTap) {
    return ActionChip(
      label: Text(text, style: const TextStyle(fontSize: 11.5)),
      visualDensity: VisualDensity.compact,
      onPressed: onTap,
    );
  }

  Widget _buildKpiGrid(int jml, int rata, int rendah, int totalTidak) {
    return Column(
      children: [
        Row(
          children: [
            _kpiCard('Siswa Muslim ($_rombel)', '$jml', AppTheme.primary),
            const SizedBox(width: 10),
            _kpiCard('Rata-rata Hadir', '$rata%', AppTheme.emerald),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _kpiCard('Di Bawah 80%', '$rendah', const Color(0xFFD97706)),
            const SizedBox(width: 10),
            _kpiCard('Sesi Tidak Hadir', '$totalTidak', const Color(0xFFDC2626)),
          ],
        ),
      ],
    );
  }

  Widget _kpiCard(String label, String val, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              val,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.muted,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStudentCard(
    int no,
    Map<String, dynamic> s,
    List<String> sesiAktif,
    Map<String, dynamic> labels,
    Map<String, dynamic> data,
  ) {
    final hadir = safeJsonMap(s['hadir']);
    final penyebut = safeJsonMap(s['penyebut']);
    final totalPen =
        penyebut.values.fold<int>(0, (a, b) => a + safeJsonInt(b));
    final persen = safeJsonInt(s['persen']);
    final pColor = _pctColor(persen);

    final halangan = safeJsonInt(s['halangan']);
    final tidakHadir = safeJsonInt(s['tidak_hadir']);
    final terlaksana = safeJsonInt(s['konsekuensi_terlaksana']);
    final tidakHadirKelas = safeJsonInt(s['tidak_hadir_kelas']);
    final belum = safeJsonInt(s['konsekuensi_belum']);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: AppTheme.softShadow(),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openStudentDetailModal(s, data, labels),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  PenilaianStudentAvatar(
                    fotoExists: s['foto_exists'] == true,
                    fotoPath: s['foto_path']?.toString() ?? '',
                    initials: s['initials']?.toString() ?? 'S',
                    size: 44,
                    backgroundColor: AppTheme.emerald.withValues(alpha: 0.14),
                    textColor: AppTheme.emerald,
                    onTap: () => showStudentPhotoPreview(context, s),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$no. ${s['nama'] ?? '-'}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: AppTheme.ink,
                          ),
                        ),
                        Text(
                          'NISN ${s['nisn'] ?? '-'}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (totalPen > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: pColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$persen%',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: pColor,
                        ),
                      ),
                    ),
                ],
              ),
              if (totalPen > 0) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: (persen / 100).clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: const Color(0xFFE2E8F0),
                    valueColor: AlwaysStoppedAnimation<Color>(pColor),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  for (var i = 0; i < sesiAktif.length; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          children: [
                            Text(
                              '${safeJsonInt(hadir[sesiAktif[i]])}/${safeJsonInt(penyebut[sesiAktif[i]])}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: AppTheme.ink,
                              ),
                            ),
                            Text(
                              _shortSesiLabel(
                                labels[sesiAktif[i]]?.toString() ??
                                    sesiAktif[i],
                              ),
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: AppTheme.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (halangan > 0 || tidakHadir > 0) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (halangan > 0)
                      _pill('♥ $halangan halangan', const Color(0xFFBE185D),
                          const Color(0xFFFCE7F3)),
                    if (tidakHadir > 0) ...[
                      _pill('$tidakHadir tidak hadir', const Color(0xFFDC2626),
                          const Color(0xFFFEE2E2)),
                      if (terlaksana > 0)
                        _pill(
                            '✓ $terlaksana terlaksana',
                            const Color(0xFF047857),
                            const Color(0xFFD1FAE5)),
                      if (tidakHadirKelas > 0)
                        _pill(
                            '$tidakHadirKelas tdk hadir kelas',
                            const Color(0xFF4338CA),
                            const Color(0xFFE0E7FF)),
                      if (belum > 0)
                        _pill('$belum belum konsekuensi',
                            const Color(0xFFB45309), const Color(0xFFFEF3C7)),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _pill(String text, Color fg, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
