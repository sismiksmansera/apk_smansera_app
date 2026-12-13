import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/sismik_repository.dart';
import '../../../core/utils/app_clock.dart';

class KalenderPendidikanScreen extends ConsumerStatefulWidget {
  const KalenderPendidikanScreen({super.key, required this.isTeacher});

  final bool isTeacher;

  @override
  ConsumerState<KalenderPendidikanScreen> createState() =>
      _KalenderPendidikanScreenState();
}

class _KalenderPendidikanScreenState
    extends ConsumerState<KalenderPendidikanScreen> {
  static const List<String> _bulanNames = [
    '',
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const List<String> _bulanShort = [
    '',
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

  static const List<String> _dayHeaders = [
    'Ahad',
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
  ];

  static const List<String> _dayNames = [
    'Minggu',
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
  ];

  static const List<String> _pasaranNames = [
    'Pahing',
    'Pon',
    'Wage',
    'Kliwon',
    'Legi',
  ];

  static const List<String> _hijriMonths = [
    'Muharram',
    'Safar',
    'Rabiul Awal',
    'Rabiul Akhir',
    'Jumadil Awal',
    'Jumadil Akhir',
    'Rajab',
    'Syaban',
    'Ramadhan',
    'Syawal',
    'Dzulqaidah',
    'Dzulhijjah',
  ];

  int? _selectedPeriodikId;
  int _selectedMonthIdx = 0;
  bool _initialMonthPicked = false;
  Future<CachedResult<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref.read(sismikRepositoryProvider).fetchSiswaSection(
          widget.isTeacher
              ? '/guru/kalender-pendidikan'
              : '/siswa/kalender-pendidikan',
          widget.isTeacher
              ? 'sismik:guru:kalender:${_selectedPeriodikId ?? 'active'}'
              : 'sismik:siswa:kalender:${_selectedPeriodikId ?? 'active'}',
          query: _selectedPeriodikId != null
              ? {'periodik_id': _selectedPeriodikId}
              : null,
        );
  }

  Future<void> _refresh() async {
    setState(_load);
  }

  List<({int year, int month})> _buildAcademicMonths(int y1, int y2) {
    final months = <({int year, int month})>[];
    for (var m = 7; m <= 12; m++) {
      months.add((year: y1, month: m));
    }
    for (var m = 1; m <= 6; m++) {
      months.add((year: y2, month: m));
    }
    return months;
  }

  String _getPasaran(int year, int month, int day) {
    final utc1 = DateTime.utc(2024, 1, 1);
    final utc2 = DateTime.utc(year, month, day);
    final diff = utc2.difference(utc1).inDays;
    var idx = diff % 5;
    if (idx < 0) idx += 5;
    return _pasaranNames[idx];
  }

  /// Konversi tanggal Masehi -> Hijriyah (algoritma tabular Kuwaiti).
  ({int day, int month, int year}) _toHijri(int year, int month, int day) {
    var m = month;
    var y = year;
    if (m < 3) {
      y -= 1;
      m += 12;
    }
    final a = (y / 100).floor();
    var b = 2 - a + (a / 4).floor();
    if (y < 1583) b = 0;
    if (y == 1582) {
      if (m > 10) b = -10;
      if (m == 10) {
        b = 0;
        if (day > 4) b = -10;
      }
    }
    final jd = (365.25 * (y + 4716)).floor() +
        (30.6001 * (m + 1)).floor() +
        day +
        b -
        1524;

    var iyear = 10631.0 / 30.0;
    var epochastro = 1948084;
    var shift1 = 8.01 / 60.0;
    var z = jd - epochastro;
    var cyc = (z / 10631.0).floor();
    z = z - 10631 * cyc;
    var j = ((z - shift1) / iyear).floor();
    var iy = 30 * cyc + j;
    z = z - (j * iyear + shift1).floor();
    var im = ((z + 28.5001) / 29.5).floor();
    if (im == 13) im = 12;
    var id = z - (29.5001 * im - 29).floor();
    return (day: id.toInt().clamp(1, 30), month: im.clamp(1, 12), year: iy);
  }

  String _hijriMonthSpanLabel(int year, int month) {
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final start = _toHijri(year, month, 1);
    final end = _toHijri(year, month, daysInMonth);
    final m1 = _hijriMonths[start.month - 1];
    final m2 = _hijriMonths[end.month - 1];
    if (start.month == end.month && start.year == end.year) {
      return '$m1 ${start.year} H';
    }
    if (start.year == end.year) {
      return '$m1 – $m2 ${start.year} H';
    }
    return '$m1 ${start.year} – $m2 ${end.year} H';
  }

  int _flutterWeekdayToSundayZero(int weekday) {
    // DateTime.weekday: 1=Mon..7=Sun -> 0=Sun, 1=Mon..6=Sat
    return weekday % 7;
  }

  void _openDayInfoModal({
    required String dateStr,
    required DateTime date,
    required List<Map<String, dynamic>> entries,
    required bool sabtuAktif,
    required bool isSiswa,
  }) {
    final dow = _flutterWeekdayToSundayZero(date.weekday);
    final pasaran = _getPasaran(date.year, date.month, date.day);
    final hijri = _toHijri(date.year, date.month, date.day);
    final hijriText =
        '${hijri.day} ${_hijriMonths[hijri.month - 1]} ${hijri.year} H';
    final fullLabel =
        '${_dayNames[dow]}, ${date.day} ${_bulanNames[date.month]} ${date.year}';

    showAuroraCenterModal<void>(
      context: context,
      maxWidth: 440,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 10, 14),
            decoration: const BoxDecoration(gradient: AppTheme.sismikGradient),
            child: Row(
              children: [
                const Icon(Icons.calendar_today_rounded,
                    color: Colors.white, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fullLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$pasaran • $hijriText',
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
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (entries.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppTheme.emerald.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_rounded,
                              color: AppTheme.emerald, size: 26),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Hari Efektif KBM Normal',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: Color(0xFF065F46),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  isSiswa
                                      ? 'Kegiatan belajar mengajar rombel Anda berlangsung normal sesuai jadwal.'
                                      : 'Seluruh kegiatan belajar mengajar berlangsung normal sesuai jadwal.',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: Color(0xFF047857),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final he in entries) _buildModalEntryCard(he),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModalEntryCard(Map<String, dynamic> he) {
    final status = he['status']?.toString() ?? 'Non-KBM';
    final isLibur = status == 'Libur';
    final color =
        isLibur ? const Color(0xFFEF4444) : const Color(0xFFD97706);
    final jamMulai = he['jam_mulai'];
    final jamSelesai = he['jam_selesai'];
    final jpLabel = (jamMulai != null && jamSelesai != null)
        ? (jamMulai == jamSelesai
            ? 'JP $jamMulai'
            : 'JP $jamMulai – $jamSelesai')
        : 'Seluruh JP';
    final rombelNames = safeJsonStringList(he['rombel_names']);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  status.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  jpLabel,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1D4ED8),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            he['keterangan']?.toString() ?? '-',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 8),
          if (rombelNames.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFD1FAE5),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'Berlaku untuk Semua Rombel',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF065F46),
                ),
              ),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final rn in rombelNames)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0E7FF),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      rn,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF3730A3),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Kalender Pendidikan',
        gradient: AppTheme.sismikGradient,
        actions: [
          AuroraGlassIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Muat Ulang',
            onPressed: _refresh,
          ),
        ],
      ),
      body: FutureBuilder<CachedResult<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return EmptyModernState(
              icon: Icons.error_outline_rounded,
              title: 'Gagal Memuat Kalender',
              subtitle: '${snapshot.error}',
              action: FilledButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba Lagi'),
              ),
            );
          }

          final result = snapshot.data!;
          final data = result.data;
          final periodik = safeJsonMap(data['periodik']);
          final periodikList = safeJsonMapList(data['periodik_list']);
          final tahunAwal = safeJsonInt(data['tahun_awal'], AppClock.now().year);
          final tahunAkhir = safeJsonInt(data['tahun_akhir'], tahunAwal + 1);
          final sabtuAktif = data['sabtu_aktif'] == true;
          final isSiswa = data['is_siswa'] == true;
          final siswaRombel = safeJsonMap(data['siswa_rombel']);
          final todayStr = data['today']?.toString() ?? '';
          final todayDt = DateTime.tryParse(todayStr) ?? AppClock.now();

          final months = _buildAcademicMonths(tahunAwal, tahunAkhir);
          if (!_initialMonthPicked && months.isNotEmpty) {
            _initialMonthPicked = true;
            final idx = months.indexWhere(
              (m) => m.year == todayDt.year && m.month == todayDt.month,
            );
            _selectedMonthIdx = idx >= 0 ? idx : 0;
          }
          if (_selectedMonthIdx >= months.length) {
            _selectedMonthIdx = 0;
          }

          final rawHe = safeJsonMapList(data['hari_efektif']);
          final byDate = <String, List<Map<String, dynamic>>>{};
          for (final item in rawHe) {
            final tgl = item['tanggal']?.toString() ?? '';
            if (tgl.isEmpty) continue;
            byDate.putIfAbsent(tgl, () => <Map<String, dynamic>>[]).add(item);
          }

          final curMonth = months[_selectedMonthIdx];
          final monthStats = _computeMonthStatsAndEvents(
            year: curMonth.year,
            month: curMonth.month,
            byDate: byDate,
            sabtuAktif: sabtuAktif,
          );

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ResponsiveBodyFrame(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  OfflineSnapshotBanner(
                    fromCache: result.fromCache,
                    cachedAt: result.cachedAt,
                  ),
                  if (periodikList.isNotEmpty) ...[
                    AuroraPickerField<int>(
                      label: 'Tahun Pelajaran',
                      valueText:
                          '${periodik['tahun_pelajaran'] ?? '-'} • ${periodik['semester'] ?? ''}${periodik['aktif'] == 'Ya' ? ' (Aktif)' : ''}',
                      prefixIcon: Icons.school_rounded,
                      accentColor: AppTheme.emerald,
                      compact: true,
                      options: [
                        for (final p in periodikList)
                          AuroraPickerOption<int>(
                            value: safeJsonInt(p['id']),
                            label:
                                '${p['tahun_pelajaran'] ?? '-'} • ${p['semester'] ?? ''}',
                            badge: p['aktif'] == 'Ya' ? 'Aktif' : null,
                            accentColor: AppTheme.emerald,
                          ),
                      ],
                      currentValue: safeJsonInt(periodik['id']),
                      onSelected: (pid) {
                        setState(() {
                          _selectedPeriodikId = pid;
                          _initialMonthPicked = false;
                          _load();
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  _buildLegendAndModeCard(
                    sabtuAktif: sabtuAktif,
                    isSiswa: isSiswa,
                    rombelNama: siswaRombel['nama_rombel']?.toString(),
                  ),
                  const SizedBox(height: 12),
                  _buildMonthTabs(months),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onHorizontalDragEnd: (details) {
                      final vx = details.primaryVelocity ?? 0;
                      if (vx < -250 &&
                          _selectedMonthIdx < months.length - 1) {
                        setState(() => _selectedMonthIdx++);
                      } else if (vx > 250 && _selectedMonthIdx > 0) {
                        setState(() => _selectedMonthIdx--);
                      }
                    },
                    child: _buildCalendarGridCard(
                      year: curMonth.year,
                      month: curMonth.month,
                      byDate: byDate,
                      sabtuAktif: sabtuAktif,
                      todayDt: todayDt,
                      isSiswa: isSiswa,
                      canPrev: _selectedMonthIdx > 0,
                      canNext: _selectedMonthIdx < months.length - 1,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildStatsRow(monthStats),
                  const SizedBox(height: 16),
                  ModernSectionHeader(
                    title: 'Jadwal Libur & Non-KBM',
                    subtitle:
                        '${_bulanNames[curMonth.month]} ${curMonth.year}',
                  ),
                  const SizedBox(height: 10),
                  if (monthStats.events.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.cardBorder),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.event_available_rounded,
                              color: AppTheme.emerald, size: 28),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Tidak ada hari libur atau non-KBM di bulan ini. Seluruh hari kerja berjalan efektif.',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final blk in monthStats.events)
                      _buildEventBlockCard(
                        blk: blk,
                        byDate: byDate,
                        sabtuAktif: sabtuAktif,
                        isSiswa: isSiswa,
                      ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLegendAndModeCard({
    required bool sabtuAktif,
    required bool isSiswa,
    String? rombelNama,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _legendDot(const Color(0xFFEF4444), 'Libur'),
          _legendDot(const Color(0xFFF59E0B), 'Non-KBM'),
          _legendDot(const Color(0xFF3B82F6), 'Sebagian'),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              sabtuAktif ? '6 Hari Kerja' : '5 Hari Kerja',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
              ),
            ),
          ),
          if (isSiswa && rombelNama != null && rombelNama.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFD1FAE5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Rombel $rombelNama',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF065F46),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppTheme.muted,
          ),
        ),
      ],
    );
  }

  Widget _buildMonthTabs(List<({int year, int month})> months) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: months.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (_, idx) {
          final m = months[idx];
          final selected = idx == _selectedMonthIdx;
          return ChoiceChip(
            label: Text('${_bulanShort[m.month]} ${m.year}'),
            selected: selected,
            selectedColor: AppTheme.emerald.withValues(alpha: 0.16),
            labelStyle: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? AppTheme.emerald : AppTheme.muted,
            ),
            onSelected: (_) => setState(() => _selectedMonthIdx = idx),
          );
        },
      ),
    );
  }

  Widget _buildCalendarGridCard({
    required int year,
    required int month,
    required Map<String, List<Map<String, dynamic>>> byDate,
    required bool sabtuAktif,
    required DateTime todayDt,
    required bool isSiswa,
    required bool canPrev,
    required bool canNext,
  }) {
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final firstDow =
        _flutterWeekdayToSundayZero(DateTime(year, month, 1).weekday);
    final totalCells = ((firstDow + daysInMonth + 6) ~/ 7) * 7;
    final hijriSpan = _hijriMonthSpanLabel(year, month);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: AppTheme.softShadow(),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: canPrev
                    ? () => setState(() => _selectedMonthIdx--)
                    : null,
                icon: const Icon(Icons.chevron_left_rounded),
                visualDensity: VisualDensity.compact,
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '${_bulanNames[month]} $year',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                      ),
                    ),
                    Text(
                      hijriSpan,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: canNext
                    ? () => setState(() => _selectedMonthIdx++)
                    : null,
                icon: const Icon(Icons.chevron_right_rounded),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    alignment: Alignment.center,
                    child: Text(
                      _dayHeaders[i],
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: i == 0
                            ? const Color(0xFFEF4444)
                            : i == 5
                                ? AppTheme.emerald
                                : (i == 6 && !sabtuAktif)
                                    ? AppTheme.muted.withValues(alpha: 0.6)
                                    : AppTheme.ink,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const Divider(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: 0.86,
              crossAxisSpacing: 3,
              mainAxisSpacing: 3,
            ),
            itemBuilder: (_, cellIdx) {
              final dayNum = cellIdx - firstDow + 1;
              if (dayNum < 1 || dayNum > daysInMonth) {
                return const SizedBox.shrink();
              }
              final date = DateTime(year, month, dayNum);
              final dow = _flutterWeekdayToSundayZero(date.weekday);
              final dateStr =
                  '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${dayNum.toString().padLeft(2, '0')}';
              final entries = byDate[dateStr] ?? const <Map<String, dynamic>>[];
              final isToday = todayDt.year == year &&
                  todayDt.month == month &&
                  todayDt.day == dayNum;

              final isAhad = dow == 0;
              final isJumat = dow == 5;
              final isSabtuOff = dow == 6 && !sabtuAktif;

              final hasLibur =
                  !isAhad && entries.any((e) => e['status'] == 'Libur');
              final hasNonKbm =
                  !isAhad && entries.any((e) => e['status'] != 'Libur');
              final hasPartial = !isAhad &&
                  entries.any((e) =>
                      safeJsonStringList(e['rombel_names']).isNotEmpty ||
                      (e['jam_mulai'] != null && e['jam_selesai'] != null));

              Color bg = Colors.transparent;
              if (isAhad || hasLibur) {
                bg = const Color(0xFFFEF2F2);
              } else if (hasNonKbm) {
                bg = const Color(0xFFFFFBEB);
              } else if (isSabtuOff) {
                bg = const Color(0xFFF8FAFC);
              } else if (isJumat) {
                bg = const Color(0xFFF0FDF4);
              }

              Color numColor = AppTheme.ink;
              if (isAhad || hasLibur) {
                numColor = const Color(0xFFDC2626);
              } else if (isJumat) {
                numColor = AppTheme.emerald;
              } else if (isSabtuOff) {
                numColor = AppTheme.muted;
              }

              final hijri = _toHijri(year, month, dayNum);
              final pasaran = _getPasaran(year, month, dayNum);
              final tappable = !isAhad && !isSabtuOff;

              return InkWell(
                onTap: tappable
                    ? () => _openDayInfoModal(
                          dateStr: dateStr,
                          date: date,
                          entries: entries,
                          sabtuAktif: sabtuAktif,
                          isSiswa: isSiswa,
                        )
                    : null,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(4, 3, 4, 3),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isToday
                          ? AppTheme.primary
                          : const Color(0xFFE2E8F0),
                      width: isToday ? 1.8 : 0.7,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${hijri.day}',
                            style: TextStyle(
                              fontSize: 8.5,
                              color: AppTheme.muted.withValues(alpha: 0.75),
                            ),
                          ),
                          Text(
                            '$dayNum',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: numColor,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        pasaran,
                        style: const TextStyle(
                          fontSize: 7.8,
                          color: AppTheme.muted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (hasLibur) _tinyDot(const Color(0xFFEF4444)),
                          if (hasNonKbm) _tinyDot(const Color(0xFFF59E0B)),
                          if (hasPartial) _tinyDot(const Color(0xFF3B82F6)),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _tinyDot(Color color) {
    return Container(
      width: 5,
      height: 5,
      margin: const EdgeInsets.symmetric(horizontal: 1.5),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }

  _MonthCalendarStats _computeMonthStatsAndEvents({
    required int year,
    required int month,
    required Map<String, List<Map<String, dynamic>>> byDate,
    required bool sabtuAktif,
  }) {
    final daysInMonth = DateTime(year, month + 1, 0).day;
    var efektif = 0;
    var libur = 0;
    var nonKbm = 0;
    var weekend = 0;

    final categoryItems = <String, List<_DayCategoryItem>>{};

    for (var d = 1; d <= daysInMonth; d++) {
      final date = DateTime(year, month, d);
      final dow = _flutterWeekdayToSundayZero(date.weekday);
      if (dow == 0 || (dow == 6 && !sabtuAktif)) {
        weekend++;
        continue;
      }
      final dateStr =
          '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
      final list = byDate[dateStr] ?? const <Map<String, dynamic>>[];
      if (list.isEmpty) {
        efektif++;
      } else {
        if (list.any((e) => e['status'] == 'Libur')) {
          libur++;
        } else {
          nonKbm++;
        }
        for (final he in list) {
          final rIds = (he['rombel_ids'] as List? ?? const [])
              .map((e) => safeJsonInt(e))
              .toList()
            ..sort();
          final catKey =
              '${he['status']}|${he['keterangan']}|${rIds.join(',')}|${he['jam_mulai'] ?? ''}|${he['jam_selesai'] ?? ''}';
          categoryItems.putIfAbsent(catKey, () => []).add(
                _DayCategoryItem(
                  day: d,
                  dow: dow,
                  dateStr: dateStr,
                  status: he['status']?.toString() ?? 'Non-KBM',
                  keterangan: he['keterangan']?.toString() ?? '-',
                  rombelNames: safeJsonStringList(he['rombel_names']),
                  jamMulai:
                      he['jam_mulai'] != null ? safeJsonInt(he['jam_mulai']) : null,
                  jamSelesai: he['jam_selesai'] != null
                      ? safeJsonInt(he['jam_selesai'])
                      : null,
                ),
              );
        }
      }
    }

    final blocks = <_EventBlock>[];
    for (final items in categoryItems.values) {
      _EventBlock? current;
      for (final item in items) {
        if (current != null && item.day == current.endDay + 1) {
          current.endDay = item.day;
        } else {
          if (current != null) blocks.add(current);
          current = _EventBlock(
            startDay: item.day,
            endDay: item.day,
            startDow: item.dow,
            startDateStr: item.dateStr,
            status: item.status,
            keterangan: item.keterangan,
            rombelNames: item.rombelNames,
            jamMulai: item.jamMulai,
            jamSelesai: item.jamSelesai,
          );
        }
      }
      if (current != null) blocks.add(current);
    }
    blocks.sort((a, b) => a.startDay.compareTo(b.startDay));

    return _MonthCalendarStats(
      efektif: efektif,
      libur: libur,
      nonKbm: nonKbm,
      weekend: weekend,
      events: blocks,
    );
  }

  Widget _buildStatsRow(_MonthCalendarStats s) {
    return Row(
      children: [
        _statPill('Efektif', '${s.efektif}', AppTheme.emerald),
        const SizedBox(width: 6),
        _statPill('Libur', '${s.libur}', const Color(0xFFEF4444)),
        const SizedBox(width: 6),
        _statPill('Non-KBM', '${s.nonKbm}', const Color(0xFFD97706)),
        const SizedBox(width: 6),
        _statPill('Akhir Pekan', '${s.weekend}', AppTheme.muted),
      ],
    );
  }

  Widget _statPill(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10.5,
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

  Widget _buildEventBlockCard({
    required _EventBlock blk,
    required Map<String, List<Map<String, dynamic>>> byDate,
    required bool sabtuAktif,
    required bool isSiswa,
  }) {
    final isLibur = blk.status == 'Libur';
    final color =
        isLibur ? const Color(0xFFEF4444) : const Color(0xFFD97706);

    final dateMain = blk.startDay == blk.endDay
        ? '${blk.startDay}'
        : '${blk.startDay}-${blk.endDay}';
    final dateSub = blk.startDay == blk.endDay
        ? _dayNames[blk.startDow].substring(0, 3).toUpperCase()
        : 'TGL';

    var badge = isLibur ? 'LIBUR' : 'NON-KBM';
    if (blk.jamMulai != null && blk.jamSelesai != null) {
      badge += blk.jamMulai == blk.jamSelesai
          ? ' (JP ${blk.jamMulai})'
          : ' (JP ${blk.jamMulai}-${blk.jamSelesai})';
    }
    badge += blk.rombelNames.isNotEmpty ? ' • SEBAGIAN' : ' • SELURUHNYA';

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
        onTap: () {
          final dt = DateTime.tryParse(blk.startDateStr) ?? AppClock.now();
          _openDayInfoModal(
            dateStr: blk.startDateStr,
            date: dt,
            entries: byDate[blk.startDateStr] ?? const [],
            sabtuAktif: sabtuAktif,
            isSiswa: isSiswa,
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 54,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text(
                      dateMain,
                      style: TextStyle(
                        fontSize: blk.startDay == blk.endDay ? 16 : 13,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                    Text(
                      dateSub,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        badge,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: color,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      blk.keterangan,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    if (blk.rombelNames.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Rombel: ${blk.rombelNames.join(', ')}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppTheme.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayCategoryItem {
  const _DayCategoryItem({
    required this.day,
    required this.dow,
    required this.dateStr,
    required this.status,
    required this.keterangan,
    required this.rombelNames,
    required this.jamMulai,
    required this.jamSelesai,
  });

  final int day;
  final int dow;
  final String dateStr;
  final String status;
  final String keterangan;
  final List<String> rombelNames;
  final int? jamMulai;
  final int? jamSelesai;
}

class _EventBlock {
  _EventBlock({
    required this.startDay,
    required this.endDay,
    required this.startDow,
    required this.startDateStr,
    required this.status,
    required this.keterangan,
    required this.rombelNames,
    required this.jamMulai,
    required this.jamSelesai,
  });

  final int startDay;
  int endDay;
  final int startDow;
  final String startDateStr;
  final String status;
  final String keterangan;
  final List<String> rombelNames;
  final int? jamMulai;
  final int? jamSelesai;
}

class _MonthCalendarStats {
  const _MonthCalendarStats({
    required this.efektif,
    required this.libur,
    required this.nonKbm,
    required this.weekend,
    required this.events,
  });

  final int efektif;
  final int libur;
  final int nonKbm;
  final int weekend;
  final List<_EventBlock> events;
}
