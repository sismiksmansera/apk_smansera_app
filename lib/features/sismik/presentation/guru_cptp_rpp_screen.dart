import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/sismik_repository.dart';
import 'guru_rpp_form_screens.dart';
import 'guru_tugas_tambahan_widgets.dart';

class GuruCptpRppScreen extends ConsumerStatefulWidget {
  const GuruCptpRppScreen({super.key});

  @override
  ConsumerState<GuruCptpRppScreen> createState() => _GuruCptpRppScreenState();
}

class _GuruCptpRppScreenState extends ConsumerState<GuruCptpRppScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  bool _loadingCptp = true;
  bool _loadingRpp = true;
  String? _errorCptp;
  String? _errorRpp;

  List<Map<String, dynamic>> _mapelOptions = [];
  List<Map<String, dynamic>> _capaianList = [];
  List<Map<String, dynamic>> _tujuanList = [];
  List<Map<String, dynamic>> _rppList = [];
  List<String> _dimensiOptions = [];
  List<String> _metodeOptions = [];

  final _cpSearchCtrl = TextEditingController();
  final _tpSearchCtrl = TextEditingController();
  String _cpMapelFilter = '';
  String _cpFaseFilter = '';
  String _tpMapelFilter = '';
  String _tpFaseFilter = '';
  String _tpTingkatFilter = '';
  String _tpSemesterFilter = '';

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _tabCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    _loadAll();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _cpSearchCtrl.dispose();
    _tpSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    await Future.wait([_loadCptp(), _loadRpp()]);
  }

  Future<void> _loadCptp() async {
    setState(() {
      _loadingCptp = true;
      _errorCptp = null;
    });
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchCptpIndex();
      if (!mounted) return;
      if (res['success'] != true) {
        setState(() {
          _errorCptp = res['message']?.toString() ?? 'Gagal memuat CP-TP';
          _loadingCptp = false;
        });
        return;
      }
      setState(() {
        _mapelOptions = safeJsonMapList(res['mapel_options']);
        _capaianList = safeJsonMapList(res['capaian']);
        _tujuanList = safeJsonMapList(res['tujuan']);
        _loadingCptp = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorCptp = 'Gagal memuat CP-TP: $e';
        _loadingCptp = false;
      });
    }
  }

  Future<void> _loadRpp() async {
    setState(() {
      _loadingRpp = true;
      _errorRpp = null;
    });
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchRppIndex();
      if (!mounted) return;
      if (res['success'] != true) {
        setState(() {
          _errorRpp = res['message']?.toString() ?? 'Gagal memuat RPP';
          _loadingRpp = false;
        });
        return;
      }
      setState(() {
        _rppList = safeJsonMapList(res['rencana']);
        _dimensiOptions = safeJsonStringList(res['dimensi_options']);
        _metodeOptions = safeJsonStringList(res['metode_options']);
        _loadingRpp = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorRpp = 'Gagal memuat perangkat pembelajaran: $e';
        _loadingRpp = false;
      });
    }
  }

  Future<void> _openCpModal({Map<String, dynamic>? existing}) async {
    if (_mapelOptions.isEmpty) {
      showTugasSnack(context, 'Mata pelajaran pengampu belum ditemukan',
          isError: true);
      return;
    }
    var mapelId = existing != null
        ? safeJsonInt(existing['mata_pelajaran_id'])
        : safeJsonInt(_mapelOptions.first['id']);
    var fase = existing?['fase']?.toString() ?? 'E';
    final elemenCtrl =
        TextEditingController(text: existing?['elemen']?.toString() ?? '');
    final cpCtrl = TextEditingController(
        text: existing?['capaian_pembelajaran']?.toString() ?? '');
    var saving = false;

    final saved = await showAuroraCenterModal<bool>(
      context: context,
      maxWidth: 440,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                existing == null
                    ? 'Tambah Capaian Pembelajaran'
                    : 'Edit Capaian Pembelajaran',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 12),
              AuroraPickerField<int>(
                label: 'Mata Pelajaran',
                valueText: _mapelOptions
                    .firstWhere((m) => safeJsonInt(m['id']) == mapelId,
                        orElse: () => _mapelOptions.first)['nama_mapel']
                    ?.toString(),
                prefixIcon: Icons.book_rounded,
                searchable: true,
                options: [
                  for (final m in _mapelOptions)
                    AuroraPickerOption<int>(
                      value: safeJsonInt(m['id']),
                      label: m['nama_mapel']?.toString() ?? '-',
                    ),
                ],
                currentValue: mapelId,
                onSelected: (v) => setModalState(() => mapelId = v),
              ),
              const SizedBox(height: 10),
              AuroraPickerField<String>(
                label: 'Fase',
                valueText: 'Fase $fase',
                prefixIcon: Icons.layers_rounded,
                options: const [
                  AuroraPickerOption(value: 'E', label: 'Fase E (Kelas X)'),
                  AuroraPickerOption(
                      value: 'F', label: 'Fase F (Kelas XI & XII)'),
                ],
                currentValue: fase,
                onSelected: (v) => setModalState(() => fase = v),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: elemenCtrl,
                decoration: InputDecoration(
                  labelText: 'Elemen (Opsional)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: cpCtrl,
                maxLines: 5,
                decoration: InputDecoration(
                  labelText: 'Teks Capaian Pembelajaran',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: saving
                          ? null
                          : () async {
                              if (cpCtrl.text.trim().isEmpty) {
                                showTugasSnack(
                                  ctx,
                                  'Teks Capaian Pembelajaran wajib diisi',
                                  isError: true,
                                );
                                return;
                              }
                              setModalState(() => saving = true);
                              final payload = {
                                'mata_pelajaran_id': mapelId,
                                'fase': fase,
                                'elemen': elemenCtrl.text.trim(),
                                'capaian_pembelajaran': cpCtrl.text.trim(),
                              };
                              final repo = ref.read(sismikRepositoryProvider);
                              final res = existing == null
                                  ? await repo.storeCapaian(payload)
                                  : await repo.updateCapaian(
                                      safeJsonInt(existing['id']), payload);
                              if (!ctx.mounted) return;
                              if (res['success'] == true) {
                                Navigator.of(ctx).pop(true);
                              } else {
                                setModalState(() => saving = false);
                                showTugasSnack(
                                  ctx,
                                  res['message']?.toString() ?? 'Gagal',
                                  isError: true,
                                );
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.emerald,
                      ),
                      child: Text(saving ? 'Menyimpan...' : 'Simpan'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    elemenCtrl.dispose();
    cpCtrl.dispose();
    if (saved == true && mounted) {
      showTugasSnack(context, 'Capaian Pembelajaran berhasil disimpan');
      _loadCptp();
    }
  }

  Future<void> _openTpModal({
    Map<String, dynamic>? existing,
    Map<String, dynamic>? presetCp,
  }) async {
    if (_mapelOptions.isEmpty) {
      showTugasSnack(context, 'Mata pelajaran pengampu belum ditemukan',
          isError: true);
      return;
    }
    var mapelId = existing != null
        ? safeJsonInt(existing['mata_pelajaran_id'])
        : (presetCp != null
            ? safeJsonInt(presetCp['mata_pelajaran_id'])
            : safeJsonInt(_mapelOptions.first['id']));
    var cpId = existing != null
        ? (existing['capaian_pembelajaran_id'] != null
            ? safeJsonInt(existing['capaian_pembelajaran_id'])
            : null)
        : (presetCp != null ? safeJsonInt(presetCp['id']) : null);
    var fase = existing?['fase']?.toString() ??
        (presetCp?['fase']?.toString() ?? 'E');
    var tingkat = existing?['tingkat']?.toString() ?? 'X';
    var semester = existing?['semester']?.toString() ?? 'Ganjil';
    final jpCtrl = TextEditingController(
      text: existing?['jumlah_jp'] != null ? '${existing!['jumlah_jp']}' : '',
    );
    final tpCtrl = TextEditingController(
      text: existing?['tujuan_pembelajaran']?.toString() ?? '',
    );
    var saving = false;

    final saved = await showAuroraCenterModal<bool>(
      context: context,
      maxWidth: 440,
      maxHeightFraction: 0.9,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final cpForMapel = _capaianList
              .where((c) => safeJsonInt(c['mata_pelajaran_id']) == mapelId)
              .toList();
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing == null
                      ? 'Tambah Tujuan Pembelajaran'
                      : 'Edit Tujuan Pembelajaran',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 12),
                AuroraPickerField<int>(
                  label: 'Mata Pelajaran',
                  valueText: _mapelOptions
                      .firstWhere((m) => safeJsonInt(m['id']) == mapelId,
                          orElse: () => _mapelOptions.first)['nama_mapel']
                      ?.toString(),
                  prefixIcon: Icons.book_rounded,
                  searchable: true,
                  options: [
                    for (final m in _mapelOptions)
                      AuroraPickerOption<int>(
                        value: safeJsonInt(m['id']),
                        label: m['nama_mapel']?.toString() ?? '-',
                      ),
                  ],
                  currentValue: mapelId,
                  onSelected: (v) => setModalState(() {
                    mapelId = v;
                    cpId = null;
                  }),
                ),
                const SizedBox(height: 10),
                if (cpForMapel.isNotEmpty) ...[
                  AuroraPickerField<int>(
                    label: 'Capaian Pembelajaran Terkait',
                    valueText: cpId != null
                        ? cpForMapel
                            .firstWhere((c) => safeJsonInt(c['id']) == cpId,
                                orElse: () => const {})['capaian_pembelajaran']
                            ?.toString()
                        : 'Tanpa CP / Opsional',
                    prefixIcon: Icons.flag_rounded,
                    searchable: true,
                    options: [
                      for (final c in cpForMapel)
                        AuroraPickerOption<int>(
                          value: safeJsonInt(c['id']),
                          label: c['capaian_pembelajaran']?.toString() ?? '-',
                          subtitle: 'Fase ${c['fase'] ?? '-'} • ${c['elemen'] ?? '-'}',
                        ),
                    ],
                    currentValue: cpId,
                    onSelected: (v) {
                      final matched = cpForMapel.firstWhere(
                          (c) => safeJsonInt(c['id']) == v,
                          orElse: () => const {});
                      setModalState(() {
                        cpId = v;
                        if ((matched['fase']?.toString() ?? '').isNotEmpty) {
                          fase = matched['fase'].toString();
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    Expanded(
                      child: AuroraPickerField<String>(
                        label: 'Fase',
                        valueText: 'Fase $fase',
                        prefixIcon: Icons.layers_rounded,
                        compact: true,
                        options: const [
                          AuroraPickerOption(value: 'E', label: 'Fase E'),
                          AuroraPickerOption(value: 'F', label: 'Fase F'),
                        ],
                        currentValue: fase,
                        onSelected: (v) => setModalState(() => fase = v),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AuroraPickerField<String>(
                        label: 'Tingkat',
                        valueText: 'Kelas $tingkat',
                        prefixIcon: Icons.class_rounded,
                        compact: true,
                        options: const [
                          AuroraPickerOption(value: 'X', label: 'Kelas X'),
                          AuroraPickerOption(value: 'XI', label: 'Kelas XI'),
                          AuroraPickerOption(value: 'XII', label: 'Kelas XII'),
                        ],
                        currentValue: tingkat,
                        onSelected: (v) => setModalState(() => tingkat = v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: AuroraPickerField<String>(
                        label: 'Semester',
                        valueText: semester,
                        prefixIcon: Icons.calendar_today_rounded,
                        compact: true,
                        options: const [
                          AuroraPickerOption(value: 'Ganjil', label: 'Ganjil'),
                          AuroraPickerOption(value: 'Genap', label: 'Genap'),
                        ],
                        currentValue: semester,
                        onSelected: (v) => setModalState(() => semester = v),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: jpCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Alokasi JP',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tpCtrl,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: 'Teks Tujuan Pembelajaran',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: saving
                            ? null
                            : () async {
                                if (tpCtrl.text.trim().isEmpty) {
                                  showTugasSnack(
                                    ctx,
                                    'Tujuan Pembelajaran wajib diisi',
                                    isError: true,
                                  );
                                  return;
                                }
                                setModalState(() => saving = true);
                                final payload = {
                                  'mata_pelajaran_id': mapelId,
                                  if (cpId != null)
                                    'capaian_pembelajaran_id': cpId,
                                  'fase': fase,
                                  'tingkat': tingkat,
                                  'semester': semester,
                                  if (jpCtrl.text.trim().isNotEmpty)
                                    'jumlah_jp':
                                        int.tryParse(jpCtrl.text.trim()),
                                  'tujuan_pembelajaran': tpCtrl.text.trim(),
                                };
                                final repo = ref.read(sismikRepositoryProvider);
                                final res = existing == null
                                    ? await repo.storeTujuan(payload)
                                    : await repo.updateTujuan(
                                        safeJsonInt(existing['id']), payload);
                                if (!ctx.mounted) return;
                                if (res['success'] == true) {
                                  Navigator.of(ctx).pop(true);
                                } else {
                                  setModalState(() => saving = false);
                                  showTugasSnack(
                                    ctx,
                                    res['message']?.toString() ?? 'Gagal',
                                    isError: true,
                                  );
                                }
                              },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.emerald,
                        ),
                        child: Text(saving ? 'Menyimpan...' : 'Simpan'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
    jpCtrl.dispose();
    tpCtrl.dispose();
    if (saved == true && mounted) {
      showTugasSnack(context, 'Tujuan Pembelajaran berhasil disimpan');
      _loadCptp();
    }
  }

  Future<void> _toggleValidasiTp(int tpId) async {
    try {
      final res =
          await ref.read(sismikRepositoryProvider).toggleValidasiTujuan(tpId);
      if (!mounted) return;
      showTugasSnack(
        context,
        res['message']?.toString() ?? 'Status validasi diperbarui',
      );
      _loadCptp();
    } catch (e) {
      if (mounted) showTugasSnack(context, 'Error: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeTab = _tabCtrl.index;
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'CP - TP & RPP',
        subtitle: 'Capaian, Tujuan & Perangkat Pembelajaran',
        gradient: AppTheme.sismikGradient,
        actions: [
          AuroraGlassIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Muat Ulang',
            onPressed: _loadAll,
          ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          indicatorWeight: 2.5,
          dividerColor: Colors.transparent,
          labelStyle:
              const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          tabs: [
            Tab(text: 'Capaian (${_capaianList.length})'),
            Tab(text: 'Tujuan (${_tujuanList.length})'),
            Tab(text: 'RPP (${_rppList.length})'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          if (activeTab == 0) {
            await _openCpModal();
          } else if (activeTab == 1) {
            await _openTpModal();
          } else {
            final created = await Navigator.of(context).push<bool>(
              MaterialPageRoute(
                builder: (_) => RppFormScreen(
                  dimensiOptions: _dimensiOptions,
                  metodeOptions: _metodeOptions,
                ),
              ),
            );
            if (created == true && mounted) _loadRpp();
          }
        },
        backgroundColor: AppTheme.emerald,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(
          activeTab == 0
              ? 'Tambah CP'
              : activeTab == 1
                  ? 'Tambah TP'
                  : 'Buat RPP',
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          _buildCapaianTab(),
          _buildTujuanTab(),
          _buildRppTab(),
        ],
      ),
    );
  }

  Widget _buildCapaianTab() {
    if (_loadingCptp) return const Center(child: CircularProgressIndicator());
    if (_errorCptp != null) {
      return EmptyModernState(
        icon: Icons.error_outline_rounded,
        title: 'Gagal Memuat Capaian',
        subtitle: _errorCptp!,
        action: FilledButton.icon(
          onPressed: _loadCptp,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Coba Lagi'),
        ),
      );
    }

    final mapelNames = _mapelOptions
        .map((m) => m['nama_mapel']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
    final q = _cpSearchCtrl.text.trim().toLowerCase();
    final filtered = _capaianList.where((cp) {
      if (_cpMapelFilter.isNotEmpty &&
          cp['nama_mapel']?.toString() != _cpMapelFilter) {
        return false;
      }
      if (_cpFaseFilter.isNotEmpty && cp['fase']?.toString() != _cpFaseFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return (cp['capaian_pembelajaran']?.toString().toLowerCase().contains(q) ??
              false) ||
          (cp['elemen']?.toString().toLowerCase().contains(q) ?? false);
    }).toList();

    final tpByCp = <int, List<Map<String, dynamic>>>{};
    for (final tp in _tujuanList) {
      final cpId = safeJsonInt(tp['capaian_pembelajaran_id']);
      if (cpId > 0) {
        tpByCp.putIfAbsent(cpId, () => []).add(tp);
      }
    }

    return RefreshIndicator(
      onRefresh: _loadCptp,
      child: ResponsiveBodyFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
          children: [
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: AuroraPickerField<String>(
                    label: 'Mapel',
                    valueText:
                        _cpMapelFilter.isEmpty ? 'Semua Mapel' : _cpMapelFilter,
                    prefixIcon: Icons.book_rounded,
                    compact: true,
                    options: [
                      const AuroraPickerOption(value: '', label: 'Semua Mapel'),
                      for (final m in mapelNames)
                        AuroraPickerOption(value: m, label: m),
                    ],
                    currentValue: _cpMapelFilter,
                    onSelected: (v) => setState(() => _cpMapelFilter = v),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AuroraPickerField<String>(
                    label: 'Fase',
                    valueText:
                        _cpFaseFilter.isEmpty ? 'Semua' : 'Fase $_cpFaseFilter',
                    prefixIcon: Icons.layers_rounded,
                    compact: true,
                    options: const [
                      AuroraPickerOption(value: '', label: 'Semua Fase'),
                      AuroraPickerOption(value: 'E', label: 'Fase E'),
                      AuroraPickerOption(value: 'F', label: 'Fase F'),
                    ],
                    currentValue: _cpFaseFilter,
                    onSelected: (v) => setState(() => _cpFaseFilter = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TugasSearchField(
              controller: _cpSearchCtrl,
              hintText: 'Cari elemen atau teks capaian pembelajaran...',
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            if (filtered.isEmpty)
              const EmptyModernState(
                icon: Icons.flag_outlined,
                title: 'Belum Ada Capaian Pembelajaran',
                subtitle: 'Tambahkan CP atau ubah filter pencarian.',
              )
            else
              for (final cp in filtered)
                _buildCpCard(cp, tpByCp[safeJsonInt(cp['id'])] ?? const []),
          ],
        ),
      ),
    );
  }

  Widget _buildCpCard(
    Map<String, dynamic> cp,
    List<Map<String, dynamic>> childTps,
  ) {
    final cpId = safeJsonInt(cp['id']);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: AppTheme.softShadow(),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _badge(cp['nama_mapel']?.toString() ?? '-', AppTheme.primary),
                  if ((cp['fase']?.toString() ?? '').isNotEmpty)
                    _badge('Fase ${cp['fase']}', const Color(0xFF7C3AED)),
                  _badge('${childTps.length} TP', AppTheme.emerald),
                ],
              ),
              if ((cp['elemen']?.toString() ?? '').isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Elemen: ${cp['elemen']}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.muted,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                cp['capaian_pembelajaran']?.toString() ?? '-',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.ink,
                  height: 1.4,
                ),
              ),
            ],
          ),
          children: [
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => _openTpModal(presetCp: cp),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('Tambah TP'),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.edit_outlined,
                      size: 19, color: AppTheme.primary),
                  onPressed: () => _openCpModal(existing: cp),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded,
                      size: 19, color: Color(0xFFDC2626)),
                  onPressed: () async {
                    final ok = await showTugasConfirmModal(
                      context: context,
                      title: 'Hapus Capaian Pembelajaran?',
                      message:
                          'CP ini beserta ${childTps.length} TP di dalamnya akan dihapus.',
                    );
                    if (!ok || !mounted) return;
                    await ref.read(sismikRepositoryProvider).deleteCapaian(cpId);
                    if (mounted) {
                      showTugasSnack(context, 'CP berhasil dihapus');
                      _loadCptp();
                    }
                  },
                ),
              ],
            ),
            if (childTps.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Belum ada Tujuan Pembelajaran pada CP ini.',
                  style: TextStyle(fontSize: 12, color: AppTheme.muted),
                ),
              )
            else
              for (final tp in childTps) _buildTpCard(tp, nested: true),
          ],
        ),
      ),
    );
  }

  Widget _buildTujuanTab() {
    if (_loadingCptp) return const Center(child: CircularProgressIndicator());
    if (_errorCptp != null) {
      return EmptyModernState(
        icon: Icons.error_outline_rounded,
        title: 'Gagal Memuat Tujuan Pembelajaran',
        subtitle: _errorCptp!,
        action: FilledButton.icon(
          onPressed: _loadCptp,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Coba Lagi'),
        ),
      );
    }

    final mapelNames = _mapelOptions
        .map((m) => m['nama_mapel']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
    final q = _tpSearchCtrl.text.trim().toLowerCase();
    final filtered = _tujuanList.where((tp) {
      if (_tpMapelFilter.isNotEmpty &&
          tp['nama_mapel']?.toString() != _tpMapelFilter) {
        return false;
      }
      if (_tpFaseFilter.isNotEmpty && tp['fase']?.toString() != _tpFaseFilter) {
        return false;
      }
      if (_tpTingkatFilter.isNotEmpty &&
          tp['tingkat']?.toString() != _tpTingkatFilter) {
        return false;
      }
      if (_tpSemesterFilter.isNotEmpty &&
          tp['semester']?.toString() != _tpSemesterFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return (tp['tujuan_pembelajaran']?.toString().toLowerCase().contains(q) ??
              false) ||
          (tp['capaian_text']?.toString().toLowerCase().contains(q) ?? false);
    }).toList();

    final validatedCount =
        filtered.where((t) => t['divalidasi'] == true).length;

    return RefreshIndicator(
      onRefresh: _loadCptp,
      child: ResponsiveBodyFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
          children: [
            TugasKpiStrip(
              items: [
                (
                  label: 'Total TP',
                  value: '${filtered.length}',
                  icon: Icons.track_changes_rounded,
                  color: AppTheme.primary,
                ),
                (
                  label: 'Disetujui',
                  value: '$validatedCount',
                  icon: Icons.verified_rounded,
                  color: AppTheme.emerald,
                ),
                (
                  label: 'Belum',
                  value: '${filtered.length - validatedCount}',
                  icon: Icons.schedule_rounded,
                  color: const Color(0xFFD97706),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AuroraPickerField<String>(
                    label: 'Mapel',
                    valueText:
                        _tpMapelFilter.isEmpty ? 'Semua Mapel' : _tpMapelFilter,
                    prefixIcon: Icons.book_rounded,
                    compact: true,
                    options: [
                      const AuroraPickerOption(value: '', label: 'Semua Mapel'),
                      for (final m in mapelNames)
                        AuroraPickerOption(value: m, label: m),
                    ],
                    currentValue: _tpMapelFilter,
                    onSelected: (v) => setState(() => _tpMapelFilter = v),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AuroraPickerField<String>(
                    label: 'Fase',
                    valueText:
                        _tpFaseFilter.isEmpty ? 'Semua' : 'Fase $_tpFaseFilter',
                    prefixIcon: Icons.layers_rounded,
                    compact: true,
                    options: const [
                      AuroraPickerOption(value: '', label: 'Semua Fase'),
                      AuroraPickerOption(value: 'E', label: 'Fase E'),
                      AuroraPickerOption(value: 'F', label: 'Fase F'),
                    ],
                    currentValue: _tpFaseFilter,
                    onSelected: (v) => setState(() => _tpFaseFilter = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: AuroraPickerField<String>(
                    label: 'Tingkat',
                    valueText: _tpTingkatFilter.isEmpty
                        ? 'Semua'
                        : 'Kelas $_tpTingkatFilter',
                    prefixIcon: Icons.class_rounded,
                    compact: true,
                    options: const [
                      AuroraPickerOption(value: '', label: 'Semua Tingkat'),
                      AuroraPickerOption(value: 'X', label: 'Kelas X'),
                      AuroraPickerOption(value: 'XI', label: 'Kelas XI'),
                      AuroraPickerOption(value: 'XII', label: 'Kelas XII'),
                    ],
                    currentValue: _tpTingkatFilter,
                    onSelected: (v) => setState(() => _tpTingkatFilter = v),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AuroraPickerField<String>(
                    label: 'Semester',
                    valueText: _tpSemesterFilter.isEmpty
                        ? 'Semua'
                        : _tpSemesterFilter,
                    prefixIcon: Icons.calendar_today_rounded,
                    compact: true,
                    options: const [
                      AuroraPickerOption(value: '', label: 'Semua Semester'),
                      AuroraPickerOption(value: 'Ganjil', label: 'Ganjil'),
                      AuroraPickerOption(value: 'Genap', label: 'Genap'),
                    ],
                    currentValue: _tpSemesterFilter,
                    onSelected: (v) => setState(() => _tpSemesterFilter = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TugasSearchField(
              controller: _tpSearchCtrl,
              hintText: 'Cari teks tujuan pembelajaran...',
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            if (filtered.isEmpty)
              const EmptyModernState(
                icon: Icons.track_changes_outlined,
                title: 'Belum Ada Tujuan Pembelajaran',
                subtitle: 'Tambahkan TP baru atau sesuaikan filter.',
              )
            else
              for (final tp in filtered) _buildTpCard(tp),
          ],
        ),
      ),
    );
  }

  Widget _buildTpCard(Map<String, dynamic> tp, {bool nested = false}) {
    final tpId = safeJsonInt(tp['id']);
    final isValidated = tp['divalidasi'] == true;
    final isMine = tp['is_mine'] == true;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: nested ? const Color(0xFFF8FAFC) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isValidated
              ? AppTheme.emerald.withValues(alpha: 0.35)
              : AppTheme.cardBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              if (!nested)
                _badge(tp['nama_mapel']?.toString() ?? '-', AppTheme.primary),
              if (tp['jumlah_jp'] != null)
                _badge('${tp['jumlah_jp']} JP', const Color(0xFF0284C7)),
              if ((tp['tingkat']?.toString() ?? '').isNotEmpty)
                _badge('Kelas ${tp['tingkat']}', const Color(0xFF7C3AED)),
              if ((tp['semester']?.toString() ?? '').isNotEmpty)
                _badge(tp['semester'].toString(), const Color(0xFFD97706)),
              _badge(
                isValidated ? 'Disetujui' : 'Belum divalidasi',
                isValidated ? AppTheme.emerald : AppTheme.muted,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            tp['tujuan_pembelajaran']?.toString() ?? '-',
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.ink,
              height: 1.4,
            ),
          ),
          if (!nested && (tp['capaian_text']?.toString() ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'CP: ${tp['capaian_text']}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: AppTheme.muted),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () => _toggleValidasiTp(tpId),
                icon: Icon(
                  isValidated
                      ? Icons.undo_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 16,
                ),
                label: Text(
                  isValidated ? 'Batalkan' : 'Validasi',
                  style: const TextStyle(fontSize: 12),
                ),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor:
                      isValidated ? AppTheme.muted : AppTheme.emerald,
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.edit_outlined,
                    size: 18, color: AppTheme.primary),
                onPressed: () => _openTpModal(existing: tp),
              ),
              if (isMine)
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded,
                      size: 18, color: Color(0xFFDC2626)),
                  onPressed: () async {
                    final ok = await showTugasConfirmModal(
                      context: context,
                      title: 'Hapus Tujuan Pembelajaran?',
                      message: 'TP buatan Anda ini akan dihapus permanen.',
                    );
                    if (!ok || !mounted) return;
                    await ref.read(sismikRepositoryProvider).deleteTujuan(tpId);
                    if (mounted) {
                      showTugasSnack(context, 'TP berhasil dihapus');
                      _loadCptp();
                    }
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRppTab() {
    if (_loadingRpp) return const Center(child: CircularProgressIndicator());
    if (_errorRpp != null) {
      return EmptyModernState(
        icon: Icons.error_outline_rounded,
        title: 'Gagal Memuat Perangkat Ajar',
        subtitle: _errorRpp!,
        action: FilledButton.icon(
          onPressed: _loadRpp,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Coba Lagi'),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadRpp,
      child: ResponsiveBodyFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
          children: [
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      final created = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => RppFormScreen(
                            dimensiOptions: _dimensiOptions,
                            metodeOptions: _metodeOptions,
                          ),
                        ),
                      );
                      if (created == true && mounted) _loadRpp();
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.emerald,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                    label: const Text('Buat Perangkat'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final copied = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => CariRppScreen(
                            dimensiOptions: _dimensiOptions,
                            metodeOptions: _metodeOptions,
                          ),
                        ),
                      );
                      if (copied == true && mounted) _loadRpp();
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.search_rounded, size: 18),
                    label: const Text('Cari Referensi'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_rppList.isEmpty)
              const EmptyModernState(
                icon: Icons.menu_book_outlined,
                title: 'Belum Ada Perangkat Pembelajaran',
                subtitle:
                    'Buat RPP/Modul Ajar baru (dengan bantuan AI) atau salin perangkat referensi dari guru lain.',
              )
            else
              for (final r in _rppList) _buildRppCard(r),
          ],
        ),
      ),
    );
  }

  Widget _buildRppCard(Map<String, dynamic> r) {
    final disalinDari = r['disalin_dari_nama_guru']?.toString() ?? '';
    final disalinOleh = safeJsonMapList(r['disalin_oleh']);
    final catatanAdmin = r['catatan_admin']?.toString() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: AppTheme.softShadow(),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () async {
          final changed = await Navigator.of(context).push<bool>(
            MaterialPageRoute(
              builder: (_) => RppDetailScreen(
                rpp: r,
                dimensiOptions: _dimensiOptions,
                metodeOptions: _metodeOptions,
              ),
            ),
          );
          if (changed == true && mounted) _loadRpp();
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _badge(r['nama_mapel']?.toString() ?? '-', AppTheme.primary),
                  _badge('Kelas ${r['nama_rombel'] ?? '-'}', AppTheme.emerald),
                  _badge('Fase ${r['fase'] ?? '-'}', const Color(0xFF7C3AED)),
                  _badge(
                    '${safeJsonInt(r['jumlah_pertemuan'], 1)} Pertemuan',
                    const Color(0xFFD97706),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                r['materi_topik']?.toString() ?? '-',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Model: ${r['model_metode'] ?? '-'}',
                style: const TextStyle(fontSize: 12.5, color: AppTheme.muted),
              ),
              if (disalinDari.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Disalin dari: $disalinDari',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (disalinOleh.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Diadaptasi oleh ${disalinOleh.length} guru lain',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.emerald,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (catatanAdmin.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Ada catatan admin',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF92400E),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: () => openRppPrintPreview(context, ref, r),
                  icon: const Icon(Icons.print_rounded, size: 16),
                  label: const Text(
                    'Cetak / PDF',
                    style: TextStyle(fontSize: 12),
                  ),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: const Color(0xFF2563EB),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}
