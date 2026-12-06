import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/sismik_repository.dart';

class SiswaTkaScreen extends ConsumerStatefulWidget {
  const SiswaTkaScreen({super.key});

  @override
  ConsumerState<SiswaTkaScreen> createState() => _SiswaTkaScreenState();
}

class _SiswaTkaScreenState extends ConsumerState<SiswaTkaScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;
  String? _mapel1;
  String? _mapel2;
  bool _saving = false;

  final _ptSearchCtrl = TextEditingController();
  List<Map<String, dynamic>> _ptResults = [];
  List<Map<String, dynamic>> _prodiResults = [];
  Map<String, dynamic>? _selectedPt;
  Map<String, dynamic>? _selectedProdi;
  bool _searchingPt = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ptSearchCtrl.dispose();
    super.dispose();
  }

  void _load() {
    _future = ref.read(sismikRepositoryProvider).fetchSiswaSection(
          '/siswa/tka',
          'sismik:siswa:tka',
        );
  }

  Future<void> _saveMapel() async {
    if (_mapel1 == null || _mapel2 == null || _mapel1 == _mapel2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih 2 mata pelajaran TKA yang berbeda.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).submitTkaMapel(
            mapel1: _mapel1!,
            mapel2: _mapel2!,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.syncedImmediately
                  ? 'Pilihan mapel TKA disimpan.'
                  : 'Offline: pilihan TKA masuk antrean sync.',
            ),
          ),
        );
        setState(_load);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _searchPt() async {
    final q = _ptSearchCtrl.text.trim();
    if (q.length < 2) return;
    setState(() => _searchingPt = true);
    try {
      final resp = await ref.read(apiClientsProvider).sismik.get<dynamic>(
            '/siswa/tka/search-pt',
            queryParameters: {'q': q},
          );
      final raw = resp.data is List ? resp.data as List : const [];
      if (mounted) {
        setState(() {
          _ptResults = raw.whereType<Map<String, dynamic>>().toList();
          _searchingPt = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _searchingPt = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _loadProdi(Map<String, dynamic> pt) async {
    setState(() {
      _selectedPt = pt;
      _selectedProdi = null;
      _prodiResults = [];
    });
    final idPt = pt['id']?.toString() ?? pt['id_sp']?.toString() ?? '';
    if (idPt.isEmpty) return;
    try {
      final resp = await ref.read(apiClientsProvider).sismik.get<dynamic>(
            '/siswa/tka/prodi-pt',
            queryParameters: {'id_pt': idPt},
          );
      final raw = resp.data is List ? resp.data as List : const [];
      if (mounted) {
        setState(() => _prodiResults = raw.whereType<Map<String, dynamic>>().toList());
      }
    } catch (_) {}
  }

  Future<void> _savePt() async {
    if (_selectedPt == null || _selectedProdi == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(sismikRepositoryProvider).submitTkaPt(
            perguruanTinggi: _selectedPt!['nama']?.toString() ?? '-',
            kodePt: _selectedPt!['kode']?.toString(),
            programStudi: _selectedProdi!['nama']?.toString() ?? '-',
            jenjang: _selectedProdi!['jenjang']?.toString(),
          );
      if (mounted) {
        setState(_load);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pilihan Perguruan Tinggi disimpan.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(title: 'Pemilihan Mapel TKA & PT', gradient: AppTheme.sismikGradient),
      body: FutureBuilder<CachedResult<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('${snapshot.error}'));
          }

          final result = snapshot.data!;
          final mapelList = (result.data['mapel_list'] as List? ?? const [])
              .map((e) => e.toString())
              .toList();
          final pilihan = result.data['pilihan'] as Map<String, dynamic>?;
          final pilihanPt = result.data['pilihan_pt'] as Map<String, dynamic>?;

          _mapel1 ??= pilihan?['mapel_pilihan_1']?.toString();
          _mapel2 ??= pilihan?['mapel_pilihan_2']?.toString();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              OfflineSnapshotBanner(
                fromCache: result.fromCache,
                cachedAt: result.cachedAt,
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Kelas ${result.data['kelas_level'] ?? '-'} • ${result.data['nama_rombel'] ?? '-'}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                      const SizedBox(height: 14),
                      AuroraPickerField<String>(
                        label: 'Mapel Pilihan 1',
                        valueText: mapelList.contains(_mapel1) ? _mapel1 : null,
                        placeholder: 'Pilih Mapel Pilihan 1',
                        prefixIcon: Icons.looks_one_rounded,
                        accentColor: AppTheme.primaryBlue,
                        currentValue: mapelList.contains(_mapel1) ? _mapel1 : null,
                        modalTitle: 'Pilih Mapel Pilihan 1',
                        options: mapelList
                            .map(
                              (m) => AuroraPickerOption<String>(
                                value: m,
                                label: m,
                                icon: Icons.menu_book_rounded,
                                accentColor: AppTheme.primaryBlue,
                              ),
                            )
                            .toList(),
                        onSelected: (v) => setState(() => _mapel1 = v),
                      ),
                      const SizedBox(height: 10),
                      AuroraPickerField<String>(
                        label: 'Mapel Pilihan 2',
                        valueText: mapelList.contains(_mapel2) ? _mapel2 : null,
                        placeholder: 'Pilih Mapel Pilihan 2',
                        prefixIcon: Icons.looks_two_rounded,
                        accentColor: const Color(0xFF7C3AED),
                        currentValue: mapelList.contains(_mapel2) ? _mapel2 : null,
                        modalTitle: 'Pilih Mapel Pilihan 2',
                        options: mapelList
                            .map(
                              (m) => AuroraPickerOption<String>(
                                value: m,
                                label: m,
                                icon: Icons.menu_book_rounded,
                                accentColor: const Color(0xFF7C3AED),
                              ),
                            )
                            .toList(),
                        onSelected: (v) => setState(() => _mapel2 = v),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _saving ? null : _saveMapel,
                        icon: const Icon(Icons.save_outlined),
                        label: Text(_saving ? 'Menyimpan...' : 'Simpan Pilihan TKA'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Pilihan Perguruan Tinggi & Prodi',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                      if (pilihanPt != null) ...[
                        const SizedBox(height: 8),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(child: Icon(Icons.account_balance)),
                          title: Text(pilihanPt['perguruan_tinggi']?.toString() ?? '-'),
                          subtitle: Text(
                            '${pilihanPt['program_studi'] ?? '-'} (${pilihanPt['jenjang'] ?? '-'})',
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _ptSearchCtrl,
                              onSubmitted: (_) => _searchPt(),
                              decoration: const InputDecoration(
                                labelText: 'Cari Kampus (PDDikti)',
                                prefixIcon: Icon(Icons.search),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: _searchingPt ? null : _searchPt,
                            child: const Text('Cari'),
                          ),
                        ],
                      ),
                      if (_ptResults.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        AuroraPickerField<Map<String, dynamic>>(
                          label: 'Pilih Perguruan Tinggi',
                          valueText: _selectedPt?['nama']?.toString(),
                          placeholder: 'Ketuk untuk memilih PT',
                          prefixIcon: Icons.account_balance_rounded,
                          accentColor: AppTheme.emerald,
                          currentValue: _selectedPt,
                          modalTitle: 'Pilih Perguruan Tinggi',
                          options: _ptResults
                              .map(
                                (pt) => AuroraPickerOption<Map<String, dynamic>>(
                                  value: pt,
                                  label: pt['nama']?.toString() ?? '-',
                                  icon: Icons.account_balance_rounded,
                                  accentColor: AppTheme.emerald,
                                ),
                              )
                              .toList(),
                          onSelected: _loadProdi,
                        ),
                      ],
                      if (_prodiResults.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        AuroraPickerField<Map<String, dynamic>>(
                          label: 'Pilih Program Studi',
                          valueText: _selectedProdi != null
                              ? '${_selectedProdi!['jenjang'] ?? ''} ${_selectedProdi!['nama'] ?? '-'}'.trim()
                              : null,
                          placeholder: 'Ketuk untuk memilih Program Studi',
                          prefixIcon: Icons.school_rounded,
                          accentColor: const Color(0xFF0891B2),
                          currentValue: _selectedProdi,
                          modalTitle: 'Pilih Program Studi',
                          modalSubtitle: _selectedPt?['nama']?.toString(),
                          options: _prodiResults
                              .map(
                                (pr) => AuroraPickerOption<Map<String, dynamic>>(
                                  value: pr,
                                  label: '${pr['jenjang'] ?? ''} ${pr['nama'] ?? '-'}'.trim(),
                                  icon: Icons.school_rounded,
                                  accentColor: const Color(0xFF0891B2),
                                ),
                              )
                              .toList(),
                          onSelected: (v) => setState(() => _selectedProdi = v),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.tonalIcon(
                          onPressed: (_selectedProdi == null || _saving) ? null : _savePt,
                          icon: const Icon(Icons.check),
                          label: const Text('Simpan Pilihan PT'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
