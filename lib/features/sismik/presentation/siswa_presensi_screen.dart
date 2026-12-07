import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/sismik_repository.dart';

class SiswaPresensiScreen extends ConsumerStatefulWidget {
  const SiswaPresensiScreen({super.key});

  @override
  ConsumerState<SiswaPresensiScreen> createState() =>
      _SiswaPresensiScreenState();
}

class _SiswaPresensiScreenState extends ConsumerState<SiswaPresensiScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;
  String? _tanggalMulai;
  String? _tanggalSelesai;

  static const _statusMeta = [
    ('H', 'Hadir', Color(0xFF059669)),
    ('D', 'Dispen', Color(0xFF2563EB)),
    ('I', 'Izin', Color(0xFF7C3AED)),
    ('S', 'Sakit', Color(0xFFD97706)),
    ('A', 'Alfa', Color(0xFFDC2626)),
    ('B', 'Bolos', Color(0xFF475569)),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final q = <String, dynamic>{
      if (_tanggalMulai != null && _tanggalMulai!.isNotEmpty)
        'tanggal_mulai': _tanggalMulai!,
      if (_tanggalSelesai != null && _tanggalSelesai!.isNotEmpty)
        'tanggal_selesai': _tanggalSelesai!,
    };
    _future = ref.read(sismikRepositoryProvider).fetchSiswaSection(
          '/siswa/presensi',
          'sismik:siswa:presensi:${_tanggalMulai ?? ""}:${_tanggalSelesai ?? ""}',
          query: q.isEmpty ? null : q,
        );
  }

  Future<void> _pickDate({
    required bool isStart,
    required String current,
    required String? minDate,
    required String? maxDate,
  }) async {
    final first = DateTime.tryParse(minDate ?? '') ?? DateTime(2024, 1, 1);
    final last = DateTime.tryParse(maxDate ?? '') ?? DateTime(2030, 12, 31);
    var init = DateTime.tryParse(current) ?? DateTime.now();
    if (init.isBefore(first)) init = first;
    if (init.isAfter(last)) init = last;

    final picked = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: first,
      lastDate: last,
    );
    if (picked == null || !mounted) return;
    final formatted =
        '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    setState(() {
      if (isStart) {
        _tanggalMulai = formatted;
      } else {
        _tanggalSelesai = formatted;
      }
      _load();
    });
  }

  Future<void> _openDetailModal({
    required String title,
    required String filterType,
    required String filterValue,
    required Color accentColor,
    String? tanggalMulai,
    String? tanggalSelesai,
  }) async {
    final future = ref.read(sismikRepositoryProvider).fetchSiswaPresensiDetail(
          filterType: filterType,
          filterValue: filterValue,
          tanggalMulai: tanggalMulai,
          tanggalSelesai: tanggalSelesai,
        );

    await showAuroraCenterModal<void>(
      context: context,
      maxWidth: 480,
      maxHeightFraction: 0.84,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  accentColor,
                  Color.lerp(accentColor, const Color(0xFF0F172A), 0.28) ??
                      accentColor,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.list_alt_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
          Flexible(
            child: FutureBuilder<Map<String, dynamic>>(
              future: future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const SizedBox(
                    height: 220,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snap.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(20),
                    child: EmptyModernState(
                      icon: Icons.error_outline_rounded,
                      title: 'Gagal Memuat Detail',
                      subtitle: '${snap.error}',
                      color: const Color(0xFFDC2626),
                    ),
                  );
                }

                final rows = (snap.data?['data'] as List? ?? const [])
                    .whereType<Map<String, dynamic>>()
                    .toList();
                if (rows.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: EmptyModernState(
                      icon: Icons.inbox_rounded,
                      title: 'Tidak Ada Data Presensi',
                      subtitle:
                          'Belum ada catatan presensi pada kriteria dan rentang tanggal ini.',
                      color: AppTheme.muted,
                    ),
                  );
                }

                // Kelompokkan berdasarkan hari & tanggal (seperti SISMIK Web)
                final grouped = <String, List<Map<String, dynamic>>>{};
                for (final row in rows) {
                  final key =
                      '${row['hari'] ?? ''}, ${row['tanggal'] ?? '-'}';
                  grouped.putIfAbsent(key, () => []).add(row);
                }

                return ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(14),
                  itemCount: grouped.length,
                  itemBuilder: (_, idx) {
                    final dateTitle = grouped.keys.elementAt(idx);
                    final items = grouped[dateTitle]!;
                    return _PresensiDateGroupCard(
                      dateTitle: dateTitle,
                      items: items,
                      accentColor: accentColor,
                      initiallyExpanded: idx < 3,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Presensi KBM Siswa',
        gradient: AppTheme.sismikGradient,
        actions: [
          AuroraGlassIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh Presensi',
            onPressed: () => setState(_load),
          ),
        ],
      ),
      body: ResponsiveBodyFrame(
        child: FutureBuilder<CachedResult<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: EmptyModernState(
                  icon: Icons.error_outline_rounded,
                  title: 'Gagal Memuat Presensi',
                  subtitle: '${snapshot.error}',
                  color: const Color(0xFFDC2626),
                ),
              );
            }

            final result = snapshot.data!;
            final data = result.data;
            final periodik = data['periodik'] as Map<String, dynamic>?;
            final mulai = data['tanggal_mulai']?.toString() ?? '';
            final selesai = data['tanggal_selesai']?.toString() ?? '';
            final minDate = data['min_date']?.toString();
            final maxDate = data['max_date']?.toString();
            final summary =
                (data['summary'] as Map<String, dynamic>?) ?? const {};
            final totalHari =
                (data['total_hari'] as Map<String, dynamic>?) ?? const {};
            final perMapel = (data['per_mapel'] as List? ?? const [])
                .whereType<Map<String, dynamic>>()
                .toList();

            final totalPresensi = (summary['total'] as num?)?.toInt() ?? 0;
            final totalHadir = (summary['hadir'] as num?)?.toInt() ?? 0;
            final persenAll = (summary['persentase_kehadiran'] as num?)?.toDouble() ??
                (totalPresensi > 0 ? (totalHadir / totalPresensi) * 100 : 0);

            return RefreshIndicator(
              onRefresh: () async => setState(_load),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
                children: [
                  OfflineSnapshotBanner(
                    fromCache: result.fromCache,
                    cachedAt: result.cachedAt,
                  ),
                  if (periodik != null)
                    HeroAuroraCard(
                      gradient: AppTheme.sismikGradient,
                      shadowColor: AppTheme.emerald,
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: const Icon(
                                  Icons.calendar_month_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'TP ${periodik['tahun_pelajaran'] ?? '-'} · ${periodik['semester'] ?? '-'}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      'Total $totalPresensi sesi tercatat ($totalHadir hadir)',
                                      style: TextStyle(
                                        color:
                                            Colors.white.withValues(alpha: 0.88),
                                        fontSize: 11,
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
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '${persenAll.toStringAsFixed(1)}%',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: (persenAll / 100).clamp(0.0, 1.0),
                              minHeight: 6,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.22),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 10),
                  // Filter Tanggal
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _DateRangeField(
                            label: 'Dari',
                            value: mulai,
                            onTap: () => _pickDate(
                              isStart: true,
                              current: mulai,
                              minDate: minDate,
                              maxDate: maxDate,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _DateRangeField(
                            label: 'Sampai',
                            value: selesai,
                            onTap: () => _pickDate(
                              isStart: false,
                              current: selesai,
                              minDate: minDate,
                              maxDate: maxDate,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Kartu Statistik 1 Baris (H, D, I, S, A, B) — dapat diklik
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: AppTheme.cardBorder),
                      boxShadow: AppTheme.softShadow(),
                    ),
                    child: Row(
                      children: _statusMeta.map((meta) {
                        final code = meta.$1;
                        final label = meta.$2;
                        final color = meta.$3;
                        final apiKey = switch (code) {
                          'H' => 'hadir',
                          'D' => 'dispen',
                          'I' => 'izin',
                          'S' => 'sakit',
                          'A' => 'alfa',
                          _ => 'bolos',
                        };
                        final count = (summary[apiKey] as num?)?.toInt() ?? 0;
                        final hariCount =
                            (totalHari[apiKey] as num?)?.toInt() ?? 0;
                        return Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => _openDetailModal(
                              title: 'Rincian Presensi: $label',
                              filterType: 'kategori',
                              filterValue: code,
                              accentColor: color,
                              tanggalMulai: mulai,
                              tanggalSelesai: selesai,
                            ),
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              padding: const EdgeInsets.symmetric(
                                vertical: 7,
                                horizontal: 2,
                              ),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: color.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '$count',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: color,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 9.2,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                  Text(
                                    '$hariCount hr',
                                    maxLines: 1,
                                    style: const TextStyle(
                                      fontSize: 8.2,
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ModernSectionHeader(
                    title: 'Rekap Per Mata Pelajaran',
                    subtitle: 'Ketuk kartu mapel untuk melihat detail pertemuan',
                    accentColor: AppTheme.emerald,
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.emerald.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${perMapel.length} Mapel',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.emerald,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (perMapel.isEmpty)
                    const EmptyModernState(
                      icon: Icons.fact_check_outlined,
                      title: 'Belum Ada Data Presensi Mapel',
                      subtitle:
                          'Belum ada catatan kehadiran KBM pada rentang tanggal ini.',
                      color: AppTheme.emerald,
                    )
                  else
                    ...perMapel.map((m) {
                      final mapel = m['mata_pelajaran']?.toString() ??
                          m['mapel']?.toString() ??
                          '-';
                      final hasAlt = m['has_alternatif'] == true;
                      final altName = m['nama_alternatif']?.toString() ?? '';
                      final h = (m['hadir'] as num?)?.toInt() ?? 0;
                      final d = (m['dispen'] as num?)?.toInt() ?? 0;
                      final i = (m['izin'] as num?)?.toInt() ?? 0;
                      final s = (m['sakit'] as num?)?.toInt() ?? 0;
                      final a = (m['alfa'] as num?)?.toInt() ?? 0;
                      final b = (m['bolos'] as num?)?.toInt() ?? 0;
                      final tot = (m['total'] as num?)?.toInt() ?? 0;
                      final persen = (m['persentase'] as num?)?.toDouble() ??
                          (tot > 0 ? (h / tot) * 100 : 0);
                      final pctColor = persen >= 90
                          ? AppTheme.emerald
                          : (persen >= 75
                              ? AppTheme.accentAmber
                              : const Color(0xFFDC2626));

                      return Container(
                        margin: const EdgeInsets.only(bottom: 9),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: pctColor.withValues(alpha: 0.22),
                          ),
                          boxShadow: AppTheme.softShadow(pctColor),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(15),
                            onTap: () => _openDetailModal(
                              title: 'Rincian: $mapel',
                              filterType: 'mapel',
                              filterValue: mapel,
                              accentColor: AppTheme.emerald,
                              tanggalMulai: mulai,
                              tanggalSelesai: selesai,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          mapel,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13,
                                            color: AppTheme.ink,
                                          ),
                                        ),
                                        if (hasAlt && altName.isNotEmpty)
                                          Padding(
                                            padding:
                                                const EdgeInsets.only(top: 2),
                                            child: Text(
                                              'Termasuk: $altName',
                                              style: const TextStyle(
                                                fontSize: 10.2,
                                                fontWeight: FontWeight.w600,
                                                color: AppTheme.accentAmber,
                                              ),
                                            ),
                                          ),
                                        const SizedBox(height: 7),
                                        Wrap(
                                          spacing: 5,
                                          runSpacing: 4,
                                          children: [
                                            _MiniStatusBadge(
                                              code: 'H',
                                              count: h,
                                              color: const Color(0xFF059669),
                                            ),
                                            _MiniStatusBadge(
                                              code: 'D',
                                              count: d,
                                              color: const Color(0xFF2563EB),
                                            ),
                                            _MiniStatusBadge(
                                              code: 'I',
                                              count: i,
                                              color: const Color(0xFF7C3AED),
                                            ),
                                            _MiniStatusBadge(
                                              code: 'S',
                                              count: s,
                                              color: const Color(0xFFD97706),
                                            ),
                                            _MiniStatusBadge(
                                              code: 'A',
                                              count: a,
                                              color: const Color(0xFFDC2626),
                                            ),
                                            if (b > 0)
                                              _MiniStatusBadge(
                                                code: 'B',
                                                count: b,
                                                color: const Color(0xFF475569),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Column(
                                    children: [
                                      Container(
                                        width: 46,
                                        height: 46,
                                        decoration: BoxDecoration(
                                          color: pctColor.withValues(alpha: 0.12),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color:
                                                pctColor.withValues(alpha: 0.3),
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          '${persen.toStringAsFixed(0)}%',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            color: pctColor,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$tot ses',
                                        style: const TextStyle(
                                          fontSize: 9,
                                          color: AppTheme.muted,
                                        ),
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
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DateRangeField extends StatelessWidget {
  const _DateRangeField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.cardBorder),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_rounded,
              size: 13,
              color: AppTheme.emerald,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '$label: ${value.isEmpty ? '-' : value}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStatusBadge extends StatelessWidget {
  const _MiniStatusBadge({
    required this.code,
    required this.count,
    required this.color,
  });

  final String code;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$code:$count',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _PresensiDateGroupCard extends StatefulWidget {
  const _PresensiDateGroupCard({
    required this.dateTitle,
    required this.items,
    required this.accentColor,
    this.initiallyExpanded = true,
  });

  final String dateTitle;
  final List<Map<String, dynamic>> items;
  final Color accentColor;
  final bool initiallyExpanded;

  @override
  State<_PresensiDateGroupCard> createState() => _PresensiDateGroupCardState();
}

class _PresensiDateGroupCardState extends State<_PresensiDateGroupCard> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.event_note_rounded,
                    size: 16,
                    color: widget.accentColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.dateTitle,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.2,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: widget.accentColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${widget.items.length}',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: widget.accentColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    _expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: AppTheme.muted,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: Column(
                children: widget.items.map((item) {
                  final kode = item['presensi']?.toString() ?? '-';
                  final (label, color) = switch (kode) {
                    'H' => ('Hadir', const Color(0xFF059669)),
                    'D' => ('Dispen', const Color(0xFF2563EB)),
                    'I' => ('Izin', const Color(0xFF7C3AED)),
                    'S' => ('Sakit', const Color(0xFFD97706)),
                    'A' => ('Alfa', const Color(0xFFDC2626)),
                    'B' => ('Bolos', const Color(0xFF475569)),
                    _ => (kode, AppTheme.muted),
                  };
                  return Container(
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border(
                        left: BorderSide(color: color, width: 3.5),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item['mapel']?.toString() ?? '-',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                  color: AppTheme.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${item['guru'] ?? '-'} · ${item['jam']?.toString().isNotEmpty == true ? item['jam'] : '-'}',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: AppTheme.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}
