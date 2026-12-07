import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/sismik_repository.dart';
import 'guru_penilaian_modals.dart';
import 'guru_raport_modals.dart';

class GuruRaportScreen extends ConsumerStatefulWidget {
  const GuruRaportScreen({super.key});

  @override
  ConsumerState<GuruRaportScreen> createState() => _GuruRaportScreenState();
}

class _GuruRaportScreenState extends ConsumerState<GuruRaportScreen> {
  List<Map<String, dynamic>> _mapelList = [];
  List<Map<String, dynamic>> _rombelList = [];
  List<String> _jenisAsesmenOptions = [];
  List<Map<String, dynamic>> _students = [];

  Map<String, dynamic>? _selectedMapel;
  final List<Map<String, dynamic>> _selectedRombels = [];
  final Set<String> _selectedJenis = {};

  bool _includeCrossTeacher = false;
  bool _loading = true;
  bool _loadingRombel = false;
  bool _calculating = false;
  bool _savingDraft = false;
  bool _finalizing = false;

  String _tahunPelajaran = '';
  String _semester = '';

  // Persentase bobot (harus 100%)
  final _pctProsesCtrl = TextEditingController(text: '40');
  final _pctAsesmenCtrl = TextEditingController(text: '40');
  final _pctKehadiranCtrl = TextEditingController(text: '20');

  // Konversi nilai (Katrol)
  bool _useKonversi = false;
  final _minKonvCtrl = TextEditingController(text: '75');
  final _maxKonvCtrl = TextEditingController(text: '95');
  double _actualMin = 0;
  double _actualMax = 100;

  // Manual override nilai per siswa (key: siswa_id)
  final Map<String, double> _manualKonvOverrides = {};
  final Map<String, double> _manualRawOverrides = {};

  // Status finalisasi & draft
  bool _allFinalized = false;
  bool _anyFinalized = false;
  bool _canFinalize = false;
  bool _lockActive = false;
  String? _draftUpdatedAt;
  String? _draftSavedBy;
  bool _viewingFinalized = false;

