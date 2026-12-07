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
  final Set<String> _expandedBlocks = <String>{};

  static const _allBlockKeys = ['proses', 'praktik', 'akb', 'asesmen'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _toggleBlock(String key) {
    setState(() {
      if (_expandedBlocks.contains(key)) {
        _expandedBlocks.remove(key);
      } else {
        _expandedBlocks.add(key);
      }
    });
  }

  void _toggleAllBlocks() {
    setState(() {
      if (_expandedBlocks.length == _allBlockKeys.length) {
        _expandedBlocks.clear();
      } else {
        _expandedBlocks
          ..clear()
          ..addAll(_allBlockKeys);
      }
    });
  }

  void _load() {
    _future = ref.read(sismikRepositoryProvider).fetchSiswaSection(
          '/siswa/nilai',
          'sismik:siswa:nilai:v2',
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
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final result = snapshot.data!;
            final data = result.data;
            final periodikMap = safeJsonMap(data['periodik']);
            final periodik = periodikMap.isEmpty ? null : periodikMap;
            final totalNilai = safeJsonInt(data['total_nilai']);
            final rataAll = safeJsonDouble(data['rata_rata_keseluruhan']);
            final kompeten = safeJsonInt(data['mapel_kompeten']);
            final totalMapel = safeJsonInt(data['total_mapel']);

            final perMapel = safeJsonMapList(data['per_mapel']);
            final praktik = safeJsonMapList(data['penilaian_praktik']);
            final akbByMapel = safeJsonMapList(data['akb_by_mapel']);
            final akbTuntas = safeJsonInt(data['akb_tuntas']);
            final akbTotalSesi = safeJsonInt(data['akb_total_sesi']);
            final asesmenSekolah =
                safeJsonMapList(data['nilai_asesmen_sekolah']);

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
                  const SizedBox(height: 14),
                  ModernSectionHeader(
                    title: 'Jenis Penilaian',
                    subtitle: 'Ketuk setiap blok untuk buka/tutup rincian',
                    accentColor: AppTheme.primary,
                    trailing: InkWell(
                      onTap: _toggleAllBlocks,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppTheme.primary.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _expandedBlocks.length == _allBlockKeys.length
                                  ? Icons.unfold_less_rounded
                                  : Icons.unfold_more_rounded,
                              size: 14,
                              color: AppTheme.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _expandedBlocks.length == _allBlockKeys.length
                                  ? 'Tutup Semua'
                                  : 'Buka Semua',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // 1. Blok Nilai Proses Mata Pelajaran
                  _CollapsibleNilaiBlock(
                    title: 'Nilai Proses Mata Pelajaran',
                    subtitle: 'Ketuk kartu mapel untuk riwayat penilaian',
                    badgeText: '${perMapel.length} Mapel',
                    icon: Icons.menu_book_rounded,
                    accentColor: AppTheme.primary,
                    expanded: _expandedBlocks.contains('proses'),
                    onToggle: () => _toggleBlock('proses'),
                    children: perMapel.isEmpty
                        ? const [
                            _SmallEmptyCard(
                              text:
                                  'Belum ada nilai harian/proses pada periode aktif.',
                            ),
                          ]
                        : perMapel.map((item) {
                            final mapel = item['mapel']?.toString() ?? '-';
                            final tot = safeJsonInt(item['total_nilai']);
                            final avg = safeJsonDouble(item['rata_rata']);
                            final hi = safeJsonDouble(item['tertinggi']);
                            final lo = safeJsonDouble(item['terendah']);
                            final kompetenMapel = item['status'] == 'kompeten';
                            final sc = _scoreColor(avg);

                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                color: AppTheme.surface,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: sc.withValues(alpha: 0.24),
                                ),
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(13),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          _SiswaNilaiMapelDetailScreen(
                                        mapelData: item,
                                        periodik: periodik,
                                      ),
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(11),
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
                                                  fontSize: 12.6,
                                                  color: AppTheme.ink,
                                                ),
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
                                                      fontSize: 10.2,
                                                      color: AppTheme.muted,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: sc.withValues(alpha: 0.12),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            avg.toStringAsFixed(1),
                                            style: TextStyle(
                                              fontSize: 13.8,
                                              fontWeight: FontWeight.w800,
                                              color: sc,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          size: 18,
                                          color: AppTheme.muted,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                  ),

                  // 2. Blok Penilaian Praktik
                  _CollapsibleNilaiBlock(
                    title: 'Penilaian Praktik',
                    subtitle: 'Instrumen & rubrik penilaian praktik guru',
                    badgeText: '${praktik.length} Instrumen',
                    icon: Icons.fact_check_rounded,
                    accentColor: AppTheme.indigo,
                    expanded: _expandedBlocks.contains('praktik'),
                    onToggle: () => _toggleBlock('praktik'),
                    children: praktik.isEmpty
                        ? const [
                            _SmallEmptyCard(
                              text:
                                  'Belum ada penilaian praktik pada periode ini.',
                            ),
                          ]
                        : praktik
                            .asMap()
                            .entries
                            .map(
                              (e) => _PraktikInstrumenCard(
                                ins: e.value,
                                initiallyExpanded: e.key == 0,
                              ),
                            )
                            .toList(),
                  ),

                  // 3. Blok Nilai Asesmen Kompetensi Berkelanjutan (AKB)
                  _CollapsibleNilaiBlock(
                    title: 'Asesmen Kompetensi Berkelanjutan',
                    subtitle: 'Progres ketuntasan sesi & percobaan CBT',
                    badgeText: '$akbTuntas/$akbTotalSesi Tuntas',
                    icon: Icons.layers_rounded,
                    accentColor: AppTheme.secondary,
                    expanded: _expandedBlocks.contains('akb'),
                    onToggle: () => _toggleBlock('akb'),
                    children: akbByMapel.isEmpty
                        ? const [
                            _SmallEmptyCard(
                              text:
                                  'Belum ada asesmen kompetensi berkelanjutan pada periode ini.',
                            ),
                          ]
                        : akbByMapel
                            .asMap()
                            .entries
                            .map(
                              (e) => _AkbMapelCard(
                                mapelData: e.value,
                                initiallyExpanded: e.key == 0,
                              ),
                            )
                            .toList(),
                  ),

                  // 4. Blok Nilai Asesmen Sekolah
                  _CollapsibleNilaiBlock(
                    title: 'Nilai Asesmen Sekolah',
                    subtitle: 'Hasil sumatif / ASTS / ASAS semester aktif',
                    badgeText: '${asesmenSekolah.length} Mapel',
                    icon: Icons.school_rounded,
                    accentColor: AppTheme.emerald,
                    expanded: _expandedBlocks.contains('asesmen'),
                    onToggle: () => _toggleBlock('asesmen'),
                    children: asesmenSekolah.isEmpty
                        ? const [
                            _SmallEmptyCard(
                              text:
                                  'Belum ada nilai asesmen sekolah untuk periode ini.',
                            ),
                          ]
                        : asesmenSekolah.map((group) {
                            final mapel =
                                group['mata_pelajaran']?.toString() ?? '-';
                            final rows = safeJsonMapList(group['asesmen']);
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                color: AppTheme.surface,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(color: AppTheme.cardBorder),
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
                                            fontSize: 12.6,
                                            color: AppTheme.ink,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '${rows.length} asesmen',
                                        style: const TextStyle(
                                          fontSize: 10.2,
                                          color: AppTheme.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Divider(height: 12),
                                  ...rows.map((r) {
                                    final val = safeJsonDouble(r['nilai']);
                                    final c = _scoreColor(val);
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 5),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  r['jenis_asesmen']
                                                          ?.toString() ??
                                                      '-',
                                                  style: const TextStyle(
                                                    fontSize: 11.8,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppTheme.ink,
                                                  ),
                                                ),
                                                Text(
                                                  '${r['semester'] ?? ''} · ${r['tahun_pelajaran'] ?? ''}',
                                                  style: const TextStyle(
                                                    fontSize: 10,
                                                    color: AppTheme.muted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: c.withValues(alpha: 0.12),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              val.toStringAsFixed(1),
                                              style: TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 12.5,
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
                          }).toList(),
                  ),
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
    final avg = safeJsonDouble(mapelData['rata_rata']);
    final hi = safeJsonDouble(mapelData['tertinggi']);
    final lo = safeJsonDouble(mapelData['terendah']);
    final list = safeJsonMapList(mapelData['nilai']);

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
                final nilaiNum = safeJsonDouble(n['nilai']);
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

class _CollapsibleNilaiBlock extends StatelessWidget {
  const _CollapsibleNilaiBlock({
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.icon,
    required this.accentColor,
    required this.expanded,
    required this.onToggle,
    required this.children,
  });

  final String title;
  final String subtitle;
  final String badgeText;
  final IconData icon;
  final Color accentColor;
  final bool expanded;
  final VoidCallback onToggle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: expanded
              ? accentColor.withValues(alpha: 0.35)
              : AppTheme.cardBorder,
        ),
        boxShadow: AppTheme.softShadow(expanded ? accentColor : null),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onToggle,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: expanded
                      ? accentColor.withValues(alpha: 0.06)
                      : Colors.white,
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(icon, size: 18, color: accentColor),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: AppTheme.ink,
                            ),
                          ),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 10.2,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    _SectionCountPill(text: badgeText, color: accentColor),
                    const SizedBox(width: 4),
                    Icon(
                      expanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      color: accentColor,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (expanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(11, 10, 11, 6),
              child: Column(children: children),
            ),
          ],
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
    final total = trySafeJsonDouble(ins['total']);
    final kriteria = safeJsonMapList(ins['kriteria']);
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
                    final skor = trySafeJsonDouble(k['nilai_skor']);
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
    final sesiList = safeJsonMapList(m['sesi']);
    final totalSkor = safeJsonDouble(m['total_skor']);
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
                  final terbaik = safeJsonDouble(sesi['nilai_terbaik']);
                  final kkm = safeJsonDouble(sesi['kkm']);
                  final items = safeJsonMapList(sesi['items']);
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
                                final nv = safeJsonDouble(p['nilai']);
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
