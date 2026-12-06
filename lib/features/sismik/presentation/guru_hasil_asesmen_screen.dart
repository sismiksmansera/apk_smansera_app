import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/sismik_repository.dart';
import 'guru_penilaian_modals.dart';

class GuruHasilAsesmenScreen extends ConsumerStatefulWidget {
  const GuruHasilAsesmenScreen({super.key});

  @override
  ConsumerState<GuruHasilAsesmenScreen> createState() =>
      _GuruHasilAsesmenScreenState();
}

class _GuruHasilAsesmenScreenState
    extends ConsumerState<GuruHasilAsesmenScreen> {
  List<Map<String, dynamic>> _mapelList = [];
  List<Map<String, dynamic>> _kegiatanList = [];
  List<Map<String, dynamic>> _rombelList = [];
  List<String> _jenisList = [];
  List<String> _semesterList = [];
  List<Map<String, dynamic>> _siswaList = [];
  Map<String, dynamic> _stats = const {};

  Map<String, dynamic>? _selectedMapel;
  Map<String, dynamic>? _selectedRombel;
  String? _selectedJenis;
  String? _selectedSemester;

  String _tahunPelajaran = '';
  String _semesterAktif = '';
  String _searchQuery = '';
  final _searchCtrl = TextEditingController();

  bool _loadingInit = true;
  bool _loadingData = false;

  @override
  void initState() {
    super.initState();
    _loadSelector();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSelector() async {
    try {
      final res =
          await ref.read(sismikRepositoryProvider).fetchHasilAsesmenSelector();
      final mapels = (res.data['mapel_list'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final kegs = (res.data['kegiatan_list'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _mapelList = mapels;
          _kegiatanList = kegs;
          _tahunPelajaran = res.data['tahun_pelajaran']?.toString() ?? '';
          _semesterAktif = res.data['semester']?.toString() ?? '';
          _loadingInit = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingInit = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat data awal: $e')),
        );
      }
    }
  }

  Future<void> _onSelectMapel(Map<String, dynamic> mapel) async {
    setState(() {
      _selectedMapel = mapel;
      _selectedRombel = null;
      _selectedJenis = null;
      _selectedSemester = null;
      _rombelList = [];
      _jenisList = [];
      _semesterList = [];
      _siswaList = [];
      _stats = const {};
    });
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .fetchHasilAsesmenRombel(mapel['id']);
      final list = (res['rombel_list'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) setState(() => _rombelList = list);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat rombel: $e')),
        );
      }
    }
  }

  Future<void> _onSelectRombel(Map<String, dynamic> rombel) async {
    setState(() {
      _selectedRombel = rombel;
      _selectedJenis = null;
      _selectedSemester = null;
      _jenisList = [];
      _semesterList = [];
      _siswaList = [];
      _stats = const {};
    });
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .fetchHasilAsesmenJenis(
            mapel: _selectedMapel!['nama_mapel']?.toString() ?? '',
            rombel: rombel['nama_rombel']?.toString() ?? '',
          );
      final list = (res['data'] as List? ?? const [])
          .map((e) => e.toString())
          .toList();
      if (mounted) {
        setState(() => _jenisList = list);
        if (list.length == 1) {
          _onSelectJenis(list.first);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat jenis asesmen: $e')),
        );
      }
    }
  }

  Future<void> _onSelectJenis(String jenis) async {
    setState(() {
      _selectedJenis = jenis;
      _selectedSemester = null;
      _semesterList = [];
      _siswaList = [];
      _stats = const {};
    });
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .fetchHasilAsesmenSemester(
            mapel: _selectedMapel!['nama_mapel']?.toString() ?? '',
            rombel: _selectedRombel!['nama_rombel']?.toString() ?? '',
            jenisAsesmen: jenis,
          );
      final list = (res['data'] as List? ?? const [])
          .map((e) => e.toString())
          .toList();
      if (mounted) {
        setState(() => _semesterList = list);
        if (list.length == 1) {
          _onSelectSemester(list.first);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat semester: $e')),
        );
      }
    }
  }

  Future<void> _onSelectSemester(String semester) async {
    setState(() => _selectedSemester = semester);
    await _loadData();
  }

  Future<void> _loadData() async {
    if (_selectedMapel == null ||
        _selectedRombel == null ||
        _selectedJenis == null ||
        _selectedSemester == null) {
      return;
    }
    setState(() => _loadingData = true);
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .fetchHasilAsesmenData(
            mapel: _selectedMapel!['nama_mapel']?.toString() ?? '',
            rombel: _selectedRombel!['nama_rombel']?.toString() ?? '',
            jenisAsesmen: _selectedJenis!,
            semester: _selectedSemester!,
          );
      final list = (res.data['data'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final stats = (res.data['stats'] as Map<String, dynamic>?) ?? const {};
      if (mounted) {
        setState(() {
          _siswaList = list;
          _stats = stats;
          _loadingData = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingData = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat hasil asesmen: $e')),
        );
      }
    }
  }

  Future<void> _openInputManual() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => _InputAsesmenManualPage(
          kegiatanList: _kegiatanList,
          mapelList: _mapelList,
          tahunPelajaran: _tahunPelajaran,
          semester: _semesterAktif,
          initialMapel: _selectedMapel,
          initialRombel: _selectedRombel,
        ),
      ),
    );
    if (saved == true && _selectedSemester != null) {
      await _loadData();
    }
  }

  Future<void> _editManualNilai(Map<String, dynamic> siswa) async {
    final ctrl = TextEditingController(
      text: siswa['nilai'] == null ? '' : formatStatNilai(siswa['nilai']),
    );
    final result = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Nilai Manual', style: TextStyle(fontSize: 15)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              siswa['nama']?.toString() ?? '-',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            Text(
              'NISN: ${siswa['nisn'] ?? '-'}',
              style: const TextStyle(fontSize: 11, color: AppTheme.muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Nilai (0 - 100)',
                isDense: true,
              ),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final n = double.tryParse(ctrl.text.trim().replaceAll(',', '.'));
              if (n == null || n < 0 || n > 100) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('Masukkan angka antara 0 dan 100'),
                  ),
                );
                return;
              }
              Navigator.pop(ctx, n);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (result == null) return;

    try {
      await ref.read(sismikRepositoryProvider).updateHasilAsesmenManual(
            id: int.parse(siswa['id'].toString()),
            nilai: result,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nilai manual berhasil diperbarui.')),
        );
      }
      await _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memperbarui nilai: $e')),
        );
      }
    }
  }

  Color _scoreColor(dynamic raw) {
    if (raw == null) return AppTheme.muted;
    final val = double.tryParse(raw.toString()) ?? 0;
    if (val >= 85) return const Color(0xFF059669);
    if (val >= 75) return const Color(0xFF0284C7);
    return const Color(0xFFD97706);
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchQuery.trim().toLowerCase();
    final filtered = _siswaList.where((s) {
      if (q.isEmpty) return true;
      final nama = (s['nama'] ?? '').toString().toLowerCase();
      final nisn = (s['nisn'] ?? '').toString().toLowerCase();
      return nama.contains(q) || nisn.contains(q);
    }).toList();

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Hasil Asesmen Sekolah',
        subtitle: _tahunPelajaran.isNotEmpty
            ? 'TP $_tahunPelajaran · Semester $_semesterAktif'
            : 'Rekap Nilai Asesmen & Input Manual',
        gradient: AppTheme.sismikGradient,
        actions: [
          AuroraGlassIconButton(
            icon: Icons.edit_note_rounded,
            tooltip: 'Input Manual Asesmen',
            onPressed: _loadingInit ? null : _openInputManual,
          ),
        ],
      ),
      body: _loadingInit
          ? const Center(child: CircularProgressIndicator())
          : ResponsiveBodyFrame(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
                children: [
                  _buildFilterCard(),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _openInputManual,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.indigo,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                      icon: const Icon(Icons.add_task_rounded, size: 17),
                      label: const Text(
                        'Input Manual Nilai Asesmen Sekolah',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_loadingData)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 42),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_selectedSemester == null)
                    const EmptyModernState(
                      icon: Icons.fact_check_outlined,
                      title: 'Pilih Filter Hasil Asesmen',
                      subtitle:
                          'Pilih Mata Pelajaran, Rombel, Jenis Asesmen, dan Semester untuk melihat nilai siswa.',
                      color: AppTheme.emerald,
                    )
                  else if (_siswaList.isEmpty)
                    const EmptyModernState(
                      icon: Icons.assignment_late_outlined,
                      title: 'Belum Ada Nilai Asesmen',
                      subtitle:
                          'Belum ada nilai tersinkron dari Delta CBT atau input manual untuk kombinasi filter ini.',
                      color: AppTheme.accentAmber,
                    )
                  else ...[
                    _buildStatsGrid(),
                    const SizedBox(height: 14),
                    ModernSectionHeader(
                      title: 'Daftar Nilai Asesmen',
                      subtitle: '$_selectedJenis · Semester $_selectedSemester',
                      accentColor: AppTheme.indigo,
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.indigo.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${filtered.length} Siswa',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.indigo,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 9),
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      decoration: const InputDecoration(
                        hintText: 'Cari nama atau NISN siswa...',
                        prefixIcon: Icon(Icons.search_rounded, size: 17),
                        isDense: true,
                      ),
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 10),
                    ...filtered.map(_buildStudentAsesmenCard),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildFilterCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: AppTheme.softShadow(),
      ),
      child: Column(
        children: [
          AuroraPickerField<Map<String, dynamic>>(
            label: 'Mata Pelajaran',
            valueText: _selectedMapel?['nama_mapel']?.toString(),
            placeholder: 'Pilih Mata Pelajaran',
            prefixIcon: Icons.menu_book_rounded,
            accentColor: AppTheme.primaryBlue,
            currentValue: _selectedMapel,
            modalTitle: 'Pilih Mata Pelajaran',
            modalSubtitle: 'Pilih mata pelajaran hasil asesmen',
            options: _mapelList
                .map(
                  (m) => AuroraPickerOption<Map<String, dynamic>>(
                    value: m,
                    label: m['nama_mapel']?.toString() ?? '-',
                    icon: Icons.menu_book_rounded,
                    accentColor: AppTheme.primaryBlue,
                  ),
                )
                .toList(),
            onSelected: _onSelectMapel,
          ),
          const SizedBox(height: 10),
          AuroraPickerField<Map<String, dynamic>>(
            label: 'Rombel / Kelas',
            valueText: _selectedRombel?['nama_rombel']?.toString(),
            placeholder: 'Pilih Rombel / Kelas',
            prefixIcon: Icons.groups_rounded,
            accentColor: AppTheme.emerald,
            currentValue: _selectedRombel,
            modalTitle: 'Pilih Rombel / Kelas',
            modalSubtitle: _selectedMapel?['nama_mapel']?.toString(),
            options: _rombelList
                .map(
                  (r) => AuroraPickerOption<Map<String, dynamic>>(
                    value: r,
                    label: r['nama_rombel']?.toString() ?? '-',
                    icon: Icons.groups_rounded,
                    accentColor: AppTheme.emerald,
                  ),
                )
                .toList(),
            onSelected: _onSelectRombel,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: AuroraPickerField<String>(
                  label: 'Jenis Asesmen',
                  valueText: _selectedJenis,
                  placeholder: 'Jenis',
                  prefixIcon: Icons.assignment_rounded,
                  accentColor: const Color(0xFF7C3AED),
                  currentValue: _selectedJenis,
                  modalTitle: 'Pilih Jenis Asesmen',
                  compact: true,
                  options: _jenisList
                      .map(
                        (j) => AuroraPickerOption<String>(
                          value: j,
                          label: j,
                          icon: Icons.assignment_rounded,
                          accentColor: const Color(0xFF7C3AED),
                        ),
                      )
                      .toList(),
                  onSelected: _onSelectJenis,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: AuroraPickerField<String>(
                  label: 'Semester',
                  valueText: _selectedSemester,
                  placeholder: 'Semester',
                  prefixIcon: Icons.calendar_view_week_rounded,
                  accentColor: const Color(0xFF0891B2),
                  currentValue: _selectedSemester,
                  modalTitle: 'Pilih Semester',
                  compact: true,
                  searchable: false,
                  options: _semesterList
                      .map(
                        (s) => AuroraPickerOption<String>(
                          value: s,
                          label: s,
                          icon: Icons.calendar_view_week_rounded,
                          accentColor: const Color(0xFF0891B2),
                        ),
                      )
                      .toList(),
                  onSelected: _onSelectSemester,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid() {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 9,
      crossAxisSpacing: 9,
      childAspectRatio: 2.3,
      children: [
        StatSummaryTile(
          label: 'Total Siswa',
          value: '${_stats['total'] ?? 0}',
          icon: Icons.groups_rounded,
          color: AppTheme.primary,
        ),
        StatSummaryTile(
          label: 'Rata-Rata',
          value: '${_stats['rata_rata'] ?? 0}',
          icon: Icons.show_chart_rounded,
          color: AppTheme.indigo,
        ),
        StatSummaryTile(
          label: 'Tertinggi',
          value: '${_stats['tertinggi'] ?? 0}',
          icon: Icons.arrow_upward_rounded,
          color: AppTheme.emerald,
        ),
        StatSummaryTile(
          label: 'Terendah',
          value: '${_stats['terendah'] ?? 0}',
          icon: Icons.arrow_downward_rounded,
          color: AppTheme.accentAmber,
        ),
      ],
    );
  }

  Widget _buildStudentAsesmenCard(Map<String, dynamic> s) {
    final nilai = s['nilai'];
    final isManual = s['is_manual'] == true;
    final canEdit = s['can_edit'] == true;
    final color = _scoreColor(nilai);

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: color.withValues(alpha: 0.2)),
        boxShadow: AppTheme.softShadow(color),
      ),
      child: Row(
        children: [
          PenilaianStudentAvatar(
            fotoExists: s['foto_exists'] == true,
            fotoPath: s['foto_path']?.toString() ?? '',
            initials: s['initials']?.toString() ?? 'S',
            size: 38,
            backgroundColor: color,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s['nama']?.toString() ?? '-',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.8,
                    color: AppTheme.ink,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      'NISN ${s['nisn'] ?? '-'}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppTheme.muted,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: (isManual
                                ? AppTheme.accentAmber
                                : AppTheme.indigo)
                            .withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isManual ? 'Manual' : 'CBT',
                        style: TextStyle(
                          fontSize: 9.2,
                          fontWeight: FontWeight.w700,
                          color: isManual
                              ? AppTheme.accentAmber
                              : AppTheme.indigo,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.11),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: color.withValues(alpha: 0.25)),
            ),
            child: Text(
              nilai == null ? 'Belum' : formatDetailNilai(nilai),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          if (canEdit) ...[
            const SizedBox(width: 6),
            InkWell(
              onTap: () => _editManualNilai(s),
              borderRadius: BorderRadius.circular(9),
              child: Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: AppTheme.cardBorder),
                ),
                child: const Icon(
                  Icons.edit_rounded,
                  size: 15,
                  color: AppTheme.primary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InputAsesmenManualPage extends ConsumerStatefulWidget {
  const _InputAsesmenManualPage({
    required this.kegiatanList,
    required this.mapelList,
    required this.tahunPelajaran,
    required this.semester,
    this.initialMapel,
    this.initialRombel,
  });

  final List<Map<String, dynamic>> kegiatanList;
  final List<Map<String, dynamic>> mapelList;
  final String tahunPelajaran;
  final String semester;
  final Map<String, dynamic>? initialMapel;
  final Map<String, dynamic>? initialRombel;

  @override
  ConsumerState<_InputAsesmenManualPage> createState() =>
      _InputAsesmenManualPageState();
}

class _InputAsesmenManualPageState
    extends ConsumerState<_InputAsesmenManualPage> {
  Map<String, dynamic>? _kegiatan;
  Map<String, dynamic>? _mapel;
  Map<String, dynamic>? _rombel;
  List<Map<String, dynamic>> _rombelList = [];
  List<Map<String, dynamic>> _siswaList = [];
  final Map<int, TextEditingController> _ctrls = {};
  final _bulkCtrl = TextEditingController();

  bool _loadingSiswa = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _mapel = widget.initialMapel;
    if (_mapel != null) {
      _loadRombel(_mapel!, initialRombel: widget.initialRombel);
    }
  }

  @override
  void dispose() {
    _bulkCtrl.dispose();
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadRombel(
    Map<String, dynamic> mapel, {
    Map<String, dynamic>? initialRombel,
  }) async {
    setState(() {
      _mapel = mapel;
      _rombel = null;
      _rombelList = [];
      _siswaList = [];
    });
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .fetchHasilAsesmenRombel(mapel['id']);
      final list = (res['rombel_list'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _rombelList = list;
          if (initialRombel != null) {
            final match = list.where((r) => r['id'] == initialRombel['id']);
            if (match.isNotEmpty) _rombel = match.first;
          }
        });
        if (_kegiatan != null && _rombel != null) {
          _loadSiswa();
        }
      }
    } catch (_) {}
  }

  Future<void> _loadSiswa() async {
    if (_kegiatan == null || _mapel == null || _rombel == null) return;
    setState(() => _loadingSiswa = true);
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .fetchHasilAsesmenInputManualSiswa(
            kegiatanId: int.parse(_kegiatan!['id'].toString()),
            idMapel: _mapel!['id'],
            idRombel: _rombel!['id'],
            tipeRombel: _rombel!['tipe_rombel']?.toString() ?? 'reguler',
          );
      final list = (res['data'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      for (final s in list) {
        final sid = int.parse(s['siswa_id'].toString());
        _ctrls[sid]?.dispose();
        _ctrls[sid] = TextEditingController(
          text: s['nilai'] == null ? '' : formatStatNilai(s['nilai']),
        );
      }
      if (mounted) {
        setState(() {
          _siswaList = list;
          _loadingSiswa = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingSiswa = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat siswa: $e')),
        );
      }
    }
  }

  void _applyBulk() {
    final v = double.tryParse(_bulkCtrl.text.trim().replaceAll(',', '.'));
    if (v == null || v < 0 || v > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan nilai 0 - 100')),
      );
      return;
    }
    for (final c in _ctrls.values) {
      c.text = formatStatNilai(v);
    }
    setState(() {});
  }

  Future<void> _save() async {
    if (_kegiatan == null || _mapel == null || _rombel == null) return;
    final nilaiPayload = <String, dynamic>{};
    for (final s in _siswaList) {
      final sid = int.parse(s['siswa_id'].toString());
      final txt = _ctrls[sid]?.text.trim().replaceAll(',', '.') ?? '';
      if (txt.isEmpty) {
        nilaiPayload[sid.toString()] = null;
      } else {
        final v = double.tryParse(txt);
        if (v == null || v < 0 || v > 100) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Nilai ${s['nama']} harus 0 - 100')),
          );
          return;
        }
        nilaiPayload[sid.toString()] = v;
      }
    }

    setState(() => _saving = true);
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .simpanHasilAsesmenManual({
        'kegiatan_id': int.parse(_kegiatan!['id'].toString()),
        'id_mapel': _mapel!['id'],
        'id_rombel': _rombel!['id'],
        'tipe_rombel': _rombel!['tipe_rombel'] ?? 'reguler',
        'nilai': nilaiPayload,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ?? 'Nilai manual disimpan.',
          ),
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Input Nilai Asesmen Manual',
        subtitle: widget.tahunPelajaran.isNotEmpty
            ? 'TP ${widget.tahunPelajaran} · ${widget.semester}'
            : null,
        gradient: AppTheme.sismikGradient,
      ),
      body: ResponsiveBodyFrame(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.cardBorder),
                      boxShadow: AppTheme.softShadow(),
                    ),
                    child: Column(
                      children: [
                        AuroraPickerField<Map<String, dynamic>>(
                          label: 'Kegiatan Asesmen Sekolah',
                          valueText: _kegiatan != null
                              ? '${_kegiatan!['nama_kegiatan']} (${_kegiatan!['jenis_ujian']})'
                              : null,
                          placeholder: 'Pilih Kegiatan Asesmen Sekolah',
                          prefixIcon: Icons.event_note_rounded,
                          accentColor: AppTheme.primaryBlue,
                          currentValue: _kegiatan,
                          modalTitle: 'Pilih Kegiatan Asesmen',
                          options: widget.kegiatanList
                              .map(
                                (k) => AuroraPickerOption<Map<String, dynamic>>(
                                  value: k,
                                  label: '${k['nama_kegiatan']}',
                                  subtitle: k['jenis_ujian']?.toString(),
                                  icon: Icons.event_note_rounded,
                                  accentColor: AppTheme.primaryBlue,
                                ),
                              )
                              .toList(),
                          onSelected: (v) {
                            setState(() => _kegiatan = v);
                            _loadSiswa();
                          },
                        ),
                        const SizedBox(height: 10),
                        AuroraPickerField<Map<String, dynamic>>(
                          label: 'Mata Pelajaran',
                          valueText: _mapel?['nama_mapel']?.toString(),
                          placeholder: 'Pilih Mata Pelajaran',
                          prefixIcon: Icons.menu_book_rounded,
                          accentColor: const Color(0xFF0891B2),
                          currentValue: _mapel,
                          modalTitle: 'Pilih Mata Pelajaran',
                          options: widget.mapelList
                              .map(
                                (m) => AuroraPickerOption<Map<String, dynamic>>(
                                  value: m,
                                  label: m['nama_mapel']?.toString() ?? '-',
                                  icon: Icons.menu_book_rounded,
                                  accentColor: const Color(0xFF0891B2),
                                ),
                              )
                              .toList(),
                          onSelected: _loadRombel,
                        ),
                        const SizedBox(height: 10),
                        AuroraPickerField<Map<String, dynamic>>(
                          label: 'Rombel / Kelas',
                          valueText: _rombel?['nama_rombel']?.toString(),
                          placeholder: 'Pilih Rombel / Kelas',
                          prefixIcon: Icons.groups_rounded,
                          accentColor: AppTheme.emerald,
                          currentValue: _rombel,
                          modalTitle: 'Pilih Rombel / Kelas',
                          options: _rombelList
                              .map(
                                (r) => AuroraPickerOption<Map<String, dynamic>>(
                                  value: r,
                                  label: r['nama_rombel']?.toString() ?? '-',
                                  icon: Icons.groups_rounded,
                                  accentColor: AppTheme.emerald,
                                ),
                              )
                              .toList(),
                          onSelected: (v) {
                            setState(() => _rombel = v);
                            _loadSiswa();
                          },
                        ),
                        if (_siswaList.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _bulkCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: const InputDecoration(
                                    labelText: 'Isi Serentak',
                                    hintText: '0 - 100',
                                    isDense: true,
                                  ),
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: _applyBulk,
                                child: const Text(
                                  'Terapkan',
                                  style: TextStyle(fontSize: 11.5),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_loadingSiswa)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (widget.kegiatanList.isEmpty)
                    const EmptyModernState(
                      icon: Icons.event_busy_rounded,
                      title: 'Belum Ada Kegiatan Asesmen',
                      subtitle:
                          'Belum ada kegiatan asesmen aktif di Delta CBT untuk semester ini.',
                      color: AppTheme.accentAmber,
                    )
                  else if (_siswaList.isEmpty)
                    const EmptyModernState(
                      icon: Icons.touch_app_rounded,
                      title: 'Pilih Kegiatan, Mapel & Rombel',
                      subtitle:
                          'Daftar siswa akan tampil setelah ketiga filter dipilih.',
                      color: AppTheme.primary,
                    )
                  else
                    ..._siswaList.map((s) {
                      final sid = int.parse(s['siswa_id'].toString());
                      return Container(
                        margin: const EdgeInsets.only(bottom: 7),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.cardBorder),
                        ),
                        child: Row(
                          children: [
                            PenilaianStudentAvatar(
                              fotoExists: s['foto_exists'] == true,
                              fotoPath: s['foto_path']?.toString() ?? '',
                              initials: s['initials']?.toString() ?? 'S',
                              size: 34,
                              backgroundColor: AppTheme.indigo,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s['nama']?.toString() ?? '-',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'NISN ${s['nisn'] ?? '-'}',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: 82,
                              child: TextField(
                                controller: _ctrls[sid],
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                textAlign: TextAlign.center,
                                decoration: const InputDecoration(
                                  hintText: '-',
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 8,
                                  ),
                                ),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
            if (_siswaList.isNotEmpty)
              Container(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppTheme.cardBorder)),
                ),
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.indigo,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: const Icon(Icons.save_rounded, size: 17),
                      label: Text(
                        _saving
                            ? 'Menyimpan...'
                            : 'Simpan Nilai Manual (${_siswaList.length} Siswa)',
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