  String _searchQuery = '';
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadMapel();
  }

  @override
  void dispose() {
    _pctProsesCtrl.dispose();
    _pctAsesmenCtrl.dispose();
    _pctKehadiranCtrl.dispose();
    _minKonvCtrl.dispose();
    _maxKonvCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  int get _pctProses => int.tryParse(_pctProsesCtrl.text.trim()) ?? 0;
  int get _pctAsesmen => int.tryParse(_pctAsesmenCtrl.text.trim()) ?? 0;
  int get _pctKehadiran => int.tryParse(_pctKehadiranCtrl.text.trim()) ?? 0;
  int get _totalPct => _pctProses + _pctAsesmen + _pctKehadiran;

  Future<void> _loadMapel() async {
    try {
      final res =
          await ref.read(sismikRepositoryProvider).fetchNilaiRaportSelector();
      final raw = (res.data['mapel_list'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _mapelList = raw;
          _tahunPelajaran = res.data['tahun_pelajaran']?.toString() ?? '';
          _semester = res.data['semester']?.toString() ?? '';
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat mapel raport: $e')),
        );
      }
    }
  }

  Future<void> _loadRombel(Map<String, dynamic> mapel) async {
    setState(() {
      _selectedMapel = mapel;
      _selectedRombels.clear();
      _rombelList = [];
      _jenisAsesmenOptions = [];
      _selectedJenis.clear();
      _students = [];
      _loadingRombel = true;
      _allFinalized = false;
      _anyFinalized = false;
      _canFinalize = false;
      _viewingFinalized = false;
      _draftUpdatedAt = null;
    });
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .fetchNilaiRaportRombel(
            mapel['id'],
            includeCrossTeacher: _includeCrossTeacher,
          );
      final list = (res['rombel_list'] as List? ?? const [])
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
        setState(() => _loadingRombel = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat rombel: $e')),
        );
      }
    }
  }

  String _rombelKey(Map<String, dynamic> r) =>
      '${r['tipe_rombel'] ?? 'reguler'}:${r['id']}';

  Future<void> _toggleRombel(Map<String, dynamic> rombel) async {
    final key = _rombelKey(rombel);
    final idx = _selectedRombels.indexWhere((r) => _rombelKey(r) == key);
    setState(() {
      if (idx >= 0) {
        _selectedRombels.removeAt(idx);
      } else {
        _selectedRombels.add(rombel);
      }
      _students = [];
      _viewingFinalized = false;
      _manualKonvOverrides.clear();
      _manualRawOverrides.clear();
      _draftUpdatedAt = null;
    });
    if (_selectedRombels.isEmpty) {
      setState(() {
        _jenisAsesmenOptions = [];
        _selectedJenis.clear();
        _allFinalized = false;
        _anyFinalized = false;
        _canFinalize = false;
      });
      return;
    }
    await Future.wait([
      _loadJenisAsesmen(),
      _checkFinalisasiStatus(),
    ]);
    if (!_allFinalized && mounted) {
      await _tryLoadDraft();
    }
  }

  Future<void> _loadJenisAsesmen() async {
    if (_selectedMapel == null || _selectedRombels.isEmpty) return;
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .fetchNilaiRaportJenisAsesmen(
            mapel: _selectedMapel!['nama_mapel']?.toString() ?? '',
            rombels: _selectedRombels,
          );
      final list = (res['data'] as List? ?? const [])
          .map((e) => e.toString())
          .toList();
      if (mounted) {
        setState(() {
          _jenisAsesmenOptions = list;
          _selectedJenis.retainAll(list);
          if (_selectedJenis.isEmpty && list.isNotEmpty) {
            _selectedJenis.addAll(list);
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _checkFinalisasiStatus() async {
    if (_selectedMapel == null || _selectedRombels.isEmpty) return;
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .fetchNilaiRaportFinalisasiStatus(
            mapel: _selectedMapel!['nama_mapel']?.toString() ?? '',
            idMapel: _selectedMapel!['id'],
            rombels: _selectedRombels,
          );
      if (mounted) {
        setState(() {
          _lockActive = res['lock_active'] == true;
          _allFinalized = res['already_finalized'] == true;
          _anyFinalized = res['any_finalized'] == true;
          _canFinalize = res['can_finalize'] == true;
        });
      }
    } catch (_) {}
  }

  Future<void> _tryLoadDraft() async {
    if (_selectedMapel == null || _selectedRombels.isEmpty) return;
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .loadNilaiRaportDraft(
            mapel: _selectedMapel!['nama_mapel']?.toString() ?? '',
            idMapel: _selectedMapel!['id'],
            rombels: _selectedRombels,
          );
      if (res['has_draft'] != true || !mounted) return;
      final draft = (res['draft'] as Map<String, dynamic>?) ?? const {};
      final data = (res['data'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final konvMap = (res['manual_konversi_overrides'] as Map? ?? const {});
      final rawMap = (res['manual_raw_overrides'] as Map? ?? const {});

      setState(() {
        _pctProsesCtrl.text = '${draft['pct_proses'] ?? 40}';
        _pctAsesmenCtrl.text = '${draft['pct_asesmen'] ?? 40}';
        _pctKehadiranCtrl.text = '${draft['pct_kehadiran'] ?? 20}';
        final jList = (draft['jenis_asesmen'] as List? ?? const [])
            .map((e) => e.toString())
            .toSet();
        if (jList.isNotEmpty) {
          _selectedJenis
            ..clear()
            ..addAll(jList);
        }
        final nMin = draft['nilai_min'];
        final nMax = draft['nilai_max'];
        if (nMin != null && nMax != null) {
          _useKonversi = true;
          _minKonvCtrl.text = formatStatNilai(nMin);
          _maxKonvCtrl.text = formatStatNilai(nMax);
        } else {
          _useKonversi = false;
        }
        _actualMin = double.tryParse('${res['actual_min'] ?? 0}') ?? 0;
        _actualMax = double.tryParse('${res['actual_max'] ?? 100}') ?? 100;
        _manualKonvOverrides.clear();
        konvMap.forEach((k, v) {
          final parsed = double.tryParse(v.toString());
          if (parsed != null) _manualKonvOverrides[k.toString()] = parsed;
        });
        _manualRawOverrides.clear();
        rawMap.forEach((k, v) {
          final parsed = double.tryParse(v.toString());
          if (parsed != null) _manualRawOverrides[k.toString()] = parsed;
        });
        _students = data;
        _draftUpdatedAt = draft['updated_at']?.toString();
        _draftSavedBy = draft['saved_by_guru_nama']?.toString();
      });
    } catch (_) {}
  }

  Future<void> _loadFinalized() async {
    if (_selectedMapel == null || _selectedRombels.isEmpty) return;
    setState(() => _calculating = true);
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .loadNilaiRaportFinalized(
            mapel: _selectedMapel!['nama_mapel']?.toString() ?? '',
            idMapel: _selectedMapel!['id'],
            rombels: _selectedRombels,
          );
      final list = (res['data'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _students = list;
          _viewingFinalized = true;
          _calculating = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _calculating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat nilai final: $e')),
        );
      }
    }
  }

  Future<void> _calculate() async {
    if (_selectedMapel == null || _selectedRombels.isEmpty) return;
    if (_totalPct != 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Total persentase harus 100% (saat ini $_totalPct%).'),
        ),
      );
      return;
    }

    double? nMin;
    double? nMax;
    if (_useKonversi) {
      nMin = double.tryParse(_minKonvCtrl.text.trim().replaceAll(',', '.'));
      nMax = double.tryParse(_maxKonvCtrl.text.trim().replaceAll(',', '.'));
      if (nMin == null || nMax == null || nMin < 0 || nMax > 100 || nMin > nMax) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Rentang konversi nilai tidak valid (0 <= Min <= Max <= 100).'),
          ),
        );
        return;
      }
    }

    setState(() {
      _calculating = true;
      _viewingFinalized = false;
    });
    try {
      final res =
          await ref.read(sismikRepositoryProvider).calculateNilaiRaport({
        'id_mapel': _selectedMapel!['id'],
        'mapel_name': _selectedMapel!['nama_mapel'],
        'rombels': _buildRombelsPayload(),
        'pct_proses': _pctProses,
        'pct_asesmen': _pctAsesmen,
        'pct_kehadiran': _pctKehadiran,
        'jenis_asesmen': _selectedJenis.toList(),
        if (_useKonversi) 'nilai_min': nMin,
        if (_useKonversi) 'nilai_max': nMax,
      });

      final list = (res['data'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _students = list;
          _actualMin = double.tryParse('${res['actual_min'] ?? 0}') ?? 0;
          _actualMax = double.tryParse('${res['actual_max'] ?? 100}') ?? 100;
          _manualKonvOverrides.clear();
          _manualRawOverrides.clear();
          _calculating = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _calculating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghitung nilai: $e')),
        );
      }
    }
  }

  /// Hitung ulang konversi di sisi klien secara real-time saat guru mengubah
  /// toggle konversi / rentang min-max setelah calculate tanpa request ulang!
  void _reapplyKonversiLocally() {
    if (_students.isEmpty || _viewingFinalized) return;
    final tMin =
        double.tryParse(_minKonvCtrl.text.trim().replaceAll(',', '.')) ?? 75;
    final tMax =
        double.tryParse(_maxKonvCtrl.text.trim().replaceAll(',', '.')) ?? 95;
    final range = _actualMax - _actualMin;

    setState(() {
      for (final st in _students) {
        final raw = double.tryParse('${st['raw_score'] ?? 0}') ?? 0;
        if (_useKonversi) {
          final conv = range > 0
              ? tMin + ((raw - _actualMin) / range) * (tMax - tMin)
              : (tMin + tMax) / 2;
          st['converted_score'] = double.parse(conv.toStringAsFixed(2));
        } else {
          st['converted_score'] = raw;
        }
      }
    });
  }

  double _effectiveFinalScore(Map<String, dynamic> st) {
    if (_viewingFinalized) {
      return double.tryParse('${st['nilai_final'] ?? 0}') ?? 0;
    }
    final sid = (st['siswa_id'] ?? st['id']).toString();
    if (_useKonvOverrideActive(sid)) {
      return _useKonversi
          ? _manualKonvOverrides[sid]!
          : _manualRawOverrides[sid]!;
    }
    if (_useKonversi) {
      return double.tryParse('${st['converted_score'] ?? st['raw_score'] ?? 0}') ?? 0;
    }
    return double.tryParse('${st['raw_score'] ?? 0}') ?? 0;
  }

  bool _useKonvOverrideActive(String sid) {
    return _useKonversi
        ? _manualKonvOverrides.containsKey(sid)
        : _manualRawOverrides.containsKey(sid);
  }

  Future<void> _editStudentScore(Map<String, dynamic> st) async {
    if (_viewingFinalized) return;
    final sid = (st['siswa_id'] ?? st['id']).toString();
    final cur = _effectiveFinalScore(st);
    final ctrl = TextEditingController(text: cur.round().toString());
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sesuaikan Nilai Raport', style: TextStyle(fontSize: 15)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              st['nama']?.toString() ?? '-',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            Text(
              'Nilai hasil hitung: ${formatStatNilai(_useKonversi ? st['converted_score'] : st['raw_score'])}',
              style: const TextStyle(fontSize: 11, color: AppTheme.muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Nilai Akhir (0 - 100)',
                isDense: true,
              ),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        actions: [
          if (_useKonvOverrideActive(sid))
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'reset'),
              child: const Text('Reset Otomatis'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final n = double.tryParse(ctrl.text.trim().replaceAll(',', '.'));
              if (n == null || n < 0 || n > 100) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Masukkan angka 0 - 100')),
                );
                return;
              }
              Navigator.pop(ctx, 'save:${n.toString()}');
            },
            child: const Text('Terapkan'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (action == null) return;

    setState(() {
      if (action == 'reset') {
        if (_useKonversi) {
          _manualKonvOverrides.remove(sid);
        } else {
          _manualRawOverrides.remove(sid);
        }
      } else if (action.startsWith('save:')) {
        final v = double.parse(action.substring(5));
        if (_useKonversi) {
          _manualKonvOverrides[sid] = v;
        } else {
          _manualRawOverrides[sid] = v;
        }
      }
    });
  }

  Future<void> _saveDraft() async {
    if (_students.isEmpty || _selectedMapel == null || _selectedRombels.isEmpty) {
      return;
    }
    setState(() => _savingDraft = true);
    try {
      final res =
          await ref.read(sismikRepositoryProvider).saveNilaiRaportDraft({
        'id_mapel': _selectedMapel!['id'],
        'mapel_name': _selectedMapel!['nama_mapel'],
        'rombels': _buildRombelsPayload(),
        'pct_proses': _pctProses,
        'pct_asesmen': _pctAsesmen,
        'pct_kehadiran': _pctKehadiran,
        'jenis_asesmen': _selectedJenis.toList(),
        'nilai_min': _useKonversi ? double.tryParse(_minKonvCtrl.text) : null,
        'nilai_max': _useKonversi ? double.tryParse(_maxKonvCtrl.text) : null,
        'actual_min': _actualMin,
        'actual_max': _actualMax,
        'manual_konversi_overrides': _manualKonvOverrides,
        'manual_raw_overrides': _manualRawOverrides,
        'students': _students,
      });
      if (mounted) {
        setState(() {
          _savingDraft = false;
          _draftUpdatedAt = res['updated_at']?.toString();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message']?.toString() ?? 'Draft tersimpan.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _savingDraft = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan draft: $e')),
        );
      }
    }
  }

  Future<void> _finalisasi() async {
    if (_students.isEmpty || !_canFinalize) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Finalisasi Nilai Raport', style: TextStyle(fontSize: 15)),
        content: Text(
          'Nilai raport ${_selectedMapel?['nama_mapel']} untuk ${_selectedRombels.length} rombel (${_students.length} siswa) akan dikunci dan dikirim ke Leger.\n\nLanjutkan?',
          style: const TextStyle(fontSize: 12.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.emerald),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Finalisasi Sekarang'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _finalizing = true);
    try {
      final res =
          await ref.read(sismikRepositoryProvider).finalisasiNilaiRaport({
        'id_mapel': _selectedMapel!['id'],
        'mapel_name': _selectedMapel!['nama_mapel'],
        'rombels': _buildRombelsPayload(),
        'pct_proses': _pctProses,
        'pct_asesmen': _pctAsesmen,
        'pct_kehadiran': _pctKehadiran,
        'jenis_asesmen': _selectedJenis.toList(),
        'nilai_min': _useKonversi ? double.tryParse(_minKonvCtrl.text) : null,
        'nilai_max': _useKonversi ? double.tryParse(_maxKonvCtrl.text) : null,
        'manual_overrides': _manualKonvOverrides.entries
            .map((e) => {'siswa_id': int.tryParse(e.key) ?? e.key, 'value': e.value})
            .toList(),
        'raw_overrides': _manualRawOverrides.entries
            .map((e) => {'siswa_id': int.tryParse(e.key) ?? e.key, 'value': e.value})
            .toList(),
      });
      if (mounted) {
        setState(() => _finalizing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message']?.toString() ?? 'Finalisasi nilai berhasil.',
            ),
          ),
        );
        await _checkFinalisasiStatus();
        await _loadFinalized();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _finalizing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal finalisasi: $e')),
        );
      }
    }
  }

  Future<void> _ajukanBukaFinalisasi() async {
    final alasanCtrl = TextEditingController();
    final alasan = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ajukan Buka Finalisasi', style: TextStyle(fontSize: 15)),
        content: TextField(
          controller: alasanCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Alasan Pembukaan Finalisasi *',
            hintText: 'Contoh: Ada revisi nilai susulan siswa',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.accentAmber),
            onPressed: () {
              final t = alasanCtrl.text.trim();
              if (t.isEmpty) return;
              Navigator.pop(ctx, t);
            },
            child: const Text('Kirim Pengajuan'),
          ),
        ],
      ),
    );
    alasanCtrl.dispose();
    if (alasan == null || alasan.isEmpty) return;

    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .ajukanBukaFinalisasiRaport({
        'id_mapel': _selectedMapel!['id'],
        'mapel_name': _selectedMapel!['nama_mapel'],
        'rombels': _buildRombelsPayload(),
        'alasan': alasan,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message']?.toString() ?? 'Pengajuan terkirim ke Admin.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengirim pengajuan: $e')),
        );
      }
    }
  }

  List<Map<String, dynamic>> _buildRombelsPayload() => _selectedRombels
      .map(
        (r) => {
          'id_rombel': r['id'],
          'nama_rombel': r['nama_rombel'],
          'tipe_rombel': r['tipe_rombel'] ?? 'reguler',
          'guru_id': r['guru_id'],
        },
      )
      .toList();

  @override
  Widget build(BuildContext context) {
    final q = _searchQuery.trim().toLowerCase();
    final filtered = _students.where((st) {
      if (q.isEmpty) return true;
      final nama = (st['nama'] ?? '').toString().toLowerCase();
      final nisn = (st['nisn'] ?? '').toString().toLowerCase();
      return nama.contains(q) || nisn.contains(q);
    }).toList();

    final avgFinal = _students.isEmpty
        ? 0.0
        : _students.map(_effectiveFinalScore).reduce((a, b) => a + b) /
            _students.length;

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Pengolahan Nilai Raport',
        subtitle: _tahunPelajaran.isNotEmpty
            ? 'TP $_tahunPelajaran · Semester $_semester'
            : 'Bobot Penilaian, Konversi Katrol & Finalisasi',
        gradient: AppTheme.sismikGradient,
        actions: [
          if (_selectedRombels.isNotEmpty)
            AuroraGlassIconButton(
              icon: Icons.refresh_rounded,
              tooltip: 'Cek Status Finalisasi',
              onPressed: _checkFinalisasiStatus,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ResponsiveBodyFrame(
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
                      children: [
                        _buildSelectorCard(),
                        if (_selectedMapel != null &&
                            _selectedRombels.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          KompetensiRaportPanel(
                            idMapel: _selectedMapel!['id'],
                            mapelName:
                                _selectedMapel!['nama_mapel']?.toString() ?? '',
                            selectedRombels: _selectedRombels,
                            includeCrossTeacher: _includeCrossTeacher,
                          ),
                          if (_allFinalized) _buildFinalizedBanner(),
                          if (!_allFinalized && _draftUpdatedAt != null)
                            _buildDraftBanner(),
                          if (!_allFinalized) ...[
                            _buildBobotKonversiCard(),
                            const SizedBox(height: 12),
                          ],
                        ],
                        if (_calculating)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 36),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (_selectedRombels.isEmpty)
                          const EmptyModernState(
                            icon: Icons.tune_rounded,
                            title: 'Pilih Mata Pelajaran & Rombel',
                            subtitle:
                                'Anda dapat memilih satu atau beberapa rombel sekaligus untuk menghitung & mengkonversi nilai raport.',
                            color: AppTheme.emerald,
                          )
                        else if (_students.isNotEmpty) ...[
                          _buildRaportStatsRow(avgFinal),
                          const SizedBox(height: 12),
                          ModernSectionHeader(
                            title: _viewingFinalized
                                ? 'Nilai Raport Final'
                                : 'Hasil Perhitungan Nilai',
                            subtitle: _viewingFinalized
                                ? 'Tersimpan di Leger Semester $_semester'
                                : 'Ketuk nilai siswa untuk menyesuaikan manual',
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
                          const SizedBox(height: 8),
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
                          ...filtered.map(_buildStudentRaportCard),
                        ],
                      ],
                    ),
                  ),
                  if (_students.isNotEmpty && !_viewingFinalized && !_allFinalized)
                    _buildBottomActionBar(),
                ],
              ),
            ),
    );
  }

  Widget _buildSelectorCard() {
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
          AuroraPickerField<Map<String, dynamic>>(
            label: 'Mata Pelajaran',
            valueText: _selectedMapel?['nama_mapel']?.toString(),
            placeholder: 'Pilih Mata Pelajaran',
            prefixIcon: Icons.menu_book_rounded,
            accentColor: AppTheme.primary,
            currentValue: _selectedMapel,
            modalTitle: 'Pilih Mata Pelajaran',
            modalSubtitle: 'Ketuk mata pelajaran untuk penilaian raport',
            options: _mapelList
                .map(
                  (m) => AuroraPickerOption<Map<String, dynamic>>(
                    value: m,
                    label: m['nama_mapel']?.toString() ?? '-',
                    icon: Icons.menu_book_rounded,
                    accentColor: AppTheme.primary,
                  ),
                )
                .toList(),
            onSelected: _loadRombel,
          ),
          if (_selectedMapel != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Sertakan rombel se-tingkat guru lain',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ),
                Switch(
                  value: _includeCrossTeacher,
                  onChanged: (v) {
                    setState(() => _includeCrossTeacher = v);
                    _loadRombel(_selectedMapel!);
                  },
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Pilih Rombel (bisa lebih dari 1 untuk katrol lintas kelas):',
              style: TextStyle(fontSize: 11, color: AppTheme.muted),
            ),
            const SizedBox(height: 7),
            if (_loadingRombel)
              const LinearProgressIndicator(minHeight: 3)
            else
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: _rombelList.map((r) {
                  final key = _rombelKey(r);
                  final selected =
                      _selectedRombels.any((sr) => _rombelKey(sr) == key);
                  final isOwn = r['is_own'] != false;
                  return FilterChip(
                    selected: selected,
                    onSelected: (_) => _toggleRombel(r),
                    selectedColor: AppTheme.primary.withValues(alpha: 0.14),
                    checkmarkColor: AppTheme.primary,
                    label: Text(
                      isOwn
                          ? '${r['nama_rombel']}'
                          : '${r['nama_rombel']} (${r['guru_nama'] ?? ''})',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? AppTheme.primary : AppTheme.ink,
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

  Widget _buildFinalizedBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.lock_rounded, color: Color(0xFFD97706), size: 18),
              SizedBox(width: 8),
              Text(
                'Nilai Sudah Difinalisasi',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: Color(0xFF92400E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Rombel terpilih sudah difinalisasi untuk semester ini.',
            style: TextStyle(fontSize: 11.5, color: Color(0xFF92400E)),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _loadFinalized,
                  icon: const Icon(Icons.visibility_rounded, size: 16),
                  label: const Text('Lihat Nilai Final', style: TextStyle(fontSize: 11.5)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.accentAmber,
                  ),
                  onPressed: _ajukanBukaFinalisasi,
                  icon: const Icon(Icons.lock_open_rounded, size: 16),
                  label: const Text('Ajukan Buka', style: TextStyle(fontSize: 11.5)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDraftBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Row(
        children: [
          const Icon(Icons.save_as_rounded, size: 16, color: Color(0xFF1D4ED8)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Draft dimuat (${_draftUpdatedAt ?? ''}${_draftSavedBy != null ? ' · $_draftSavedBy' : ''})',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1E3A8A),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBobotKonversiCard() {
    final totalValid = _totalPct == 100;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
        boxShadow: AppTheme.softShadow(AppTheme.primary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ModernSectionHeader(
            title: 'Konfigurasi Bobot & Konversi Nilai',
            subtitle: 'Sesuaikan persentase tiap komponen penilaian',
            accentColor: AppTheme.primary,
          ),
          const SizedBox(height: 12),
          if (_jenisAsesmenOptions.isNotEmpty) ...[
            const Text(
              'Sumber Nilai Asesmen Sekolah:',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _jenisAsesmenOptions.map((j) {
                final active = _selectedJenis.contains(j);
                return FilterChip(
                  selected: active,
                  label: Text(j, style: const TextStyle(fontSize: 11)),
                  onSelected: (v) {
                    setState(() {
                      if (v) {
                        _selectedJenis.add(j);
                      } else {
                        _selectedJenis.remove(j);
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: _PctField(
                  controller: _pctProsesCtrl,
                  label: 'Proses (%)',
                  onChanged: () => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _PctField(
                  controller: _pctAsesmenCtrl,
                  label: 'Asesmen (%)',
                  onChanged: () => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _PctField(
                  controller: _pctKehadiranCtrl,
                  label: 'Presensi (%)',
                  onChanged: () => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: totalValid
                  ? const Color(0xFFECFDF5)
                  : const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: totalValid
                    ? const Color(0xFFA7F3D0)
                    : const Color(0xFFFECACA),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  totalValid
                      ? Icons.check_circle_rounded
                      : Icons.warning_rounded,
                  size: 15,
                  color: totalValid
                      ? const Color(0xFF059669)
                      : const Color(0xFFDC2626),
                ),
                const SizedBox(width: 7),
                Text(
                  'Total Bobot: $_totalPct% ${totalValid ? '(Valid)' : '(Harus 100%)'}',
                  style: TextStyle(
                    fontSize: 11.2,
                    fontWeight: FontWeight.w700,
                    color: totalValid
                        ? const Color(0xFF065F46)
                        : const Color(0xFF991B1B),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F3FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFDDD6FE)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.auto_fix_high_rounded,
                      size: 16,
                      color: AppTheme.indigo,
                    ),
                    const SizedBox(width: 7),
                    const Expanded(
                      child: Text(
                        'Konversi Rentang Nilai (Katrol)',
                        style: TextStyle(
                          fontSize: 11.8,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.indigo,
                        ),
                      ),
                    ),
                    Switch(
                      value: _useKonversi,
                      onChanged: (v) {
                        setState(() => _useKonversi = v);
                        _reapplyKonversiLocally();
                      },
                    ),
                  ],
                ),
                if (_useKonversi) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _minKonvCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => _reapplyKonversiLocally(),
                          decoration: const InputDecoration(
                            labelText: 'Nilai Min Target',
                            isDense: true,
                          ),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _maxKonvCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => _reapplyKonversiLocally(),
                          decoration: const InputDecoration(
                            labelText: 'Nilai Max Target',
                            isDense: true,
                          ),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_students.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Rentang asli ${formatStatNilai(_actualMin)}–${formatStatNilai(_actualMax)} dikonversi ke ${_minKonvCtrl.text}–${_maxKonvCtrl.text}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppTheme.indigo,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: AppTheme.heroGradient,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _calculating ? null : _calculate,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 11.5),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.calculate_rounded,
                        size: 17,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        _calculating
                            ? 'Menghitung...'
                            : 'Hitung Nilai Raport',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRaportStatsRow(double avgFinal) {
    final avgRaw = _students.isEmpty
        ? 0.0
        : _students
                .map((s) => double.tryParse('${s['raw_score'] ?? 0}') ?? 0)
                .reduce((a, b) => a + b) /
            _students.length;

    return GridView.count(
      crossAxisCount: _viewingFinalized ? 2 : 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: _viewingFinalized ? 2.2 : 1.55,
      children: [
        StatSummaryTile(
          label: 'Total Siswa',
          value: '${_students.length}',
          icon: Icons.groups_rounded,
          color: AppTheme.primary,
        ),
        if (!_viewingFinalized)
          StatSummaryTile(
            label: 'Rata Mentah',
            value: avgRaw.toStringAsFixed(1),
            icon: Icons.functions_rounded,
            color: AppTheme.secondary,
          ),
        StatSummaryTile(
          label: _viewingFinalized ? 'Rata Final' : 'Rata Akhir',
          value: avgFinal.toStringAsFixed(1),
          icon: Icons.star_rounded,
          color: AppTheme.indigo,
        ),
      ],
    );
  }

  Widget _buildStudentRaportCard(Map<String, dynamic> st) {
    final sid = (st['siswa_id'] ?? st['id']).toString();
    final finalVal = _effectiveFinalScore(st);
    final isOverride = _useKonvOverrideActive(sid);
    final rombelName = st['rombel_name']?.toString() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isOverride
              ? AppTheme.accentAmber.withValues(alpha: 0.45)
              : AppTheme.cardBorder,
        ),
        boxShadow: AppTheme.softShadow(AppTheme.indigo),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF0F2942), Color(0xFF1E3A8A)],
              ),
            ),
            child: Row(
              children: [
                PenilaianStudentAvatar(
                  fotoExists: st['foto_exists'] == true,
                  fotoPath: st['foto_path']?.toString() ?? '',
                  initials: st['initials']?.toString() ?? 'S',
                  size: 36,
                  backgroundColor: AppTheme.primary.withValues(alpha: 0.1),
                  textColor: AppTheme.primary,
                  borderColor: AppTheme.primary.withValues(alpha: 0.25),
                  onTap: () => showStudentPhotoPreview(context, st),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        st['nama']?.toString() ?? '-',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'NISN ${st['nisn'] ?? '-'}${rombelName.isNotEmpty ? ' · $rombelName' : ''}',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: () => _editStudentScore(st),
                  borderRadius: BorderRadius.circular(11),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isOverride
                          ? AppTheme.accentAmber
                          : Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          _viewingFinalized
                              ? formatStatNilai(finalVal)
                              : '${finalVal.round()}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          _viewingFinalized
                              ? 'Final'
                              : (isOverride ? 'Manual' : 'Akhir'),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 8.8,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!_viewingFinalized)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Row(
                children: [
                  Expanded(
                    child: _ComponentChip(
                      label: 'Proses ($_pctProses%)',
                      value: formatStatNilai(st['avg_proses']),
                      color: AppTheme.emerald,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _ComponentChip(
                      label: 'Asesmen ($_pctAsesmen%)',
                      value: formatStatNilai(st['avg_asesmen']),
                      color: AppTheme.indigo,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _ComponentChip(
                      label: 'Hadir ($_pctKehadiran%)',
                      value: '${formatStatNilai(st['kehadiran_pct'])}%',
                      color: AppTheme.secondary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _ComponentChip(
                      label: 'Mentah',
                      value: formatStatNilai(st['raw_score']),
                      color: AppTheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          Container(
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              border: Border(top: BorderSide(color: AppTheme.cardBorder)),
            ),
            child: InkWell(
              onTap: () => showNilaiSebelumnyaModal(
                context: context,
                ref: ref,
                student: st,
                mapelName: _selectedMapel?['nama_mapel']?.toString() ?? '',
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.history_rounded,
                      size: 14.5,
                      color: AppTheme.indigo,
                    ),
                    SizedBox(width: 5),
                    Text(
                      'Nilai Semester Sebelumnya',
                      style: TextStyle(
                        fontSize: 10.8,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.indigo,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActionBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppTheme.cardBorder)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _savingDraft ? null : _saveDraft,
                    icon: const Icon(Icons.save_as_rounded, size: 16),
                    label: Text(
                      _savingDraft ? 'Menyimpan...' : 'Simpan Draft',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _canFinalize
                          ? AppTheme.emerald
                          : AppTheme.muted,
                    ),
                    onPressed: (_finalizing || !_canFinalize)
                        ? null
                        : _finalisasi,
                    icon: const Icon(Icons.verified_rounded, size: 16),
                    label: Text(
                      _finalizing ? 'Proses...' : 'Finalisasi',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
            if (!_lockActive && !_anyFinalized)
              const Padding(
                padding: EdgeInsets.only(top: 5),
                child: Text(
                  'Kunci finalisasi admin belum aktif — Anda tetap bisa simpan draft.',
                  style: TextStyle(fontSize: 10, color: AppTheme.muted),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PctField extends StatelessWidget {
  const _PctField({
    required this.controller,
    required this.label,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      onChanged: (_) => onChanged(),
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      ),
      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
    );
  }
}

class _ComponentChip extends StatelessWidget {
  const _ComponentChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            style: const TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.muted,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
