import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/sismik_repository.dart';
import '../../../core/utils/app_clock.dart';

Color _parseThemeColor(String? hex, {Color fallback = AppTheme.indigo}) {
  if (hex == null || hex.trim().isEmpty) return fallback;
  var cleaned = hex.trim().replaceFirst('#', '');
  if (cleaned.length == 6) cleaned = 'FF$cleaned';
  final parsed = int.tryParse(cleaned, radix: 16);
  return parsed != null ? Color(parsed) : fallback;
}

class SiswaFormulirListScreen extends ConsumerStatefulWidget {
  const SiswaFormulirListScreen({super.key});

  @override
  ConsumerState<SiswaFormulirListScreen> createState() =>
      _SiswaFormulirListScreenState();
}

class _SiswaFormulirListScreenState
    extends ConsumerState<SiswaFormulirListScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref.read(sismikRepositoryProvider).fetchSiswaSection(
          '/siswa/formulir',
          'sismik:siswa:formulir',
        );
  }

  Future<void> _openFill(Map<String, dynamic> f, {bool isEdit = false}) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _SiswaFormulirFillScreen(
          slug: f['slug']?.toString() ?? '',
          title: f['judul']?.toString() ?? 'Formulir',
          isEdit: isEdit,
        ),
      ),
    );
    if (mounted) setState(_load);
  }

  Future<void> _openRiwayat(Map<String, dynamic> f) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _SiswaFormulirRiwayatScreen(
          slug: f['slug']?.toString() ?? '',
          title: f['judul']?.toString() ?? 'Riwayat Formulir',
        ),
      ),
    );
    if (mounted) setState(_load);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Formulir Dinamis',
        subtitle: 'Kuesioner, Survei & Refleksi Siswa',
        gradient: AppTheme.sismikGradient,
        actions: [
          AuroraGlassIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Muat Ulang',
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
                  title: 'Gagal Memuat Formulir',
                  subtitle: '${snapshot.error}',
                  color: const Color(0xFFDC2626),
                ),
              );
            }

            final result = snapshot.data!;
            final list = (result.data['formulirs'] as List? ?? const [])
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
                  if (list.isEmpty)
                    const EmptyModernState(
                      icon: Icons.assignment_outlined,
                      title: 'Belum Ada Formulir Aktif',
                      subtitle:
                          'Formulir atau kuesioner yang ditujukan untuk Anda atau rombel Anda akan tampil di sini.',
                      color: AppTheme.indigo,
                    )
                  else
                    ...list.map((f) {
                      final judul = f['judul']?.toString() ?? 'Formulir';
                      final deskripsi = f['deskripsi']?.toString() ?? '';
                      final themeColor =
                          _parseThemeColor(f['warna_tema']?.toString());
                      final sudah = f['sudah_diisi'] == true;
                      final ditutup = f['sudah_ditutup'] == true;
                      final modeIsian =
                          f['mode_isian']?.toString() ?? 'sekali';
                      final jumlahRespon =
                          (f['jumlah_respon'] as num?)?.toInt() ?? 0;
                      final infoEdit =
                          (f['info_edit'] as Map<String, dynamic>?) ?? const {};
                      final bisaEdit = infoEdit['bisa'] == true;

                      final statusBadge = ditutup
                          ? ('Ditutup', const Color(0xFFDC2626))
                          : (sudah
                              ? ('Sudah Diisi', AppTheme.emerald)
                              : (modeIsian == 'berulang' && jumlahRespon > 0
                                  ? ('Terisi ${jumlahRespon}x', AppTheme.primary)
                                  : ('Belum Diisi', AppTheme.accentAmber)));

                      return Container(
                        margin: const EdgeInsets.only(bottom: 11),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: themeColor.withValues(alpha: 0.22),
                          ),
                          boxShadow: AppTheme.softShadow(themeColor),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(height: 5, color: themeColor),
                            Padding(
                              padding: const EdgeInsets.all(13),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(9),
                                        decoration: BoxDecoration(
                                          color: themeColor.withValues(
                                            alpha: 0.12,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(11),
                                        ),
                                        child: Icon(
                                          sudah
                                              ? Icons.assignment_turned_in_rounded
                                              : Icons.assignment_rounded,
                                          size: 20,
                                          color: themeColor,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              judul,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13.5,
                                                color: AppTheme.ink,
                                              ),
                                            ),
                                            if (deskripsi.isNotEmpty)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 3,
                                                ),
                                                child: Text(
                                                  deskripsi,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 11.2,
                                                    color: AppTheme.muted,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      _FormPill(
                                        label: statusBadge.$1,
                                        color: statusBadge.$2,
                                      ),
                                      _FormPill(
                                        label: switch (modeIsian) {
                                          'berulang' => 'Boleh Isi Berulang',
                                          'edit' => 'Boleh Edit Jawaban',
                                          _ => 'Sekali Pengisian',
                                        },
                                        color: AppTheme.muted,
                                      ),
                                      if (jumlahRespon > 0)
                                        _FormPill(
                                          label: '$jumlahRespon Respon',
                                          color: AppTheme.primary,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 11),
                                  Row(
                                    children: [
                                      if (!ditutup &&
                                          (!sudah || modeIsian == 'berulang'))
                                        Expanded(
                                          child: FilledButton.icon(
                                            style: FilledButton.styleFrom(
                                              backgroundColor: themeColor,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                vertical: 10,
                                              ),
                                            ),
                                            onPressed: () => _openFill(f),
                                            icon: const Icon(
                                              Icons.edit_document,
                                              size: 16,
                                            ),
                                            label: Text(
                                              modeIsian == 'berulang' &&
                                                      jumlahRespon > 0
                                                  ? 'Isi Lagi'
                                                  : 'Isi Formulir',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      if (bisaEdit) ...[
                                        if (!ditutup &&
                                            (!sudah || modeIsian == 'berulang'))
                                          const SizedBox(width: 8),
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: () =>
                                                _openFill(f, isEdit: true),
                                            icon: const Icon(
                                              Icons.edit_rounded,
                                              size: 16,
                                            ),
                                            label: const Text(
                                              'Edit Jawaban',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                      if (jumlahRespon > 0) ...[
                                        const SizedBox(width: 8),
                                        OutlinedButton.icon(
                                          onPressed: () => _openRiwayat(f),
                                          icon: const Icon(
                                            Icons.history_rounded,
                                            size: 16,
                                          ),
                                          label: const Text(
                                            'Riwayat',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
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

class _FormPill extends StatelessWidget {
  const _FormPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _FormulirUnit {
  const _FormulirUnit.single(this.single)
      : isGrid = false,
        gridOpsi = const [],
        gridRows = const [];

  const _FormulirUnit.grid(this.gridOpsi, this.gridRows)
      : isGrid = true,
        single = null;

  final bool isGrid;
  final Map<String, dynamic>? single;
  final List<String> gridOpsi;
  final List<Map<String, dynamic>> gridRows;
}

class _PickedFileData {
  const _PickedFileData({
    required this.bytes,
    required this.filename,
  });

  final Uint8List bytes;
  final String filename;
}

class _SiswaFormulirFillScreen extends ConsumerStatefulWidget {
  const _SiswaFormulirFillScreen({
    required this.slug,
    required this.title,
    this.isEdit = false,
  });

  final String slug;
  final String title;
  final bool isEdit;

  @override
  ConsumerState<_SiswaFormulirFillScreen> createState() =>
      _SiswaFormulirFillScreenState();
}

class _SiswaFormulirFillScreenState
    extends ConsumerState<_SiswaFormulirFillScreen> {
  bool _loading = true;
  bool _submitting = false;
  bool _submitted = false;
  String? _loadError;
  String? _successMessage;

  Map<String, dynamic> _formulir = const {};
  Map<String, dynamic> _responden = const {};
  Map<String, dynamic> _infoEdit = const {};
  bool _isEditMode = false;
  bool _sudahDiisi = false;
  bool _sudahDitutup = false;

  List<Map<String, dynamic>> _allQuestions = [];
  List<Map<String, dynamic>> _halaman = [];
  final List<int> _pageHistory = [];
  final Set<int> _visitedPages = {};

  final Map<String, TextEditingController> _textControllers = {};
  final Map<String, dynamic> _answers = {};
  final Map<String, _PickedFileData> _pickedFiles = {};
  final Map<String, String> _existingFiles = {};

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  @override
  void dispose() {
    for (final c in _textControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final resp = await ref
          .read(sismikRepositoryProvider)
          .fetchFormulirDetail(widget.slug, edit: widget.isEdit);
      if (!mounted) return;

      final f = (resp['formulir'] as Map<String, dynamic>?) ?? const {};
      final qs = (f['pertanyaan'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final pages = (f['halaman'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final isiAwal = (resp['isi_awal'] is Map)
          ? Map<String, dynamic>.from(resp['isi_awal'] as Map)
          : <String, dynamic>{};

      for (final c in _textControllers.values) {
        c.dispose();
      }
      _textControllers.clear();
      _answers.clear();
      _pickedFiles.clear();
      _existingFiles.clear();

      for (final q in qs) {
        final key = 'q_${q['id']}';
        final tipe = q['tipe']?.toString() ?? '';
        final oldVal = isiAwal[key];

        if (tipe == 'upload_file') {
          if (oldVal is String && oldVal.isNotEmpty) {
            _existingFiles[key] = oldVal;
          }
          continue;
        }

        if (tipe == 'checkbox' ||
            tipe == 'kotak_centang' ||
            tipe == 'kotak_centang_mapel') {
          _answers[key] = (oldVal is List)
              ? oldVal.map((e) => e.toString()).toList()
              : <String>[];
          continue;
        }

        if (tipe == 'rating' || tipe == 'skala_linear') {
          _answers[key] = int.tryParse('${oldVal ?? 0}') ?? 0;
          continue;
        }

        if (tipe == 'multiple_choice' ||
            tipe == 'pilihan_ganda' ||
            tipe == 'dropdown' ||
            tipe == 'dropdown_mapel' ||
            tipe == 'date' ||
            tipe == 'tanggal' ||
            tipe == 'waktu') {
          _answers[key] = oldVal?.toString() ?? '';
          continue;
        }

        _textControllers[key] =
            TextEditingController(text: oldVal?.toString() ?? '');
      }

      _pageHistory.clear();
      _visitedPages.clear();
      if (pages.isNotEmpty) {
        final firstId = (pages.first['id'] as num?)?.toInt();
        if (firstId != null) {
          _pageHistory.add(firstId);
          _visitedPages.add(firstId);
        }
      }

      setState(() {
        _formulir = f;
        _responden = (resp['responden'] as Map<String, dynamic>?) ?? const {};
        _infoEdit = (resp['info_edit'] as Map<String, dynamic>?) ?? const {};
        _isEditMode = resp['is_edit'] == true;
        _sudahDiisi = resp['sudah_diisi'] == true && !_isEditMode;
        _sudahDitutup = resp['sudah_ditutup'] == true && !_isEditMode;
        _allQuestions = qs;
        _halaman = pages;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString();
        _loading = false;
      });
    }
  }

  List<_FormulirUnit> _groupUnits(List<Map<String, dynamic>> qs) {
    final result = <_FormulirUnit>[];
    List<String>? bufferOpsi;
    var buffer = <Map<String, dynamic>>[];

    bool sameOpsi(List<String> a, List<String> b) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (a[i] != b[i]) return false;
      }
      return true;
    }

    void flush() {
      if (buffer.length >= 2 && bufferOpsi != null) {
        result.add(_FormulirUnit.grid(bufferOpsi!, List.of(buffer)));
      } else if (buffer.length == 1) {
        result.add(_FormulirUnit.single(buffer.first));
      }
      buffer = [];
      bufferOpsi = null;
    }

    for (final p in qs) {
      final tipe = p['tipe']?.toString() ?? '';
      final rawOpsi = (p['opsi'] as List? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList();
      final opsi = (tipe == 'dropdown' && rawOpsi.isNotEmpty) ? rawOpsi : null;
      if (opsi != null && bufferOpsi != null && sameOpsi(opsi, bufferOpsi!)) {
        buffer.add(p);
      } else {
        flush();
        if (opsi != null) {
          buffer = [p];
          bufferOpsi = opsi;
        } else {
          result.add(_FormulirUnit.single(p));
        }
      }
    }
    flush();
    return result;
  }

  dynamic _valueForQuestion(Map<String, dynamic> q) {
    final key = 'q_${q['id']}';
    if (_textControllers.containsKey(key)) {
      return _textControllers[key]!.text.trim();
    }
    return _answers[key];
  }

  String? _validateQuestions(List<Map<String, dynamic>> qs) {
    for (final q in qs) {
      if (q['wajib'] != true) continue;
      final key = 'q_${q['id']}';
      final tipe = q['tipe']?.toString() ?? '';
      final title = q['pertanyaan']?.toString() ?? 'Pertanyaan';

      if (tipe == 'upload_file') {
        final hasExisting =
            _isEditMode && (_existingFiles[key]?.isNotEmpty ?? false);
        if (!_pickedFiles.containsKey(key) && !hasExisting) {
          return 'Wajib mengunggah file untuk: "$title"';
        }
        continue;
      }
      if (tipe == 'checkbox' ||
          tipe == 'kotak_centang' ||
          tipe == 'kotak_centang_mapel') {
        final list = (_answers[key] as List?) ?? const [];
        if (list.isEmpty) {
          return 'Pilih minimal satu opsi untuk: "$title"';
        }
        continue;
      }
      if (tipe == 'rating' || tipe == 'skala_linear') {
        final val = (_answers[key] as int?) ?? 0;
        if (val < 1) {
          return 'Beri rating bintang untuk: "$title"';
        }
        continue;
      }

      final val = _valueForQuestion(q)?.toString().trim() ?? '';
      if (val.isEmpty) {
        return 'Pertanyaan wajib diisi: "$title"';
      }
      if (tipe == 'email' && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(val)) {
        return 'Format email tidak valid pada: "$title"';
      }
      if (tipe == 'number' && num.tryParse(val) == null) {
        return 'Harus berupa angka pada: "$title"';
      }
    }
    return null;
  }

  int? _resolveNextPageId(Map<String, dynamic> page) {
    final nav = (page['navigasi'] as Map<String, dynamic>?) ?? const {};
    final kondisi = (nav['kondisi'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    for (final rule in kondisi) {
      final pId = rule['pertanyaan_id']?.toString() ?? '';
      final targetAns = rule['jika_jawaban']?.toString() ?? '';
      final qKey = 'q_$pId';
      final current = _textControllers.containsKey(qKey)
          ? _textControllers[qKey]!.text.trim()
          : _answers[qKey];
      final matched = (current is List)
          ? current.map((e) => e.toString()).contains(targetAns)
          : current?.toString() == targetAns;
      if (matched) {
        final ke = int.tryParse('${rule['ke_halaman'] ?? ''}');
        return ke;
      }
    }

    final defNext = int.tryParse('${nav['default_next'] ?? ''}');
    return defNext;
  }

  Future<void> _submitAll() async {
    setState(() => _submitting = true);
    try {
      final payload = <String, dynamic>{};
      for (final q in _allQuestions) {
        final key = 'q_${q['id']}';
        final tipe = q['tipe']?.toString() ?? '';
        if (tipe == 'upload_file') continue;
        if (_textControllers.containsKey(key)) {
          payload[key] = _textControllers[key]!.text;
        } else {
          final v = _answers[key];
          if (v is List && v.isEmpty) continue;
          if (v is String && v.isEmpty) continue;
          if (tipe == 'rating' || tipe == 'skala_linear') {
            if ((v as int? ?? 0) > 0) payload[key] = v;
            continue;
          }
          payload[key] = v;
        }
      }
      if (_visitedPages.isNotEmpty) {
        payload['halaman_dikunjungi'] = _visitedPages.toList();
      }

      if (_pickedFiles.isNotEmpty || _isEditMode) {
        final res = await ref.read(sismikRepositoryProvider).submitFormulirOnline(
              slug: widget.slug,
              answers: payload,
              files: _pickedFiles.map(
                (k, v) => MapEntry(k, (bytes: v.bytes, filename: v.filename)),
              ),
              isEdit: _isEditMode,
            );
        if (!mounted) return;
        setState(() {
          _submitted = true;
          _successMessage =
              res['message']?.toString() ?? 'Respons formulir berhasil dikirim.';
          _submitting = false;
        });
      } else {
        final res = await ref.read(sismikRepositoryProvider).submitFormulir(
              slug: widget.slug,
              answers: payload,
            );
        if (!mounted) return;
        setState(() {
          _submitted = true;
          _successMessage = res.syncedImmediately
              ? (_formulir['konfirmasi_pesan']?.toString() ??
                  'Terima kasih, respons Anda berhasil dikirim.')
              : 'Mode offline: respons formulir disimpan ke antrean sync otomatis.';
          _submitting = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengirim: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  Future<void> _onNextOrSubmit(List<Map<String, dynamic>> currentQuestions,
      Map<String, dynamic>? currentPage) async {
    final err = _validateQuestions(currentQuestions);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
      return;
    }

    if (currentPage == null) {
      await _submitAll();
      return;
    }

    final nextId = _resolveNextPageId(currentPage);
    if (nextId == null) {
      await _submitAll();
      return;
    }

    final exists = _halaman.any((h) => (h['id'] as num?)?.toInt() == nextId);
    if (!exists) {
      await _submitAll();
      return;
    }

    setState(() {
      _pageHistory.add(nextId);
      _visitedPages.add(nextId);
    });
  }

  Future<void> _pickUploadFile(String key) async {
    final picker = ImagePicker();
    final xfile = await picker.pickImage(source: ImageSource.gallery);
    if (xfile == null) return;
    final bytes = await xfile.readAsBytes();
    if (!mounted) return;
    setState(() {
      _pickedFiles[key] = _PickedFileData(bytes: bytes, filename: xfile.name);
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeColor = _parseThemeColor(_formulir['warna_tema']?.toString());
    final tampilNomor = _formulir['tampilkan_nomor'] == true;
    final berhalaman = _halaman.isNotEmpty;

    Map<String, dynamic>? activePage;
    List<Map<String, dynamic>> activeQuestions = _allQuestions;
    int activeIdx = 0;

    if (berhalaman && _pageHistory.isNotEmpty) {
      final activeId = _pageHistory.last;
      activeIdx = _halaman.indexWhere((h) => (h['id'] as num?)?.toInt() == activeId);
      if (activeIdx < 0) activeIdx = 0;
      activePage = _halaman[activeIdx];
      activeQuestions = _allQuestions
          .where((q) => (q['halaman_id'] as num?)?.toInt() == activeId)
          .toList();
    }

    final units = _groupUnits(activeQuestions);
    final isLastStatic = activePage != null
        ? ((activePage['navigasi']?['kondisi'] as List?)?.isEmpty ?? true) &&
            (activePage['navigasi']?['default_next'] == null)
        : true;

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: widget.title,
        subtitle: _isEditMode ? 'Mode Edit Jawaban' : null,
        gradient: AppTheme.sismikGradient,
      ),
      body: ResponsiveBodyFrame(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: EmptyModernState(
                      icon: Icons.error_outline_rounded,
                      title: 'Gagal Membuka Formulir',
                      subtitle: _loadError!,
                      color: const Color(0xFFDC2626),
                    ),
                  )
                : _submitted
                    ? _buildThankYou(themeColor)
                    : _sudahDiisi
                        ? _buildAlreadyFilled(themeColor)
                        : _sudahDitutup
                            ? _buildClosed(themeColor)
                            : ListView(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  14,
                                  14,
                                  32,
                                ),
                                children: [
                                  // Header Card
                                  Container(
                                    margin: const EdgeInsets.only(bottom: 12),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(16),
                                      boxShadow:
                                          AppTheme.softShadow(themeColor),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Container(
                                          height: 7,
                                          color: themeColor,
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.all(15),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                _formulir['judul']
                                                        ?.toString() ??
                                                    widget.title,
                                                style: const TextStyle(
                                                  fontSize: 16.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppTheme.ink,
                                                ),
                                              ),
                                              if ((_formulir['deskripsi']
                                                          ?.toString() ??
                                                      '')
                                                  .isNotEmpty) ...[
                                                const SizedBox(height: 5),
                                                Text(
                                                  _formulir['deskripsi']
                                                      .toString(),
                                                  style: const TextStyle(
                                                    fontSize: 12.2,
                                                    color: AppTheme.muted,
                                                    height: 1.45,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Identity Banner
                                  Container(
                                    margin: const EdgeInsets.only(bottom: 12),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border(
                                        left: BorderSide(
                                          color: themeColor,
                                          width: 4,
                                        ),
                                      ),
                                      boxShadow: AppTheme.softShadow(),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.account_circle_rounded,
                                          size: 20,
                                          color: themeColor,
                                        ),
                                        const SizedBox(width: 9),
                                        Expanded(
                                          child: Text(
                                            'Mengisi sebagai: ${_responden['nama'] ?? '-'} (${_responden['identitas_value'] ?? '-'})',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.ink,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (_isEditMode)
                                    Container(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      padding: const EdgeInsets.all(11),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEFF6FF),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: const Color(0xFFBFDBFE),
                                        ),
                                      ),
                                      child: Text(
                                        'Mode Edit Jawaban${_infoEdit['sisa'] != null ? ' · Sisa edit: ${_infoEdit['sisa']}x' : ''}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF1E40AF),
                                        ),
                                      ),
                                    ),
                                  if (berhalaman && activePage != null) ...[
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Text(
                                        'Halaman ${activeIdx + 1} dari ${_halaman.length}',
                                        style: const TextStyle(
                                          fontSize: 11.2,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.muted,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      padding: const EdgeInsets.all(13),
                                      decoration: BoxDecoration(
                                        color: themeColor.withValues(
                                          alpha: 0.06,
                                        ),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border(
                                          left: BorderSide(
                                            color: themeColor,
                                            width: 4,
                                          ),
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            activePage['judul']?.toString() ??
                                                'Bagian ${activeIdx + 1}',
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w800,
                                              color: AppTheme.ink,
                                            ),
                                          ),
                                          if ((activePage['deskripsi']
                                                      ?.toString() ??
                                                  '')
                                              .isNotEmpty) ...[
                                            const SizedBox(height: 3),
                                            Text(
                                              activePage['deskripsi']
                                                  .toString(),
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                color: AppTheme.muted,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                  ..._buildUnitsWidgets(
                                    units,
                                    themeColor,
                                    tampilNomor,
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      if (berhalaman &&
                                          _pageHistory.length > 1) ...[
                                        OutlinedButton.icon(
                                          onPressed: () {
                                            setState(() {
                                              if (_pageHistory.length > 1) {
                                                _pageHistory.removeLast();
                                              }
                                            });
                                          },
                                          icon: const Icon(
                                            Icons.arrow_back_rounded,
                                            size: 16,
                                          ),
                                          label: const Text('Sebelumnya'),
                                        ),
                                        const SizedBox(width: 10),
                                      ],
                                      Expanded(
                                        child: FilledButton.icon(
                                          style: FilledButton.styleFrom(
                                            backgroundColor: themeColor,
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 13,
                                            ),
                                          ),
                                          onPressed: _submitting
                                              ? null
                                              : () => _onNextOrSubmit(
                                                    activeQuestions,
                                                    activePage,
                                                  ),
                                          icon: Icon(
                                            isLastStatic
                                                ? Icons.send_rounded
                                                : Icons.arrow_forward_rounded,
                                            size: 17,
                                          ),
                                          label: Text(
                                            _submitting
                                                ? 'Mengirim...'
                                                : (isLastStatic
                                                    ? (_isEditMode
                                                        ? 'Simpan Perubahan'
                                                        : 'Kirim Respons')
                                                    : 'Lanjut'),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
      ),
    );
  }

  List<Widget> _buildUnitsWidgets(
    List<_FormulirUnit> units,
    Color themeColor,
    bool tampilNomor,
  ) {
    var nomor = 0;
    final widgets = <Widget>[];
    for (final unit in units) {
      if (unit.isGrid) {
        final startNum = nomor;
        nomor += unit.gridRows.length;
        widgets.add(
          _buildGridCard(
            unit.gridOpsi,
            unit.gridRows,
            themeColor,
            tampilNomor,
            startNum,
          ),
        );
      } else if (unit.single != null) {
        nomor += 1;
        widgets.add(
          _buildSingleCard(
            unit.single!,
            themeColor,
            tampilNomor ? nomor : null,
          ),
        );
      }
    }
    return widgets;
  }

  Widget _buildGridCard(
    List<String> opsi,
    List<Map<String, dynamic>> rows,
    Color themeColor,
    bool tampilNomor,
    int startNum,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: AppTheme.softShadow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 18),
            Builder(
              builder: (_) {
                final q = rows[i];
                final key = 'q_${q['id']}';
                final current = _answers[key]?.toString() ?? '';
                final wajib = q['wajib'] == true;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (tampilNomor)
                          Container(
                            margin: const EdgeInsets.only(right: 7),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: themeColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${startNum + i + 1}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: themeColor,
                              ),
                            ),
                          ),
                        Expanded(
                          child: Text(
                            '${q['pertanyaan'] ?? '-'}${wajib ? ' *' : ''}',
                            style: const TextStyle(
                              fontSize: 12.8,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: opsi.map((opt) {
                        final selected = current == opt;
                        return InkWell(
                          onTap: () => setState(() => _answers[key] = opt),
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? themeColor
                                  : themeColor.withValues(alpha: 0.07),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: selected
                                    ? themeColor
                                    : themeColor.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Text(
                              opt,
                              style: TextStyle(
                                fontSize: 11.2,
                                fontWeight: FontWeight.w700,
                                color: selected ? Colors.white : AppTheme.ink,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSingleCard(
    Map<String, dynamic> q,
    Color themeColor,
    int? nomor,
  ) {
    final key = 'q_${q['id']}';
    final tipe = q['tipe']?.toString() ?? 'short_text';
    final label = q['pertanyaan']?.toString() ?? 'Pertanyaan';
    final desc = q['deskripsi']?.toString() ?? '';
    final wajib = q['wajib'] == true;
    final opsi = (q['opsi'] as List? ?? const [])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (nomor != null)
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: themeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '$nomor',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: themeColor,
                    ),
                  ),
                ),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    text: label,
                    style: const TextStyle(
                      fontSize: 13.2,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                    children: [
                      if (wajib)
                        const TextSpan(
                          text: ' *',
                          style: TextStyle(
                            color: Color(0xFFEF4444),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (desc.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              desc,
              style: const TextStyle(fontSize: 11.5, color: AppTheme.muted),
            ),
          ],
          const SizedBox(height: 10),
          _buildQuestionInput(
            key: key,
            tipe: tipe,
            opsi: opsi,
            themeColor: themeColor,
            label: label,
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionInput({
    required String key,
    required String tipe,
    required List<String> opsi,
    required Color themeColor,
    required String label,
  }) {
    if (tipe == 'long_text' || tipe == 'teks_panjang') {
      return TextField(
        controller: _textControllers[key],
        maxLines: 4,
        decoration: const InputDecoration(
          hintText: 'Tulis jawaban lengkap di sini...',
        ),
      );
    }
    if (tipe == 'email') {
      return TextField(
        controller: _textControllers[key],
        keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(hintText: 'email@contoh.com'),
      );
    }
    if (tipe == 'number') {
      return TextField(
        controller: _textControllers[key],
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(hintText: 'Masukkan angka...'),
      );
    }
    if (tipe == 'date' || tipe == 'tanggal') {
      final val = _answers[key]?.toString() ?? '';
      return InkWell(
        onTap: () async {
          final init = DateTime.tryParse(val) ?? AppClock.now();
          final picked = await showDatePicker(
            context: context,
            initialDate: init,
            firstDate: DateTime(1990),
            lastDate: DateTime(2040),
          );
          if (picked == null || !mounted) return;
          setState(() {
            _answers[key] =
                '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
          });
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.cardBorder),
          ),
          child: Row(
            children: [
              Icon(Icons.calendar_today_rounded, size: 17, color: themeColor),
              const SizedBox(width: 9),
              Text(
                val.isEmpty ? 'Pilih tanggal...' : val,
                style: TextStyle(
                  fontSize: 13,
                  color: val.isEmpty ? AppTheme.muted : AppTheme.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (tipe == 'waktu') {
      final val = _answers[key]?.toString() ?? '';
      return InkWell(
        onTap: () async {
          final picked = await showTimePicker(
            context: context,
            initialTime: TimeOfDay.now(),
          );
          if (picked == null || !mounted) return;
          setState(() {
            _answers[key] =
                '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
          });
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.cardBorder),
          ),
          child: Row(
            children: [
              Icon(Icons.access_time_rounded, size: 17, color: themeColor),
              const SizedBox(width: 9),
              Text(
                val.isEmpty ? 'Pilih jam...' : val,
                style: TextStyle(
                  fontSize: 13,
                  color: val.isEmpty ? AppTheme.muted : AppTheme.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (tipe == 'multiple_choice' || tipe == 'pilihan_ganda') {
      final selected = _answers[key]?.toString() ?? '';
      return Column(
        children: opsi.map((opt) {
          final active = selected == opt;
          return InkWell(
            onTap: () => setState(() => _answers[key] = opt),
            borderRadius: BorderRadius.circular(11),
            child: Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: active ? themeColor.withValues(alpha: 0.08) : AppTheme.surface,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: active ? themeColor : AppTheme.cardBorder,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    active
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    size: 18,
                    color: active ? themeColor : AppTheme.muted,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      opt,
                      style: TextStyle(
                        fontSize: 12.8,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      );
    }
    if (tipe == 'checkbox' ||
        tipe == 'kotak_centang' ||
        tipe == 'kotak_centang_mapel') {
      final selectedList = (_answers[key] as List<String>?) ?? <String>[];
      return Column(
        children: opsi.map((opt) {
          final checked = selectedList.contains(opt);
          return InkWell(
            onTap: () {
              setState(() {
                final next = List<String>.from(selectedList);
                if (checked) {
                  next.remove(opt);
                } else {
                  next.add(opt);
                }
                _answers[key] = next;
              });
            },
            borderRadius: BorderRadius.circular(11),
            child: Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color:
                    checked ? themeColor.withValues(alpha: 0.08) : AppTheme.surface,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: checked ? themeColor : AppTheme.cardBorder,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    checked
                        ? Icons.check_box_rounded
                        : Icons.check_box_outline_blank_rounded,
                    size: 18,
                    color: checked ? themeColor : AppTheme.muted,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      opt,
                      style: TextStyle(
                        fontSize: 12.8,
                        fontWeight: checked ? FontWeight.w700 : FontWeight.w500,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      );
    }
    if (tipe == 'dropdown' || tipe == 'dropdown_mapel') {
      final val = _answers[key]?.toString() ?? '';
      return AuroraPickerField<String>(
        label: tipe == 'dropdown_mapel' ? 'Mata Pelajaran' : 'Pilihan',
        modalTitle: label,
        valueText: val,
        placeholder: tipe == 'dropdown_mapel'
            ? 'Pilih mata pelajaran...'
            : 'Ketuk untuk memilih...',
        prefixIcon: tipe == 'dropdown_mapel'
            ? Icons.menu_book_rounded
            : Icons.tune_rounded,
        accentColor: themeColor,
        currentValue: val.isEmpty ? null : val,
        options: opsi
            .map((opt) => AuroraPickerOption<String>(value: opt, label: opt))
            .toList(),
        onSelected: (chosen) => setState(() => _answers[key] = chosen),
      );
    }
    if (tipe == 'rating' || tipe == 'skala_linear') {
      final rating = (_answers[key] as int?) ?? 0;
      return Row(
        children: List.generate(5, (i) {
          final starVal = i + 1;
          final active = starVal <= rating;
          return IconButton(
            onPressed: () => setState(() => _answers[key] = starVal),
            icon: Icon(
              active ? Icons.star_rounded : Icons.star_border_rounded,
              size: 32,
              color: active ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1),
            ),
          );
        }),
      );
    }
    if (tipe == 'upload_file') {
      final picked = _pickedFiles[key];
      final existing = _existingFiles[key];
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.cardBorder),
        ),
        child: Column(
          children: [
            Icon(Icons.cloud_upload_outlined, size: 28, color: themeColor),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: () => _pickUploadFile(key),
              icon: const Icon(Icons.folder_open_rounded, size: 16),
              label: const Text('Pilih Gambar / Foto'),
            ),
            const SizedBox(height: 6),
            Text(
              picked != null
                  ? 'Dipilih: ${picked.filename} (${(picked.bytes.length / 1024).toStringAsFixed(0)} KB)'
                  : (existing != null
                      ? 'Berkas saat ini tersimpan di server (pilih baru untuk mengganti)'
                      : 'Belum ada file dipilih (Maks. 5MB)'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: AppTheme.muted),
            ),
          ],
        ),
      );
    }

    return TextField(
      controller: _textControllers[key],
      decoration: const InputDecoration(hintText: 'Jawaban singkat...'),
    );
  }

  Widget _buildAlreadyFilled(Color themeColor) {
    return const Padding(
      padding: EdgeInsets.all(20),
      child: EmptyModernState(
        icon: Icons.check_circle_rounded,
        title: 'Formulir Sudah Diisi',
        subtitle:
            'Anda sudah mengisi formulir ini sebelumnya. Terima kasih atas partisipasi Anda!',
        color: AppTheme.emerald,
      ),
    );
  }

  Widget _buildClosed(Color themeColor) {
    return const Padding(
      padding: EdgeInsets.all(20),
      child: EmptyModernState(
        icon: Icons.lock_outline_rounded,
        title: 'Formulir Ditutup',
        subtitle: 'Formulir ini sudah tidak menerima respons baru.',
        color: Color(0xFFDC2626),
      ),
    );
  }

  Widget _buildThankYou(Color themeColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: themeColor.withValues(alpha: 0.25)),
            boxShadow: AppTheme.softShadow(themeColor),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppTheme.emerald.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  size: 36,
                  color: AppTheme.emerald,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _isEditMode ? 'Perubahan Disimpan' : 'Terima Kasih!',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _successMessage ?? 'Respons formulir berhasil dikirim.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12.5, color: AppTheme.muted),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Kembali ke Daftar'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SiswaFormulirRiwayatScreen extends ConsumerStatefulWidget {
  const _SiswaFormulirRiwayatScreen({
    required this.slug,
    required this.title,
  });

  final String slug;
  final String title;

  @override
  ConsumerState<_SiswaFormulirRiwayatScreen> createState() =>
      _SiswaFormulirRiwayatScreenState();
}

class _SiswaFormulirRiwayatScreenState
    extends ConsumerState<_SiswaFormulirRiwayatScreen> {
  Future<Map<String, dynamic>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref
        .read(sismikRepositoryProvider)
        .fetchFormulirRiwayat(widget.slug);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Riwayat Pengisian',
        subtitle: widget.title,
        gradient: AppTheme.sismikGradient,
      ),
      body: ResponsiveBodyFrame(
        child: FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: EmptyModernState(
                  icon: Icons.error_outline_rounded,
                  title: 'Gagal Memuat Riwayat',
                  subtitle: '${snap.error}',
                  color: const Color(0xFFDC2626),
                ),
              );
            }

            final data = snap.data ?? const {};
            final riwayat = (data['riwayat'] as List? ?? const [])
                .whereType<Map<String, dynamic>>()
                .toList();
            final infoEdit =
                (data['info_edit'] as Map<String, dynamic>?) ?? const {};
            final bisaEdit = infoEdit['bisa'] == true;

            return RefreshIndicator(
              onRefresh: () async => setState(_load),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
                children: [
                  if (bisaEdit)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: FilledButton.icon(
                        onPressed: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => _SiswaFormulirFillScreen(
                                slug: widget.slug,
                                title: widget.title,
                                isEdit: true,
                              ),
                            ),
                          );
                          if (mounted) setState(_load);
                        },
                        icon: const Icon(Icons.edit_rounded, size: 17),
                        label: const Text('Edit Jawaban Terbaru'),
                      ),
                    ),
                  if (riwayat.isEmpty)
                    const EmptyModernState(
                      icon: Icons.history_rounded,
                      title: 'Belum Ada Riwayat',
                      subtitle: 'Anda belum pernah mengisi formulir ini.',
                      color: AppTheme.muted,
                    )
                  else
                    ...riwayat.map((entry) {
                      final items = (entry['items'] as List? ?? const [])
                          .whereType<Map<String, dynamic>>()
                          .toList();
                      return Container(
                        margin: const EdgeInsets.only(bottom: 11),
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
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        AppTheme.primary.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    'Pengisian #${entry['nomor_pengisian'] ?? 1}',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.primary,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  entry['submitted_at']?.toString() ?? '-',
                                  style: const TextStyle(
                                    fontSize: 10.2,
                                    color: AppTheme.muted,
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 16),
                            ...items.map(
                              (it) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      it['pertanyaan']?.toString() ?? '-',
                                      style: const TextStyle(
                                        fontSize: 11.2,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.muted,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      it['jawaban_text']?.toString() ?? '-',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.ink,
                                      ),
                                    ),
                                  ],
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
          },
        ),
      ),
    );
  }
}
