import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/sismik_repository.dart';

class SiswaNilaiScreen extends ConsumerStatefulWidget {
  const SiswaNilaiScreen({super.key});

  @override
  ConsumerState<SiswaNilaiScreen> createState() => _SiswaNilaiScreenState();
}

class _SiswaNilaiScreenState extends ConsumerState<SiswaNilaiScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref.read(sismikRepositoryProvider).fetchSiswaSection(
          '/siswa/nilai',
          'sismik:siswa:nilai',
        );
  }

  Color _scoreColor(num val) {
    if (val >= 85) return AppTheme.emerald;
    if (val >= 75) return AppTheme.primary;
    if (val >= 65) return AppTheme.accentAmber;
    return const Color(0xFFDC2626);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Nilai & Capaian Siswa',
        gradient: AppTheme.sismikGradient,
        actions: [
          AuroraGlassIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh Nilai',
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
                  title: 'Gagal Memuat Nilai',
                  subtitle: '${snapshot.error}',
                  color: const Color(0xFFDC2626),
                ),
              );
            }

            final result = snapshot.data!;
            final data = result.data;
            final periodik = data['periodik'] as Map<String, dynamic>?;
            final totalNilai = (data['total_nilai'] as num?)?.toInt() ?? 0;
            final rataAll =
                (data['rata_rata_keseluruhan'] as num?)?.toDouble() ?? 0;
            final kompeten = (data['mapel_kompeten'] as num?)?.toInt() ?? 0;
            final totalMapel = (data['total_mapel'] as num?)?.toInt() ?? 0;

            final perMapel = (data['per_mapel'] as List? ?? const [])
                .whereType<Map<String, dynamic>>()
                .toList();
            final praktik = (data['penilaian_praktik'] as List? ?? const [])
                .whereType<Map<String, dynamic>>()
                .toList();
            final akbByMapel = (data['akb_by_mapel'] as List? ?? const [])
                .whereType<Map<String, dynamic>>()
                .toList();
            final akbTuntas = (data['akb_tuntas'] as num?)?.toInt() ?? 0;
            final akbTotalSesi =
                (data['akb_total_sesi'] as num?)?.toInt() ?? 0;
            final asesmenSekolah =
                (data['nilai_asesmen_sekolah'] as List? ?? const [])
                    .whereType<Map<String, dynamic>>()
                    .toList();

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
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: HeroAuroraCard(
                        gradient: AppTheme.sismikGradient,
                        shadowColor: AppTheme.emerald,
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.trending_up_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Ringkasan Capaian Akademik',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  Text(
                                    'TP ${periodik['tahun_pelajaran'] ?? '-'} · Semester ${periodik['semester'] ?? '-'}',
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.88),
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  // 1-row 3-KPI strip (matching SISMIK Web)
                  Row(
                    children: [
                      Expanded(
                        child: _CompactNilaiKpi(
                          label: 'Total Nilai',
                          value: '$totalNilai',
                          icon: Icons.assignment_rounded,
                          color: AppTheme.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _CompactNilaiKpi(
                          label: 'Rata-rata',
                          value: rataAll.toStringAsFixed(1),
                          icon: Icons.calculate_rounded,
                          color: AppTheme.emerald,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _CompactNilaiKpi(
                          label: 'Kompeten',
                          value: '$kompeten/$totalMapel',
                          icon: Icons.workspace_premium_rounded,
                          color: AppTheme.accentAmber,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 1. Nilai Proses Mata Pelajaran
                  ModernSectionHeader(
                    title: 'Nilai Proses Mata Pelajaran',
                    subtitle: 'Ketuk kartu mapel untuk melihat riwayat penilaian',
                    accentColor: AppTheme.primary,
                    trailing: _SectionCountPill(
                      text: '${perMapel.length} Mapel',
                      color: AppTheme.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (perMapel.isEmpty)
                    const EmptyModernState(
                      icon: Icons.assignment_outlined,
                      title: 'Belum Ada Nilai Proses',
                      subtitle:
                          'Nilai harian/proses pada periode aktif belum tersedia.',
                      color: AppTheme.primary,
                    )
                  else
                    ...perMapel.map((item) {
                      final mapel = item['mapel']?.toString() ?? '-';
                      final tot = (item['total_nilai'] as num?)?.toInt() ?? 0;
                      final avg = (item['rata_rata'] as num?)?.toDouble() ?? 0;
                      final hi = (item['tertinggi'] as num?)?.toDouble() ?? 0;
                      final lo = (item['terendah'] as num?)?.toDouble() ?? 0;
                      final kompetenMapel = item['status'] == 'kompeten';
                      final sc = _scoreColor(avg);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 9),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: sc.withValues(alpha: 0.24),
                          ),
                          boxShadow: AppTheme.softShadow(sc),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(15),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => _SiswaNilaiMapelDetailScreen(
                                  mapelData: item,
                                  periodik: periodik,
                                ),
                              ),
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
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                mapel,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 13,
                                                  color: AppTheme.ink,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: [
                                            _StatusBadge(
                                              text: kompetenMapel
                                                  ? 'Kompeten'
                                                  : 'Perlu Perbaikan',
                                              color: kompetenMapel
                                                  ? AppTheme.emerald
                                                  : AppTheme.accentAmber,
                                            ),
                                            Text(
                                              '$tot Nilai · ↑${hi.toStringAsFixed(0)} · ↓${lo.toStringAsFixed(0)}',
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                color: AppTheme.muted,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: sc.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: Text(
                                      avg.toStringAsFixed(1),
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                        color: sc,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: AppTheme.muted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),

                  // 2. Penilaian Praktik
                  const SizedBox(height: 14),
                  ModernSectionHeader(
                    title: 'Penilaian Praktik',
                    subtitle: 'Instrumen & rubrik penilaian praktik guru',
                    accentColor: AppTheme.indigo,
                    trailing: _SectionCountPill(
                      text: '${praktik.length} Instrumen',
                      color: AppTheme.indigo,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (praktik.isEmpty)
                    const _SmallEmptyCard(
                      text: 'Belum ada penilaian praktik pada periode ini.',
                    )
                  else
                    ...praktik.asMap().entries.map(
                          (e) => _PraktikInstrumenCard(
                            ins: e.value,
                            initiallyExpanded: e.key == 0,
                          ),
                        ),

                  // 3. Nilai Asesmen Kompetensi Berkelanjutan (AKB)
                  const SizedBox(height: 14),
                  ModernSectionHeader(
                    title: 'Asesmen Kompetensi Berkelanjutan',
                    subtitle: 'Progres ketuntasan sesi & percobaan CBT',
                    accentColor: AppTheme.secondary,
                    trailing: _SectionCountPill(
                      text: '$akbTuntas/$akbTotalSesi Tuntas',
                      color: AppTheme.secondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (akbByMapel.isEmpty)
                    const _SmallEmptyCard(
                      text: 'Belum ada asesmen kompetensi berkelanjutan pada periode ini.',
                    )
                  else
                    ...akbByMapel.asMap().entries.map(
                          (e) => _AkbMapelCard(
                            mapelData: e.value,
                            initiallyExpanded: e.key == 0,
                          ),
                        ),

                  // 4. Nilai Asesmen Sekolah
                  const SizedBox(height: 14),
                  ModernSectionHeader(
                    title: 'Nilai Asesmen Sekolah',
                    subtitle: 'Hasil asesmen sumatif / ASTS / ASAS semester aktif',
                    accentColor: AppTheme.emerald,
                    trailing: _SectionCountPill(
                      text: '${asesmenSekolah.length} Mapel',
                      color: AppTheme.emerald,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (asesmenSekolah.isEmpty)
                    const _SmallEmptyCard(
                      text: 'Belum ada nilai asesmen sekolah untuk periode ini.',
                    )
                  else
                    ...asesmenSekolah.map((group) {
                      final mapel = group['mata_pelajaran']?.toString() ?? '-';
                      final rows = (group['asesmen'] as List? ?? const [])
                          .whereType<Map<String, dynamic>>()
                          .toList();
                      return Container(
                        margin: const EdgeInsets.only(bottom: 9),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(color: AppTheme.cardBorder),
                          boxShadow: AppTheme.softShadow(),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    mapel,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${rows.length} asesmen',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppTheme.muted,
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 14),
                            ...rows.map((r) {
                              final val =
                                  (r['nilai'] as num?)?.toDouble() ?? 0;
                              final c = _scoreColor(val);
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            r['jenis_asesmen']?.toString() ??
                                                '-',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.ink,
                                            ),
                                          ),
                                          Text(
                                            '${r['semester'] ?? ''} · ${r['tahun_pelajaran'] ?? ''}',
                                            style: const TextStyle(
                                              fontSize: 10.2,
                                              color: AppTheme.muted,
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
                                        color: c.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(9),
                                      ),
                                      child: Text(
                                        val.toStringAsFixed(1),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                          color: c,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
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

class _SiswaNilaiMapelDetailScreen extends StatelessWidget {
  const _SiswaNilaiMapelDetailScreen({
    required this.mapelData,
    required this.periodik,
  });

  final Map<String, dynamic> mapelData;
  final Map<String, dynamic>? periodik;

  Color _scoreColor(num val) {
    if (val >= 85) return AppTheme.emerald;
    if (val >= 75) return AppTheme.primary;
    if (val >= 65) return AppTheme.accentAmber;
    return const Color(0xFFDC2626);
  }

  @override
  Widget build(BuildContext context) {
    final mapel = mapelData['mapel']?.toString() ?? '-';
    final avg = (mapelData['rata_rata'] as num?)?.toDouble() ?? 0;
    final hi = (mapelData['tertinggi'] as num?)?.toDouble() ?? 0;
    final lo = (mapelData['terendah'] as num?)?.toDouble() ?? 0;
    final list = (mapelData['nilai'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: mapel,
        subtitle: periodik != null
            ? 'Detail Nilai · TP ${periodik!['tahun_pelajaran']} · ${periodik!['semester']}'
            : 'Detail Nilai Mata Pelajaran',
        gradient: AppTheme.sismikGradient,
      ),
      body: ResponsiveBodyFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
          children: [
            Row(
              children: [
                Expanded(
                  child: _CompactNilaiKpi(
                    label: 'Rata-rata',
                    value: avg.toStringAsFixed(1),
                    icon: Icons.calculate_rounded,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _CompactNilaiKpi(
                    label: 'Tertinggi',
                    value: hi.toStringAsFixed(0),
                    icon: Icons.arrow_upward_rounded,
                    color: AppTheme.emerald,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _CompactNilaiKpi(
                    label: 'Terendah',
                    value: lo.toStringAsFixed(0),
                    icon: Icons.arrow_downward_rounded,
                    color: AppTheme.accentAmber,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ModernSectionHeader(
              title: 'Riwayat Penilaian',
              subtitle: '${list.length} catatan penilaian',
              accentColor: AppTheme.primary,
            ),
            const SizedBox(height: 8),
            if (list.isEmpty)
              const EmptyModernState(
                icon: Icons.assignment_outlined,
                title: 'Belum Ada Riwayat',
                subtitle: 'Tidak ada rincian penilaian untuk mapel ini.',
                color: AppTheme.muted,
              )
            else
              ...list.map((n) {
                final nilaiNum = (n['nilai'] as num?)?.toDouble() ?? 0;
                final sc = _scoreColor(nilaiNum);
                final percobaan = n['percobaan_ke'];
                final materi = n['materi']?.toString() ?? '-';
                final ket = n['keterangan']?.toString() ?? '';
                final guru = n['guru']?.toString() ?? '-';
                final tanggal = n['tanggal_penilaian']?.toString() ?? '-';
                final waktuLabel = n['waktu_label']?.toString() ?? '';

                return Container(
                  margin: const EdgeInsets.only(bottom: 9),
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: AppTheme.cardBorder),
                    boxShadow: AppTheme.softShadow(),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_rounded,
                            size: 13.5,
                            color: AppTheme.primary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            tanggal,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 11.8,
                              color: AppTheme.primary,
                            ),
                          ),
                          if (percobaan != null) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE0F2FE),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'Percobaan ke-$percobaan',
                                style: const TextStyle(
                                  fontSize: 9.8,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0369A1),
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: sc.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              nilaiNum.toStringAsFixed(0),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: sc,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 14),
                      _DetailRow(label: 'Materi', value: materi),
                      if (ket.isNotEmpty)
                        _DetailRow(label: 'Keterangan', value: ket),
                      _DetailRow(label: 'Guru', value: guru),
                      if (waktuLabel.isNotEmpty)
                        _DetailRow(label: 'Waktu', value: waktuLabel),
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

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 78,
            child: Text(
              '$label:',
              style: const TextStyle(fontSize: 11.2, color: AppTheme.muted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactNilaiKpi extends StatelessWidget {
  const _CompactNilaiKpi({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.22)),
        boxShadow: AppTheme.softShadow(color),
      ),
      child: Column(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppTheme.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCountPill extends StatelessWidget {
  const _SectionCountPill({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9.8,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _SmallEmptyCard extends StatelessWidget {
  const _SmallEmptyCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 11.8, color: AppTheme.muted),
      ),
    );
  }
}

class _PraktikInstrumenCard extends StatefulWidget {
  const _PraktikInstrumenCard({
    required this.ins,
    this.initiallyExpanded = false,
  });

  final Map<String, dynamic> ins;
  final bool initiallyExpanded;

  @override
  State<_PraktikInstrumenCard> createState() => _PraktikInstrumenCardState();
}

class _PraktikInstrumenCardState extends State<_PraktikInstrumenCard> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  Widget build(BuildContext context) {
    final ins = widget.ins;
    final total = (ins['total'] as num?)?.toDouble();
    final kriteria = (ins['kriteria'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final scoreColor = total == null
        ? AppTheme.muted
        : (total >= 85
            ? AppTheme.emerald
            : (total >= 75 ? AppTheme.primary : const Color(0xFFDC2626)));

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: AppTheme.softShadow(),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.indigo.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.fact_check_rounded,
                      size: 18,
                      color: AppTheme.indigo,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ins['judul']?.toString() ?? '-',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12.8,
                            color: AppTheme.ink,
                          ),
                        ),
                        Text(
                          '${ins['mapel'] ?? '-'} · ${ins['tanggal_penilaian'] ?? '-'}',
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: scoreColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      total != null ? total.toStringAsFixed(1) : '-',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: scoreColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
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
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(height: 10),
                  ...kriteria.map((k) {
                    final label = k['label']?.toString();
                    final skor = (k['nilai_skor'] as num?)?.toDouble();
                    final c = skor == null
                        ? AppTheme.muted
                        : (skor >= 85
                            ? AppTheme.emerald
                            : (skor >= 75
                                ? AppTheme.primary
                                : const Color(0xFFDC2626)));
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              k['nama_kriteria']?.toString() ?? '-',
                              style: const TextStyle(
                                fontSize: 11.8,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.ink,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: c.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              label ?? 'Belum',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: c,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  if ((ins['nama_guru']?.toString() ?? '').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Guru: ${ins['nama_guru']}${ins['materi'] != null ? ' · ${ins['materi']}' : ''}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppTheme.muted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _AkbMapelCard extends StatefulWidget {
  const _AkbMapelCard({
    required this.mapelData,
    this.initiallyExpanded = false,
  });

  final Map<String, dynamic> mapelData;
  final bool initiallyExpanded;

  @override
  State<_AkbMapelCard> createState() => _AkbMapelCardState();
}

class _AkbMapelCardState extends State<_AkbMapelCard> {
  late bool _expanded;
  final Set<int> _openSesi = {};

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.mapelData;
    final sesiList = (m['sesi'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final totalSkor = (m['total_skor'] as num?)?.toDouble() ?? 0;
    final c = totalSkor >= 85
        ? AppTheme.emerald
        : (totalSkor >= 75 ? AppTheme.primary : AppTheme.accentAmber);

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: AppTheme.softShadow(),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.secondary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.layers_rounded,
                      size: 18,
                      color: AppTheme.secondary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m['mata_pelajaran']?.toString() ?? '-',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12.8,
                            color: AppTheme.ink,
                          ),
                        ),
                        Text(
                          '${m['jumlah_sesi'] ?? 0} sesi · ${m['sesi_tuntas'] ?? 0} tuntas',
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: c.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      totalSkor.toStringAsFixed(1),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: c,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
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
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                children: List.generate(sesiList.length, (idx) {
                  final sesi = sesiList[idx];
                  final tuntas = sesi['tuntas'] == true;
                  final terbaik =
                      (sesi['nilai_terbaik'] as num?)?.toDouble() ?? 0;
                  final kkm = (sesi['kkm'] as num?)?.toDouble() ?? 0;
                  final items = (sesi['items'] as List? ?? const [])
                      .whereType<Map<String, dynamic>>()
                      .toList();
                  final isOpen = _openSesi.contains(idx);

                  return Container(
                    margin: const EdgeInsets.only(top: 7),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Column(
                      children: [
                        InkWell(
                          onTap: () => setState(() {
                            if (isOpen) {
                              _openSesi.remove(idx);
                            } else {
                              _openSesi.add(idx);
                            }
                          }),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        sesi['nama_sesi']?.toString() ?? '-',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                          color: AppTheme.ink,
                                        ),
                                      ),
                                      Text(
                                        '${sesi['jumlah_percobaan'] ?? 0}x percobaan · KKM ${kkm.toStringAsFixed(0)}',
                                        style: const TextStyle(
                                          fontSize: 10.2,
                                          color: AppTheme.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                _StatusBadge(
                                  text: tuntas ? 'Tuntas' : 'Belum',
                                  color: tuntas
                                      ? AppTheme.emerald
                                      : AppTheme.accentAmber,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  terbaik.toStringAsFixed(1),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                    color: AppTheme.primary,
                                  ),
                                ),
                                Icon(
                                  isOpen
                                      ? Icons.expand_less_rounded
                                      : Icons.expand_more_rounded,
                                  size: 18,
                                  color: AppTheme.muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (isOpen)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                            child: Column(
                              children: items.map((p) {
                                final nv = (p['nilai'] as num?)?.toDouble() ?? 0;
                                return Container(
                                  margin: const EdgeInsets.only(top: 5),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Percobaan ke-${p['percobaan_ke'] ?? 1} · ${p['nama_sesi_waktu'] ?? '-'}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.ink,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        nv.toStringAsFixed(1),
                                        style: const TextStyle(
                                          fontSize: 11.8,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.primary,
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
                }),
              ),
            ),
        ],
      ),
    );
  }
}
