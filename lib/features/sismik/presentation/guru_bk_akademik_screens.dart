import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/sismik_repository.dart';
import 'guru_penilaian_modals.dart';

// ==================== POTENSI KULIAH & VALIDASI GURU BK ====================

class BkPotensiKuliahScreen extends ConsumerStatefulWidget {
  const BkPotensiKuliahScreen({super.key});

  @override
  ConsumerState<BkPotensiKuliahScreen> createState() =>
      _BkPotensiKuliahScreenState();
}

class _BkPotensiKuliahScreenState extends ConsumerState<BkPotensiKuliahScreen> {
  final _searchCtrl = TextEditingController();
  String _angkatan = '';
  String _rombel = '';
  List<String> _angkatanList = [];
  List<String> _rombelList = [];
  Map<String, dynamic> _stats = const {};
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String? _error;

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
      final res = await ref.read(sismikRepositoryProvider).fetchBkPotensiKuliah(
            angkatan: _angkatan,
            rombel: _rombel,
            search: _searchCtrl.text.trim(),
          );
      if (mounted) {
        setState(() {
          _angkatanList = SismikRepository.safeJsonStringList(res['angkatan_list']);
          _rombelList = SismikRepository.safeJsonStringList(res['rombel_list']);
          _stats = SismikRepository.safeJsonMap(res['stats']);
          _rows = SismikRepository.safeJsonMapList(res['rows']);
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

  Future<void> _openValidasiModal(int siswaId) async {
    final repo = ref.read(sismikRepositoryProvider);
    final detail = await repo.fetchBkPotensiKuliahDetail(siswaId);
    if (!mounted) return;

    final siswa = SismikRepository.safeJsonMap(detail['siswa']);
    final validasi = SismikRepository.safeJsonMap(detail['validasi']);
    final riwayat = SismikRepository.safeJsonMapList(detail['riwayat_nilai']);
    final rataTotal = SismikRepository.trySafeJsonDouble(detail['rata_total']);

    String eligible = (validasi['eligible'] ?? 'Tidak').toString();
    final ekonomiCtrl = TextEditingController(
        text: (validasi['keadaan_ekonomi'] ?? '').toString());
    final keluargaCtrl = TextEditingController(
        text: (validasi['dukungan_keluarga'] ?? '').toString());
    final temanCtrl = TextEditingController(
        text: (validasi['keadaan_pertemanan'] ?? '').toString());
    final catatanCtrl =
        TextEditingController(text: (validasi['catatan_lain'] ?? '').toString());

    final changed = await showAuroraCenterModal<bool>(
      context: context,
      title: 'Validasi Guru BK',
      subtitle: '${siswa['nama'] ?? '-'} • NISN ${siswa['nisn'] ?? '-'}',
      child: StatefulBuilder(
        builder: (ctx, setModal) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (riwayat.isNotEmpty) ...[
              Text(
                'Rata-rata Raport (Sem 1-5): ${rataTotal?.toStringAsFixed(2) ?? '-'}',
                style: const TextStyle(
                    fontWeight: FontWeight.w800, color: AppTheme.primaryDark),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: riwayat.map((r) {
                  return Chip(
                    label: Text(
                      'S${r['semester_ke']}: ${r['rata_rata'] ?? '-'}',
                      style: const TextStyle(fontSize: 11),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
            ],
            AuroraPickerField(
              label: 'Status Eligible SNBP',
              valueText: eligible,
              onTap: () async {
                final p = await showAuroraOptionPickerModal<String>(
                  context: ctx,
                  title: 'Status Eligible',
                  options: const [
                    AuroraPickerOption(value: 'Ya', label: 'Ya (Eligible)'),
                    AuroraPickerOption(value: 'Tidak', label: 'Tidak'),
                  ],
                  selectedValue: eligible,
                );
                if (p != null) setModal(() => eligible = p);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ekonomiCtrl,
              decoration: const InputDecoration(labelText: 'Keadaan Ekonomi'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: keluargaCtrl,
              decoration: const InputDecoration(labelText: 'Dukungan Keluarga'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: temanCtrl,
              decoration:
                  const InputDecoration(labelText: 'Keadaan Pertemanan'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: catatanCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Catatan Lain BK'),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (validasi.isNotEmpty)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        await repo.resetBkValidasi(siswaId);
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      },
                      child: const Text('Reset',
                          style: const TextStyle(color: Color(0xFFDC2626))),
                    ),
                  ),
                if (validasi.isNotEmpty) const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: () async {
                      await repo.saveBkValidasi(siswaId, {
                        'eligible': eligible,
                        'keadaan_ekonomi': ekonomiCtrl.text.trim(),
                        'dukungan_keluarga': keluargaCtrl.text.trim(),
                        'keadaan_pertemanan': temanCtrl.text.trim(),
                        'catatan_lain': catatanCtrl.text.trim(),
                      });
                      if (ctx.mounted) Navigator.of(ctx).pop(true);
                    },
                    child: const Text('Simpan Validasi'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(
        title: 'Potensi Kuliah & Validasi',
        subtitle: 'Monitoring pilihan PTN & status eligible',
        gradient: AppTheme.sismikGradient,
      ),
      body: ResponsiveBodyFrame(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: AuroraPickerField(
                          label: 'Angkatan',
                          valueText: _angkatan.isEmpty ? 'Default' : _angkatan,
                          onTap: () async {
                            final p = await showAuroraOptionPickerModal<String>(
                              context: context,
                              title: 'Pilih Angkatan',
                              options: [
                                const AuroraPickerOption(
                                    value: '', label: 'Semua / Default'),
                                ..._angkatanList.map((a) =>
                                    AuroraPickerOption(value: a, label: a)),
                              ],
                              selectedValue: _angkatan,
                            );
                            if (p != null) {
                              setState(() => _angkatan = p);
                              _load();
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AuroraPickerField(
                          label: 'Rombel',
                          valueText: _rombel.isEmpty ? 'Semua' : _rombel,
                          onTap: () async {
                            final p = await showAuroraOptionPickerModal<String>(
                              context: context,
                              title: 'Pilih Rombel',
                              options: [
                                const AuroraPickerOption(
                                    value: '', label: 'Semua Rombel'),
                                ..._rombelList.map((r) =>
                                    AuroraPickerOption(value: r, label: r)),
                              ],
                              selectedValue: _rombel,
                            );
                            if (p != null) {
                              setState(() => _rombel = p);
                              _load();
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _searchCtrl,
                    onSubmitted: (_) => _load(),
                    decoration: InputDecoration(
                      hintText: 'Cari nama, NISN, atau PTN...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.arrow_forward_rounded),
                        onPressed: _load,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _StatPill('Total',
                          '${SismikRepository.safeJsonInt(_stats['total'])}',
                          AppTheme.primaryDark),
                      const SizedBox(width: 8),
                      _StatPill('Eligible',
                          '${SismikRepository.safeJsonInt(_stats['eligible'])}',
                          AppTheme.emerald),
                      const SizedBox(width: 8),
                      _StatPill(
                          'Belum',
                          '${SismikRepository.safeJsonInt(_stats['belum_eligible'])}',
                          AppTheme.accentAmber),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? EmptyModernState(
                          icon: Icons.error_outline_rounded,
                          title: 'Gagal memuat data',
                          subtitle: _error!,
                        )
                      : _rows.isEmpty
                          ? const EmptyModernState(
                              icon: Icons.school_outlined,
                              title: 'Belum ada data potensi kuliah',
                              subtitle: 'Coba ubah filter angkatan atau rombel.',
                            )
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                                itemCount: _rows.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (_, i) {
                                  final r = _rows[i];
                                  final sid = SismikRepository.safeJsonInt(
                                      r['siswa_id']);
                                  final eligible = r['eligible'] == 'Ya';
                                  return ModernCard(
                                    onTap: () => _openValidasiModal(sid),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            PenilaianStudentAvatar(
                                              fotoPath:
                                                  r['foto_path']?.toString(),
                                              fotoExists:
                                                  r['foto_exists'] == true,
                                              initials: (r['initials'] ?? 'S')
                                                  .toString(),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    (r['nama'] ?? '-')
                                                        .toString(),
                                                    style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        fontSize: 14),
                                                  ),
                                                  Text(
                                                    '${r['rombel'] ?? '-'} • NISN ${r['nisn'] ?? '-'}',
                                                    style: const TextStyle(
                                                        fontSize: 11.5,
                                                        color: AppTheme
                                                            .textSecondary),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            InkWell(
                                              onTap: () async {
                                                await ref
                                                    .read(
                                                        sismikRepositoryProvider)
                                                    .toggleBkEligible(sid);
                                                _load();
                                              },
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: (eligible
                                                          ? AppTheme.emerald
                                                          : AppTheme.accentAmber)
                                                      .withValues(alpha: 0.14),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          999),
                                                ),
                                                child: Text(
                                                  eligible
                                                      ? 'Eligible'
                                                      : 'Belum Eligible',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w800,
                                                    color: eligible
                                                        ? AppTheme.emerald
                                                        : AppTheme.accentAmber,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        if ((r['pt_1_nama'] ?? '')
                                            .toString()
                                            .isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            'PTN 1: ${r['pt_1_nama']} (${r['pt_1_prodi_1_nama'] ?? '-'})',
                                            style:
                                                const TextStyle(fontSize: 12),
                                          ),
                                        ],
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
            Text(value,
                style: TextStyle(
                    fontSize: 13.5, fontWeight: FontWeight.w900, color: color)),
          ],
        ),
      ),
    );
  }
}

// ==================== REKAP TKA ====================

class BkRekapTkaScreen extends ConsumerStatefulWidget {
  const BkRekapTkaScreen({super.key});

  @override
  ConsumerState<BkRekapTkaScreen> createState() => _BkRekapTkaScreenState();
}

class _BkRekapTkaScreenState extends ConsumerState<BkRekapTkaScreen> {
  final _searchCtrl = TextEditingController();
  String _angkatan = '';
  String _rombel = '';
  List<String> _angkatanList = [];
  List<String> _rombelList = [];
  Map<String, dynamic> _mapelStats = const {};
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;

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
    setState(() => _loading = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchBkRekapTka(
            angkatan: _angkatan,
            rombel: _rombel,
            search: _searchCtrl.text.trim(),
          );
      if (mounted) {
        setState(() {
          _angkatanList = SismikRepository.safeJsonStringList(res['angkatan_list']);
          _rombelList = SismikRepository.safeJsonStringList(res['rombel_list']);
          _mapelStats = SismikRepository.safeJsonMap(res['mapel_stats']);
          _rows = SismikRepository.safeJsonMapList(res['data']);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(
        title: 'Rekap Pilihan TKA',
        subtitle: 'Tes Kemampuan Akademik siswa',
        gradient: AppTheme.sismikGradient,
      ),
      body: ResponsiveBodyFrame(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: AuroraPickerField(
                          label: 'Angkatan',
                          valueText: _angkatan.isEmpty ? 'Semua' : _angkatan,
                          onTap: () async {
                            final p = await showAuroraOptionPickerModal<String>(
                              context: context,
                              title: 'Angkatan',
                              options: [
                                const AuroraPickerOption(
                                    value: '', label: 'Semua'),
                                ..._angkatanList.map((a) =>
                                    AuroraPickerOption(value: a, label: a)),
                              ],
                              selectedValue: _angkatan,
                            );
                            if (p != null) {
                              setState(() => _angkatan = p);
                              _load();
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AuroraPickerField(
                          label: 'Rombel',
                          valueText: _rombel.isEmpty ? 'Semua' : _rombel,
                          onTap: () async {
                            final p = await showAuroraOptionPickerModal<String>(
                              context: context,
                              title: 'Rombel',
                              options: [
                                const AuroraPickerOption(
                                    value: '', label: 'Semua'),
                                ..._rombelList.map((r) =>
                                    AuroraPickerOption(value: r, label: r)),
                              ],
                              selectedValue: _rombel,
                            );
                            if (p != null) {
                              setState(() => _rombel = p);
                              _load();
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _searchCtrl,
                    onSubmitted: (_) => _load(),
                    decoration: InputDecoration(
                      hintText: 'Cari siswa atau mapel TKA...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.arrow_forward_rounded),
                        onPressed: _load,
                      ),
                    ),
                  ),
                  if (_mapelStats.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _mapelStats.entries.take(8).map((e) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Chip(
                              label: Text('${e.key}: ${e.value}',
                                  style: const TextStyle(fontSize: 11)),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _rows.isEmpty
                      ? const EmptyModernState(
                          icon: Icons.quiz_outlined,
                          title: 'Belum ada data TKA',
                          subtitle: 'Tidak ada siswa sesuai filter.',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                          itemCount: _rows.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final r = _rows[i];
                            final p1 = r['pilihan_1']?.toString();
                            final p2 = r['pilihan_2']?.toString();
                            return ModernCard(
                              child: Row(
                                children: [
                                  PenilaianStudentAvatar(
                                    fotoPath: (r['foto_path'] ?? '').toString(),
                                    fotoExists: r['foto_exists'] == true,
                                    initials:
                                        (r['initials'] ?? 'S').toString(),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text((r['nama'] ?? '-').toString(),
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13.5)),
                                        Text(
                                            '${r['rombel'] ?? '-'} • NISN ${r['nisn'] ?? '-'}',
                                            style: const TextStyle(
                                                fontSize: 11.5,
                                                color: AppTheme.muted)),
                                        const SizedBox(height: 4),
                                        Text(
                                          '1. ${p1 ?? '-'}   |   2. ${p2 ?? '-'}',
                                          style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.primaryDark),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== REKAP NILAI RAPORT ====================

class BkRekapRaportScreen extends ConsumerStatefulWidget {
  const BkRekapRaportScreen({super.key});

  @override
  ConsumerState<BkRekapRaportScreen> createState() =>
      _BkRekapRaportScreenState();
}

class _BkRekapRaportScreenState extends ConsumerState<BkRekapRaportScreen> {
  String _angkatan = '';
  String _rombel = '';
  int _semesterKe = 0;
  List<String> _angkatanList = [];
  List<String> _rombelList = [];
  List<Map<String, dynamic>> _students = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchBkRekapRaport(
            angkatan: _angkatan,
            rombel: _rombel,
            semesterKe: _semesterKe,
          );
      if (mounted) {
        setState(() {
          _angkatan = (res['angkatan_selected'] ?? _angkatan).toString();
          _rombel = (res['rombel_selected'] ?? _rombel).toString();
          _angkatanList = SismikRepository.safeJsonStringList(res['angkatan_list']);
          _rombelList = SismikRepository.safeJsonStringList(res['rombel_list']);
          _students = SismikRepository.safeJsonMapList(res['students']);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(
        title: 'Rekap Nilai Raport',
        subtitle: 'Leger nilai raport siswa per rombel',
        gradient: AppTheme.sismikGradient,
      ),
      body: ResponsiveBodyFrame(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: AuroraPickerField(
                      label: 'Angkatan',
                      valueText: _angkatan.isEmpty ? '-' : _angkatan,
                      onTap: () async {
                        final p = await showAuroraOptionPickerModal<String>(
                          context: context,
                          title: 'Angkatan',
                          options: _angkatanList
                              .map((a) => AuroraPickerOption(value: a, label: a))
                              .toList(),
                          selectedValue: _angkatan,
                        );
                        if (p != null) {
                          setState(() {
                            _angkatan = p;
                            _rombel = '';
                          });
                          _load();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AuroraPickerField(
                      label: 'Rombel',
                      valueText: _rombel.isEmpty ? '-' : _rombel,
                      onTap: () async {
                        final p = await showAuroraOptionPickerModal<String>(
                          context: context,
                          title: 'Rombel',
                          options: _rombelList
                              .map((r) => AuroraPickerOption(value: r, label: r))
                              .toList(),
                          selectedValue: _rombel,
                        );
                        if (p != null) {
                          setState(() => _rombel = p);
                          _load();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 96,
                    child: AuroraPickerField(
                      label: 'Sem',
                      valueText: _semesterKe == 0 ? 'Aktif' : 'S$_semesterKe',
                      onTap: () async {
                        final p = await showAuroraOptionPickerModal<int>(
                          context: context,
                          title: 'Semester',
                          options: const [
                            AuroraPickerOption(value: 0, label: 'Aktif'),
                            AuroraPickerOption(value: 1, label: 'Sem 1'),
                            AuroraPickerOption(value: 2, label: 'Sem 2'),
                            AuroraPickerOption(value: 3, label: 'Sem 3'),
                            AuroraPickerOption(value: 4, label: 'Sem 4'),
                            AuroraPickerOption(value: 5, label: 'Sem 5'),
                            AuroraPickerOption(value: 6, label: 'Sem 6'),
                          ],
                          selectedValue: _semesterKe,
                        );
                        if (p != null) {
                          setState(() => _semesterKe = p);
                          _load();
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _students.isEmpty
                      ? const EmptyModernState(
                          icon: Icons.bar_chart_rounded,
                          title: 'Belum ada data raport',
                          subtitle: 'Pilih angkatan dan rombel.',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                          itemCount: _students.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final s = _students[i];
                            final nilaiMap =
                                SismikRepository.safeJsonMap(s['nilai']);
                            final rata = SismikRepository.trySafeJsonDouble(
                                s['rata_rata']);
                            return ModernCard(
                              child: ExpansionTile(
                                tilePadding: EdgeInsets.zero,
                                leading: PenilaianStudentAvatar(
                                  fotoPath: (s['foto_path'] ?? '').toString(),
                                  fotoExists: s['foto_exists'] == true,
                                  initials: (s['initials'] ?? 'S').toString(),
                                ),
                                title: Text(
                                  (s['nama'] ?? '-').toString(),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5),
                                ),
                                subtitle: Text(
                                  'NISN ${s['nisn'] ?? '-'} • Rata-rata: ${rata?.toStringAsFixed(2) ?? '-'}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                children: nilaiMap.entries.map((e) {
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 3, horizontal: 4),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                            child: Text(e.key,
                                                style: const TextStyle(
                                                    fontSize: 12))),
                                        Text(
                                          '${e.value}',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== RIWAYAT AKADEMIK SISWA ====================

class BkRiwayatAkademikScreen extends ConsumerStatefulWidget {
  const BkRiwayatAkademikScreen({super.key, this.initialNisn});
  final String? initialNisn;

  @override
  ConsumerState<BkRiwayatAkademikScreen> createState() =>
      _BkRiwayatAkademikScreenState();
}

class _BkRiwayatAkademikScreenState
    extends ConsumerState<BkRiwayatAkademikScreen> {
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  Map<String, dynamic>? _detail;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialNisn != null && widget.initialNisn!.isNotEmpty) {
      _loadDetail(nisn: widget.initialNisn);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _searchCtrl.text.trim();
    if (q.length < 2) return;
    setState(() => _loading = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).searchBkSiswa(q);
      if (mounted) {
        setState(() {
          _searchResults = SismikRepository.safeJsonMapList(res['siswa']);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadDetail({String? nisn, int? siswaId}) async {
    setState(() => _loading = true);
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .fetchBkRiwayatAkademik(nisn: nisn, siswaId: siswaId);
      if (mounted) {
        setState(() {
          _detail = res;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final siswa = SismikRepository.safeJsonMap(_detail?['siswa']);
    final riwayat = SismikRepository.safeJsonMapList(_detail?['riwayat']);
    final presensi =
        SismikRepository.safeJsonMap(_detail?['presensi_summary']);
    final catatanBk = SismikRepository.safeJsonMapList(_detail?['catatan_bk']);
    final pelanggaran =
        SismikRepository.safeJsonMapList(_detail?['pelanggaran']);

    return Scaffold(
      appBar: const AuroraGlassAppBar(
        title: 'Riwayat Akademik Siswa',
        subtitle: 'Profil, leger raport, presensi, catatan BK & pelanggaran',
        gradient: AppTheme.sismikGradient,
      ),
      body: ResponsiveBodyFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onSubmitted: (_) => _search(),
                    decoration: const InputDecoration(
                      hintText: 'Cari nama atau NISN siswa...',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _search,
                  child: const Text('Cari'),
                ),
              ],
            ),
            if (_searchResults.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _searchResults.map((s) {
                  return ActionChip(
                    label: Text('${s['nama']} (${s['nisn']})'),
                    onPressed: () => _loadDetail(
                        siswaId: SismikRepository.safeJsonInt(s['id'])),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 16),
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else if (siswa.isEmpty)
              const EmptyModernState(
                icon: Icons.person_search_rounded,
                title: 'Cari Siswa',
                subtitle:
                    'Masukkan nama atau NISN siswa untuk melihat riwayat akademik lengkap.',
              )
            else ...[
              ModernCard(
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => showStudentPhotoPreview(context, siswa),
                      child: PenilaianStudentAvatar(
                        fotoPath: (siswa['foto_path'] ?? '').toString(),
                        fotoExists: siswa['foto_exists'] == true,
                        initials: (siswa['initials'] ?? 'S').toString(),
                        size: 52,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (siswa['nama'] ?? '-').toString(),
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 15),
                          ),
                          Text(
                            '${siswa['rombel_aktif'] ?? '-'} • NISN ${siswa['nisn'] ?? '-'}',
                            style: const TextStyle(
                                fontSize: 12, color: AppTheme.muted),
                          ),
                          Text(
                            'Angkatan ${siswa['angkatan_masuk'] ?? '-'} • H:${presensi['H'] ?? 0} S:${presensi['S'] ?? 0} I:${presensi['I'] ?? 0} A:${presensi['A'] ?? 0}',
                            style: const TextStyle(
                                fontSize: 11.5, color: AppTheme.primaryDark),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text('Riwayat Rombel & Nilai Raport',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              const SizedBox(height: 8),
              ...riwayat.map((r) {
                final nilaiList = SismikRepository.safeJsonMapList(r['nilai']);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ModernCard(
                    child: ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text(
                        'Semester ${r['semester_ke']} (${r['rombel']})',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                      subtitle: Text(
                        '${r['tahun_pelajaran']} ${r['semester']} • Rata-rata: ${r['rata_rata'] ?? '-'}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      children: nilaiList.map((n) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                  child: Text((n['mapel'] ?? '-').toString(),
                                      style: const TextStyle(fontSize: 12))),
                              Text('${n['nilai'] ?? '-'}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12)),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 10),
              Text('Catatan Bimbingan (${catatanBk.length})',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 14)),
              const SizedBox(height: 6),
              ...catatanBk.map((c) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ModernCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${c['tanggal']} • ${c['jenis_bimbingan']} (${c['status']})',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 12.5),
                          ),
                          const SizedBox(height: 3),
                          Text((c['masalah'] ?? '-').toString(),
                              style: const TextStyle(fontSize: 12.5)),
                        ],
                      ),
                    ),
                  )),
              if (pelanggaran.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text('Pelanggaran (${pelanggaran.length})',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 14)),
                const SizedBox(height: 6),
                ...pelanggaran.map((p) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ModernCard(
                        child: Text(
                          '${p['tanggal']} • ${p['jenis_pelanggaran']}: ${p['deskripsi']}',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    )),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

// ==================== CEK PRESENSI ====================

class BkCekPresensiScreen extends ConsumerStatefulWidget {
  const BkCekPresensiScreen({super.key});

  @override
  ConsumerState<BkCekPresensiScreen> createState() =>
      _BkCekPresensiScreenState();
}

class _BkCekPresensiScreenState extends ConsumerState<BkCekPresensiScreen> {
  List<Map<String, dynamic>> _rombels = [];
  int? _selectedRombelId;
  String _selectedRombelNama = 'Pilih Rombel';
  String _tanggal = DateFormat('yyyy-MM-dd').format(DateTime.now());
  Map<String, dynamic> _summary = const {};
  List<Map<String, dynamic>> _students = [];
  bool _editEnabled = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchBkCekPresensi(
            idRombel: _selectedRombelId,
            tanggal: _tanggal,
          );
      if (mounted) {
        final rombels = SismikRepository.safeJsonMapList(res['rombels']);
        int? rid = _selectedRombelId;
        String rname = _selectedRombelNama;
        if (rid == null && rombels.isNotEmpty) {
          rid = SismikRepository.safeJsonInt(rombels.first['id']);
          rname = (rombels.first['nama_rombel'] ?? '-').toString();
        }
        setState(() {
          _rombels = rombels;
          _selectedRombelId = rid;
          _selectedRombelNama = rname;
          _summary = SismikRepository.safeJsonMap(res['summary']);
          _students = SismikRepository.safeJsonMapList(res['students']);
          _editEnabled = res['edit_presensi_enabled'] == true;
          _loading = false;
        });
        if (_students.isEmpty && rid != null && res['id_rombel'] == null) {
          _load();
        }
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(
        title: 'Cek Presensi Siswa',
        subtitle: 'Monitoring kehadiran per rombel & tanggal',
        gradient: AppTheme.sismikGradient,
      ),
      body: ResponsiveBodyFrame(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: AuroraPickerField(
                          label: 'Rombel',
                          valueText: _selectedRombelNama,
                          onTap: () async {
                            final picked =
                                await showAuroraOptionPickerModal<int>(
                              context: context,
                              title: 'Pilih Rombel',
                              options: _rombels
                                  .map((r) => AuroraPickerOption<int>(
                                        value: SismikRepository.safeJsonInt(
                                            r['id']),
                                        label: (r['nama_rombel'] ?? '-')
                                            .toString(),
                                      ))
                                  .toList(),
                              selectedValue: _selectedRombelId,
                            );
                            if (picked != null) {
                              final match = _rombels.firstWhere(
                                (r) =>
                                    SismikRepository.safeJsonInt(r['id']) ==
                                    picked,
                                orElse: () => const {},
                              );
                              setState(() {
                                _selectedRombelId = picked;
                                _selectedRombelNama =
                                    (match['nama_rombel'] ?? '-').toString();
                              });
                              _load();
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AuroraPickerField(
                          label: 'Tanggal',
                          valueText: _tanggal,
                          icon: Icons.calendar_today_rounded,
                          onTap: () async {
                            final dt = await showDatePicker(
                              context: context,
                              initialDate:
                                  DateTime.tryParse(_tanggal) ?? DateTime.now(),
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (dt != null) {
                              setState(() => _tanggal =
                                  DateFormat('yyyy-MM-dd').format(dt));
                              _load();
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: ['H', 'S', 'I', 'A', 'D', 'B'].map((k) {
                      return Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.cardBorder),
                          ),
                          child: Column(
                            children: [
                              Text(k,
                                  style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800)),
                              Text(
                                '${SismikRepository.safeJsonInt(_summary[k])}',
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    color: AppTheme.primaryDark),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _students.isEmpty
                      ? const EmptyModernState(
                          icon: Icons.fact_check_outlined,
                          title: 'Belum ada data presensi',
                          subtitle: 'Pilih rombel dan tanggal lain.',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                          itemCount: _students.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final s = _students[i];
                            final status = (s['status'] ?? 'BELUM').toString();
                            final jps =
                                SismikRepository.safeJsonMapList(s['jp_list']);
                            return ModernCard(
                              child: ExpansionTile(
                                tilePadding: EdgeInsets.zero,
                                leading: PenilaianStudentAvatar(
                                  fotoPath: (s['foto_path'] ?? '').toString(),
                                  fotoExists: s['foto_exists'] == true,
                                  initials: (s['initials'] ?? 'S').toString(),
                                ),
                                title: Text((s['nama'] ?? '-').toString(),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5)),
                                subtitle: Text(
                                    'Status: $status • ${jps.length} JP tercatat',
                                    style: const TextStyle(fontSize: 11.5)),
                                children: jps.map((jp) {
                                  return ListTile(
                                    dense: true,
                                    title: Text(
                                        'JP ${jp['jam_ke']} • ${jp['mata_pelajaran'] ?? '-'}',
                                        style: const TextStyle(fontSize: 12)),
                                    trailing: _editEnabled
                                        ? ActionChip(
                                            label: Text('${jp['presensi']}'),
                                            onPressed: () async {
                                              final p =
                                                  await showAuroraOptionPickerModal<
                                                      String>(
                                                context: context,
                                                title: 'Ubah Presensi',
                                                options: const [
                                                  AuroraPickerOption(
                                                      value: 'H', label: 'Hadir'),
                                                  AuroraPickerOption(
                                                      value: 'S', label: 'Sakit'),
                                                  AuroraPickerOption(
                                                      value: 'I', label: 'Izin'),
                                                  AuroraPickerOption(
                                                      value: 'A', label: 'Alpa'),
                                                  AuroraPickerOption(
                                                      value: 'D',
                                                      label: 'Dispen'),
                                                  AuroraPickerOption(
                                                      value: 'B', label: 'Bolos'),
                                                ],
                                                selectedValue:
                                                    jp['presensi']?.toString(),
                                              );
                                              if (p != null) {
                                                await ref
                                                    .read(
                                                        sismikRepositoryProvider)
                                                    .updateBkCekPresensi(
                                                        SismikRepository
                                                            .safeJsonInt(
                                                                jp['id']),
                                                        p);
                                                _load();
                                              }
                                            },
                                          )
                                        : Text('${jp['presensi']}',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w800)),
                                  );
                                }).toList(),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== PENGADUAN SISWA ====================

class BkPengaduanScreen extends ConsumerStatefulWidget {
  const BkPengaduanScreen({super.key});

  @override
  ConsumerState<BkPengaduanScreen> createState() => _BkPengaduanScreenState();
}

class _BkPengaduanScreenState extends ConsumerState<BkPengaduanScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchBkPengaduan();
      if (mounted) {
        setState(() {
          _items = SismikRepository.safeJsonMapList(res['pengaduan']);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openTindak(Map<String, dynamic> p) async {
    String status = (p['status'] ?? 'Menunggu').toString();
    final tanggapanCtrl =
        TextEditingController(text: (p['tanggapan'] ?? '').toString());
    final saved = await showAuroraCenterModal<bool>(
      context: context,
      title: 'Tindak Lanjuti Pengaduan',
      subtitle: (p['nama_pelapor'] ?? '-').toString(),
      child: StatefulBuilder(
        builder: (ctx, setModal) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text((p['deskripsi'] ?? '-').toString()),
            const SizedBox(height: 12),
            AuroraPickerField(
              label: 'Status',
              valueText: status,
              onTap: () async {
                final picked = await showAuroraOptionPickerModal<String>(
                  context: ctx,
                  title: 'Status Pengaduan',
                  options: const [
                    AuroraPickerOption(value: 'Menunggu', label: 'Menunggu'),
                    AuroraPickerOption(value: 'Diproses', label: 'Diproses'),
                    AuroraPickerOption(value: 'Selesai', label: 'Selesai'),
                  ],
                  selectedValue: status,
                );
                if (picked != null) setModal(() => status = picked);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: tanggapanCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Tanggapan Guru BK'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                await ref.read(sismikRepositoryProvider).updateBkPengaduan(
                  SismikRepository.safeJsonInt(p['id']),
                  {'status': status, 'tanggapan': tanggapanCtrl.text.trim()},
                );
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              },
              child: const Text('Simpan Tanggapan'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(
        title: 'Pengaduan Siswa',
        subtitle: 'Laporan & tindak lanjut konseling',
        gradient: AppTheme.sismikGradient,
      ),
      body: ResponsiveBodyFrame(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _items.isEmpty
                ? const EmptyModernState(
                    icon: Icons.campaign_outlined,
                    title: 'Belum ada pengaduan siswa',
                    subtitle: 'Pengaduan dari siswa akan tampil di sini.',
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      itemCount: _items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final p = _items[i];
                        return ModernCard(
                          onTap: () => _openTindak(p),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${p['nama_pelapor'] ?? '-'} (${p['rombel_pelapor'] ?? '-'})',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5),
                                    ),
                                  ),
                                  Chip(
                                    label: Text('${p['status'] ?? '-'}',
                                        style: const TextStyle(fontSize: 11)),
                                  ),
                                ],
                              ),
                              Text(
                                '${p['kategori'] ?? '-'} • ${p['tanggal_kejadian'] ?? '-'}',
                                style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppTheme.muted),
                              ),
                              const SizedBox(height: 6),
                              Text((p['deskripsi'] ?? '-').toString()),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
      ),
    );
  }
}

// ==================== FORMULIR GURU BK ====================

class BkFormulirScreen extends ConsumerStatefulWidget {
  const BkFormulirScreen({super.key});

  @override
  ConsumerState<BkFormulirScreen> createState() => _BkFormulirScreenState();
}

class _BkFormulirScreenState extends ConsumerState<BkFormulirScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchBkFormulir();
      if (mounted) {
        setState(() {
          _items = SismikRepository.safeJsonMapList(res['formulir']);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(
        title: 'Formulir BK',
        subtitle: 'Formulir & instrumen aktif untuk Guru BK',
        gradient: AppTheme.sismikGradient,
      ),
      body: ResponsiveBodyFrame(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _items.isEmpty
                ? const EmptyModernState(
                    icon: Icons.assignment_outlined,
                    title: 'Belum ada formulir tersedia',
                    subtitle: 'Formulir yang dipublikasikan akan tampil di sini.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final f = _items[i];
                      final sudah = f['sudah_diisi'] == true;
                      return ModernCard(
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text((f['judul'] ?? '-').toString(),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14)),
                                  if ((f['deskripsi'] ?? '')
                                      .toString()
                                      .isNotEmpty)
                                    Text((f['deskripsi'] ?? '').toString(),
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: AppTheme.muted)),
                                ],
                              ),
                            ),
                            Chip(
                              label: Text(sudah ? 'Sudah Diisi' : 'Aktif',
                                  style: const TextStyle(fontSize: 11)),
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

// ==================== TUGAS TAMBAHAN GURU BK ====================

class BkTugasTambahanScreen extends ConsumerStatefulWidget {
  const BkTugasTambahanScreen({super.key});

  @override
  ConsumerState<BkTugasTambahanScreen> createState() =>
      _BkTugasTambahanScreenState();
}

class _BkTugasTambahanScreenState extends ConsumerState<BkTugasTambahanScreen> {
  Map<String, dynamic> _tugas = const {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res =
          await ref.read(sismikRepositoryProvider).fetchBkTugasTambahan();
      if (mounted) {
        setState(() {
          _tugas = SismikRepository.safeJsonMap(res['tugas']);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ekskul =
        SismikRepository.safeJsonMapList(_tugas['pembina_ekskul'] ?? _tugas['pembina_ekstrakurikuler']);
    final waliKelas = SismikRepository.safeJsonMapList(_tugas['wali_kelas']);
    final guruWali = SismikRepository.safeJsonMapList(_tugas['guru_wali']);
    final tugasLain = SismikRepository.safeJsonMapList(_tugas['tugas_lainnya']);

    return Scaffold(
      appBar: const AuroraGlassAppBar(
        title: 'Tugas Tambahan BK',
        subtitle: 'Pembina ekskul, wali kelas, guru wali & tugas lainnya',
        gradient: AppTheme.sismikGradient,
      ),
      body: ResponsiveBodyFrame(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _tugas.isEmpty
                ? const EmptyModernState(
                    icon: Icons.work_outline_rounded,
                    title: 'Belum ada tugas tambahan',
                    subtitle: 'Tidak ada tugas tambahan terdaftar pada periode ini.',
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      children: [
                        if (guruWali.isNotEmpty)
                          ModernCard(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => const _BkSiswaWaliScreen()),
                            ),
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.supervisor_account_rounded,
                                  color: AppTheme.primaryDark),
                              title: const Text('Guru Wali / Siswa Wali',
                                  style: TextStyle(fontWeight: FontWeight.w800)),
                              subtitle: Text(
                                  '${guruWali.length} kelompok semester binaan'),
                              trailing: const Icon(Icons.chevron_right_rounded),
                            ),
                          ),
                        if (ekskul.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          ...ekskul.map((e) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: ModernCard(
                                  child: ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(Icons.sports_soccer_rounded,
                                        color: AppTheme.primaryDark),
                                    title: Text(
                                        (e['nama_ekstrakurikuler'] ?? '-')
                                            .toString(),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800)),
                                    subtitle: const Text('Pembina Ekstrakurikuler'),
                                  ),
                                ),
                              )),
                        ],
                        if (waliKelas.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          ...waliKelas.map((w) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: ModernCard(
                                  child: ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(Icons.class_rounded,
                                        color: AppTheme.primaryDark),
                                    title: Text(
                                        'Wali Kelas ${(w['nama_rombel'] ?? '-').toString()}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800)),
                                  ),
                                ),
                              )),
                        ],
                        if (tugasLain.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          ...tugasLain.map((t) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: ModernCard(
                                  child: ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(Icons.assignment_ind_rounded,
                                        color: AppTheme.primaryDark),
                                    title: Text(
                                        (t['nama_tugas'] ?? '-').toString(),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800)),
                                  ),
                                ),
                              )),
                        ],
                      ],
                    ),
                  ),
      ),
    );
  }
}

class _BkSiswaWaliScreen extends ConsumerStatefulWidget {
  const _BkSiswaWaliScreen();

  @override
  ConsumerState<_BkSiswaWaliScreen> createState() => _BkSiswaWaliScreenState();
}

class _BkSiswaWaliScreenState extends ConsumerState<_BkSiswaWaliScreen> {
  List<Map<String, dynamic>> _siswa = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchBkSiswaWali();
      if (mounted) {
        setState(() {
          _siswa = SismikRepository.safeJsonMapList(res['siswa']);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(
        title: 'Siswa Wali BK',
        subtitle: 'Daftar siswa perwalian Guru BK',
        gradient: AppTheme.sismikGradient,
      ),
      body: ResponsiveBodyFrame(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _siswa.isEmpty
                ? const EmptyModernState(
                    icon: Icons.groups_outlined,
                    title: 'Belum ada siswa wali',
                    subtitle: 'Tidak ada siswa perwalian terdaftar.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    itemCount: _siswa.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final s = _siswa[i];
                      return ModernCard(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text((s['nama'] ?? '-').toString(),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                          subtitle: Text('NISN ${s['nisn'] ?? '-'}'),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
