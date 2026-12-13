import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/web_print_helper.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/sismik_repository.dart';
import 'guru_tugas_tambahan_widgets.dart';
import '../../../core/utils/app_clock.dart';

/// Buka halaman cetak RPP persis seperti template cetak A4 di SISMIK web.
Future<void> openRppPrintPreview(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> rpp,
) async {
  final rppId = safeJsonInt(rpp['id']);
  if (rppId <= 0) return;

  showTugasSnack(context, 'Menyiapkan tampilan cetak RPP...');
  try {
    final res =
        await ref.read(sismikRepositoryProvider).fetchRppCetakLink(rppId);
    if (!context.mounted) return;
    if (res['success'] != true) {
      showTugasSnack(
        context,
        res['message']?.toString() ?? 'Gagal memuat tampilan cetak',
        isError: true,
      );
      return;
    }

    final printUrl = res['print_url']?.toString() ?? '';
    final html = res['html']?.toString() ?? '';

    if (kIsWeb && printUrl.isNotEmpty) {
      final opened = openExternalPrintUrl(printUrl);
      if (opened) return;
    }

    if (html.isNotEmpty) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RppPrintPreviewScreen(
            title: '${rpp['nama_mapel'] ?? 'RPP'} • ${rpp['nama_rombel'] ?? ''}',
            htmlContent: html,
            printUrl: printUrl,
          ),
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      showTugasSnack(context, 'Gagal membuka cetak: $e', isError: true);
    }
  }
}

/// Layar Pratinjau Cetak A4 RPP (untuk perangkat Android/iOS).
class RppPrintPreviewScreen extends StatefulWidget {
  const RppPrintPreviewScreen({
    super.key,
    required this.title,
    required this.htmlContent,
    required this.printUrl,
  });

  final String title;
  final String htmlContent;
  final String printUrl;

  @override
  State<RppPrintPreviewScreen> createState() => _RppPrintPreviewScreenState();
}

class _RppPrintPreviewScreenState extends State<RppPrintPreviewScreen> {
  WebViewController? _controller;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.white)
        ..loadHtmlString(widget.htmlContent);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Cetak Perangkat Ajar',
        subtitle: widget.title,
        gradient: AppTheme.sismikGradient,
        actions: [
          if (!kIsWeb && _controller != null)
            AuroraGlassIconButton(
              icon: Icons.print_rounded,
              tooltip: 'Cetak / Simpan PDF',
              onPressed: () {
                _controller?.runJavaScript('window.print();');
              },
            ),
        ],
      ),
      body: kIsWeb || _controller == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.print_rounded,
                        size: 48, color: AppTheme.primary),
                    const SizedBox(height: 12),
                    const Text(
                      'Silakan buka halaman cetak pada tab browser untuk mencetak atau menyimpan PDF.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),
                    if (widget.printUrl.isNotEmpty)
                      FilledButton.icon(
                        onPressed: () => openExternalPrintUrl(widget.printUrl),
                        icon: const Icon(Icons.open_in_new_rounded),
                        label: const Text('Buka Halaman Cetak'),
                      ),
                  ],
                ),
              ),
            )
          : WebViewWidget(controller: _controller!),
    );
  }
}

/// Halaman Detail Perangkat Pembelajaran (RPP / Modul Ajar).
class RppDetailScreen extends ConsumerWidget {
  const RppDetailScreen({
    super.key,
    required this.rpp,
    required this.dimensiOptions,
    required this.metodeOptions,
    this.readOnlyReference = false,
  });

  final Map<String, dynamic> rpp;
  final List<String> dimensiOptions;
  final List<String> metodeOptions;
  final bool readOnlyReference;

  Future<void> _openCopyModal(BuildContext context, WidgetRef ref) async {
    final mapelId = safeJsonInt(rpp['mata_pelajaran_id']);
    final rppId = safeJsonInt(rpp['id']);
    var rombels = <Map<String, dynamic>>[];
    try {
      final res =
          await ref.read(sismikRepositoryProvider).fetchRppRombelOptions(mapelId);
      rombels = safeJsonMapList(res['data']);
    } catch (_) {}

    if (!context.mounted) return;
    if (rombels.isEmpty) {
      showTugasSnack(
        context,
        'Anda tidak memiliki jadwal aktif untuk mapel ${rpp['nama_mapel'] ?? '-'} semester ini.',
        isError: true,
      );
      return;
    }

    var chosenRombelId = safeJsonInt(rombels.first['id']);
    var copying = false;
    final copied = await showAuroraCenterModal<bool>(
      context: context,
      maxWidth: 420,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Salin Perangkat Pembelajaran',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Sumber: ${rpp['nama_guru'] ?? '-'} • ${rpp['nama_mapel'] ?? '-'}',
                style: const TextStyle(fontSize: 12.5, color: AppTheme.muted),
              ),
              const SizedBox(height: 14),
              AuroraPickerField<int>(
                label: 'Pilih Rombel Tujuan',
                valueText: rombels
                    .firstWhere(
                      (r) => safeJsonInt(r['id']) == chosenRombelId,
                      orElse: () => rombels.first,
                    )['nama_rombel']
                    ?.toString(),
                prefixIcon: Icons.class_rounded,
                options: [
                  for (final r in rombels)
                    AuroraPickerOption<int>(
                      value: safeJsonInt(r['id']),
                      label: r['nama_rombel']?.toString() ?? '-',
                    ),
                ],
                currentValue: chosenRombelId,
                onSelected: (v) => setModalState(() => chosenRombelId = v),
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
                    child: FilledButton.icon(
                      onPressed: copying
                          ? null
                          : () async {
                              setModalState(() => copying = true);
                              try {
                                final res = await ref
                                    .read(sismikRepositoryProvider)
                                    .salinRppReferensi(
                                      rppId: rppId,
                                      rombelId: chosenRombelId,
                                    );
                                if (!ctx.mounted) return;
                                if (res['success'] == true) {
                                  Navigator.of(ctx).pop(true);
                                } else {
                                  setModalState(() => copying = false);
                                  showTugasSnack(
                                    ctx,
                                    res['message']?.toString() ?? 'Gagal',
                                    isError: true,
                                  );
                                }
                              } catch (e) {
                                if (!ctx.mounted) return;
                                setModalState(() => copying = false);
                                showTugasSnack(ctx, 'Error: $e', isError: true);
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.emerald,
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 17),
                      label: Text(copying ? 'Menyalin...' : 'Salin ke Saya'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (copied == true && context.mounted) {
      showTugasSnack(context, 'Perangkat berhasil disalin ke daftar Anda');
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dimensiList = safeJsonStringList(rpp['dimensi_profil_lulusan']);
    final id = safeJsonInt(rpp['id']);

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Detail Perangkat Ajar',
        subtitle: '${rpp['nama_mapel'] ?? '-'} • ${rpp['nama_rombel'] ?? '-'}',
        gradient: AppTheme.sismikGradient,
        actions: [
          if (!readOnlyReference) ...[
            AuroraGlassIconButton(
              icon: Icons.print_rounded,
              tooltip: 'Cetak / Simpan PDF',
              onPressed: () => openRppPrintPreview(context, ref, rpp),
            ),
            AuroraGlassIconButton(
              icon: Icons.edit_rounded,
              tooltip: 'Edit RPP',
              onPressed: () async {
                final updated = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => RppFormScreen(
                      existing: rpp,
                      dimensiOptions: dimensiOptions,
                      metodeOptions: metodeOptions,
                    ),
                  ),
                );
                if (updated == true && context.mounted) {
                  Navigator.of(context).pop(true);
                }
              },
            ),
            AuroraGlassIconButton(
              icon: Icons.delete_outline_rounded,
              tooltip: 'Hapus RPP',
              onPressed: () async {
                final ok = await showTugasConfirmModal(
                  context: context,
                  title: 'Hapus Perangkat Ajar?',
                  message:
                      'Perangkat "${rpp['materi_topik'] ?? '-'}" akan dihapus permanen.',
                );
                if (!ok || !context.mounted) return;
                await ref.read(sismikRepositoryProvider).deleteRpp(id);
                if (context.mounted) {
                  showTugasSnack(context, 'Perangkat berhasil dihapus');
                  Navigator.of(context).pop(true);
                }
              },
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: readOnlyReference
              ? FilledButton.icon(
                  onPressed: () => _openCopyModal(context, ref),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.emerald,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.copy_all_rounded),
                  label: const Text('Salin Perangkat ke Rombel Saya'),
                )
              : FilledButton.icon(
                  onPressed: () => openRppPrintPreview(context, ref, rpp),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.print_rounded),
                  label: const Text('Cetak / Simpan PDF'),
                ),
        ),
      ),
      body: ResponsiveBodyFrame(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: AppTheme.sismikGradient,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rpp['materi_topik']?.toString() ?? '-',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${rpp['nama_mapel'] ?? '-'} • Kelas ${rpp['nama_rombel'] ?? '-'} • Fase ${rpp['fase'] ?? '-'}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Model: ${rpp['model_metode'] ?? '-'} • ${safeJsonInt(rpp['jumlah_pertemuan'], 1)} Pertemuan • Guru: ${rpp['nama_guru'] ?? '-'}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
            if ((rpp['catatan_admin']?.toString() ?? '').isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFF59E0B)),
                ),
                child: Text(
                  'Catatan Admin (${rpp['catatan_admin_oleh'] ?? 'Admin'}): ${rpp['catatan_admin']}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            _sectionCard(
              'Capaian Pembelajaran (CP)',
              rpp['capaian_pembelajaran_text']?.toString() ?? '-',
            ),
            const SizedBox(height: 12),
            _sectionCard(
              'Tujuan Pembelajaran (TP)',
              rpp['tujuan_pembelajaran_text']?.toString() ?? '-',
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Dimensi Profil Pelajar Pancasila',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final d in dimensiList)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppTheme.emerald.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            d,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.emerald,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _sectionCard(
              'Langkah Pembelajaran',
              rpp['langkah_pembelajaran']?.toString() ?? '-',
            ),
            const SizedBox(height: 12),
            _sectionCard(
              'Rencana Asesmen',
              rpp['asesmen']?.toString() ?? '-',
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _sectionCard(String title, String body) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: const TextStyle(
              fontSize: 13,
              color: AppTheme.ink,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// Form Buat / Edit Perangkat Pembelajaran dengan Cascading CP/TP & AI Generator.
class RppFormScreen extends ConsumerStatefulWidget {
  const RppFormScreen({
    super.key,
    this.existing,
    required this.dimensiOptions,
    required this.metodeOptions,
  });

  final Map<String, dynamic>? existing;
  final List<String> dimensiOptions;
  final List<String> metodeOptions;

  @override
  ConsumerState<RppFormScreen> createState() => _RppFormScreenState();
}

class _RppFormScreenState extends ConsumerState<RppFormScreen> {
  bool _loadingInit = true;
  bool _saving = false;
  bool _generatingLangkah = false;
  bool _generatingAsesmen = false;

  List<Map<String, dynamic>> _mapelOptions = [];
  List<Map<String, dynamic>> _rombelOptions = [];
  List<Map<String, dynamic>> _capaianOptions = [];
  List<Map<String, dynamic>> _tujuanOptions = [];

  int? _mapelId;
  String _namaMapel = '';
  int? _rombelId;
  String _namaRombel = '';
  String _fase = 'E';
  int? _cpId;
  String _cpText = '';
  int? _tpId;
  String _tpText = '';
  String _metode = '';
  int _jumlahPertemuan = 1;
  String _tanggalCetak = DateFormat('yyyy-MM-dd').format(AppClock.now());
  final Set<String> _selectedDimensi = {};

  final _materiCtrl = TextEditingController();
  final _langkahCtrl = TextEditingController();
  final _asesmenCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    if (ex != null) {
      _mapelId = safeJsonInt(ex['mata_pelajaran_id']);
      _namaMapel = ex['nama_mapel']?.toString() ?? '';
      _rombelId = safeJsonInt(ex['rombel_id']);
      _namaRombel = ex['nama_rombel']?.toString() ?? '';
      _fase = ex['fase']?.toString() ?? 'E';
      _cpId = safeJsonInt(ex['capaian_pembelajaran_id']);
      _cpText = ex['capaian_pembelajaran_text']?.toString() ?? '';
      _tpId = safeJsonInt(ex['tujuan_pembelajaran_id']);
      _tpText = ex['tujuan_pembelajaran_text']?.toString() ?? '';
      _metode = ex['model_metode']?.toString() ?? '';
      _jumlahPertemuan = safeJsonInt(ex['jumlah_pertemuan'], 1);
      _tanggalCetak = ex['tanggal_cetak_str']?.toString() ??
          DateFormat('yyyy-MM-dd').format(AppClock.now());
      _selectedDimensi.addAll(safeJsonStringList(ex['dimensi_profil_lulusan']));
      _materiCtrl.text = ex['materi_topik']?.toString() ?? '';
      _langkahCtrl.text = ex['langkah_pembelajaran']?.toString() ?? '';
      _asesmenCtrl.text = ex['asesmen']?.toString() ?? '';
    } else if (widget.metodeOptions.isNotEmpty) {
      _metode = widget.metodeOptions.first;
    }
    _initOptions();
  }

  @override
  void dispose() {
    _materiCtrl.dispose();
    _langkahCtrl.dispose();
    _asesmenCtrl.dispose();
    super.dispose();
  }

  Future<void> _initOptions() async {
    try {
      final repo = ref.read(sismikRepositoryProvider);
      final mapRes = await repo.fetchRppMapelOptions();
      _mapelOptions = safeJsonMapList(mapRes['data']);
      if (_mapelId == null && _mapelOptions.isNotEmpty) {
        _mapelId = safeJsonInt(_mapelOptions.first['id']);
        _namaMapel = _mapelOptions.first['nama_mapel']?.toString() ?? '';
      }
      if (_mapelId != null) {
        await _loadRombelAndCp();
      }
    } finally {
      if (mounted) setState(() => _loadingInit = false);
    }
  }

  Future<void> _loadRombelAndCp() async {
    if (_mapelId == null) return;
    final repo = ref.read(sismikRepositoryProvider);
    final results = await Future.wait([
      repo.fetchRppRombelOptions(_mapelId!),
      repo.fetchRppCapaianList(mapelId: _mapelId!, fase: _fase),
    ]);
    _rombelOptions = safeJsonMapList(results[0]['data']);
    _capaianOptions = safeJsonMapList(results[1]['data']);

    if (_rombelOptions.isNotEmpty &&
        !_rombelOptions.any((r) => safeJsonInt(r['id']) == _rombelId)) {
      _rombelId = safeJsonInt(_rombelOptions.first['id']);
      _namaRombel = _rombelOptions.first['nama_rombel']?.toString() ?? '';
    }
    if (_capaianOptions.isNotEmpty &&
        !_capaianOptions.any((c) => safeJsonInt(c['id']) == _cpId)) {
      _cpId = safeJsonInt(_capaianOptions.first['id']);
      _cpText =
          _capaianOptions.first['capaian_pembelajaran']?.toString() ?? '';
    }
    if (_cpId != null) {
      await _loadTp();
    } else {
      _tujuanOptions = [];
    }
  }

  Future<void> _loadTp() async {
    if (_cpId == null) return;
    final tpRes =
        await ref.read(sismikRepositoryProvider).fetchRppTujuanList(_cpId!);
    _tujuanOptions = safeJsonMapList(tpRes['data']);
    if (_tujuanOptions.isNotEmpty &&
        !_tujuanOptions.any((t) => safeJsonInt(t['id']) == _tpId)) {
      _tpId = safeJsonInt(_tujuanOptions.first['id']);
      _tpText = _tujuanOptions.first['tujuan_pembelajaran']?.toString() ?? '';
    }
  }

  Future<void> _generateAi(String type) async {
    if (_namaMapel.isEmpty ||
        _cpText.isEmpty ||
        _tpText.isEmpty ||
        _materiCtrl.text.trim().isEmpty) {
      showTugasSnack(
        context,
        'Pilih Mapel, CP, TP, dan isi Materi/Topik terlebih dahulu.',
        isError: true,
      );
      return;
    }
    setState(() {
      if (type == 'langkah') {
        _generatingLangkah = true;
      } else {
        _generatingAsesmen = true;
      }
    });
    try {
      final res = await ref.read(sismikRepositoryProvider).generateRppAi({
        'type': type,
        'nama_mapel': _namaMapel,
        'fase': _fase,
        'capaian_pembelajaran': _cpText,
        'tujuan_pembelajaran': _tpText,
        'materi_topik': _materiCtrl.text.trim(),
        'dimensi_profil': _selectedDimensi.toList(),
        'model_metode': _metode,
        'jumlah_pertemuan': _jumlahPertemuan,
      });
      if (!mounted) return;
      if (res['success'] == true && res['result'] != null) {
        if (type == 'langkah') {
          _langkahCtrl.text = res['result'].toString();
        } else {
          _asesmenCtrl.text = res['result'].toString();
        }
        showTugasSnack(context, 'Konten AI berhasil dibuat');
      } else {
        showTugasSnack(
          context,
          res['message']?.toString() ?? 'Gagal generate AI',
          isError: true,
        );
      }
    } catch (e) {
      if (mounted) showTugasSnack(context, 'AI Error: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _generatingLangkah = false;
          _generatingAsesmen = false;
        });
      }
    }
  }

  Future<void> _save() async {
    if (_mapelId == null ||
        _rombelId == null ||
        _cpId == null ||
        _tpId == null ||
        _selectedDimensi.isEmpty ||
        _materiCtrl.text.trim().isEmpty ||
        _langkahCtrl.text.trim().isEmpty ||
        _asesmenCtrl.text.trim().isEmpty) {
      showTugasSnack(
        context,
        'Lengkapi seluruh field wajib (Mapel, Rombel, CP, TP, Dimensi, Materi, Langkah, Asesmen).',
        isError: true,
      );
      return;
    }

    setState(() => _saving = true);
    final payload = {
      'mata_pelajaran_id': _mapelId,
      'nama_mapel': _namaMapel,
      'rombel_id': _rombelId,
      'nama_rombel': _namaRombel,
      'fase': _fase,
      'capaian_pembelajaran_id': _cpId,
      'capaian_pembelajaran_text': _cpText,
      'tujuan_pembelajaran_id': _tpId,
      'tujuan_pembelajaran_text': _tpText,
      'materi_topik': _materiCtrl.text.trim(),
      'dimensi_profil_lulusan': _selectedDimensi.toList(),
      'model_metode': _metode,
      'jumlah_pertemuan': _jumlahPertemuan,
      'langkah_pembelajaran': _langkahCtrl.text.trim(),
      'asesmen': _asesmenCtrl.text.trim(),
      'tanggal_cetak': _tanggalCetak,
    };

    try {
      final repo = ref.read(sismikRepositoryProvider);
      final res = widget.existing == null
          ? await repo.storeRpp(payload)
          : await repo.updateRpp(safeJsonInt(widget.existing!['id']), payload);
      if (!mounted) return;
      if (res['success'] == true) {
        showTugasSnack(
          context,
          res['message']?.toString() ?? 'Perangkat berhasil disimpan',
        );
        Navigator.of(context).pop(true);
      } else {
        setState(() => _saving = false);
        showTugasSnack(
          context,
          res['message']?.toString() ?? 'Gagal menyimpan RPP',
          isError: true,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showTugasSnack(context, 'Error: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: isEdit ? 'Edit Perangkat Ajar' : 'Buat Perangkat Ajar',
        gradient: AppTheme.sismikGradient,
      ),
      body: _loadingInit
          ? const Center(child: CircularProgressIndicator())
          : ResponsiveBodyFrame(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  AuroraPickerField<int>(
                    label: 'Mata Pelajaran',
                    valueText: _namaMapel.isEmpty ? null : _namaMapel,
                    prefixIcon: Icons.book_rounded,
                    searchable: true,
                    options: [
                      for (final m in _mapelOptions)
                        AuroraPickerOption<int>(
                          value: safeJsonInt(m['id']),
                          label: m['nama_mapel']?.toString() ?? '-',
                        ),
                    ],
                    currentValue: _mapelId,
                    onSelected: (id) async {
                      final m = _mapelOptions.firstWhere(
                          (x) => safeJsonInt(x['id']) == id,
                          orElse: () => const {});
                      setState(() {
                        _mapelId = id;
                        _namaMapel = m['nama_mapel']?.toString() ?? '';
                        _rombelId = null;
                        _cpId = null;
                        _tpId = null;
                      });
                      await _loadRombelAndCp();
                      if (mounted) setState(() {});
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: AuroraPickerField<int>(
                          label: 'Rombel',
                          valueText: _namaRombel.isEmpty ? null : _namaRombel,
                          prefixIcon: Icons.class_rounded,
                          compact: true,
                          options: [
                            for (final r in _rombelOptions)
                              AuroraPickerOption<int>(
                                value: safeJsonInt(r['id']),
                                label: r['nama_rombel']?.toString() ?? '-',
                              ),
                          ],
                          currentValue: _rombelId,
                          onSelected: (id) {
                            final r = _rombelOptions.firstWhere(
                                (x) => safeJsonInt(x['id']) == id,
                                orElse: () => const {});
                            setState(() {
                              _rombelId = id;
                              _namaRombel = r['nama_rombel']?.toString() ?? '';
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AuroraPickerField<String>(
                          label: 'Fase',
                          valueText: 'Fase $_fase',
                          prefixIcon: Icons.layers_rounded,
                          compact: true,
                          options: const [
                            AuroraPickerOption(value: 'E', label: 'Fase E (X)'),
                            AuroraPickerOption(
                                value: 'F', label: 'Fase F (XI-XII)'),
                          ],
                          currentValue: _fase,
                          onSelected: (f) async {
                            setState(() {
                              _fase = f;
                              _cpId = null;
                              _tpId = null;
                            });
                            await _loadRombelAndCp();
                            if (mounted) setState(() {});
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  AuroraPickerField<int>(
                    label: 'Capaian Pembelajaran (CP)',
                    valueText: _cpText.isEmpty ? null : _cpText,
                    placeholder: _capaianOptions.isEmpty
                        ? 'Tidak ada CP untuk mapel/fase ini'
                        : 'Pilih CP',
                    prefixIcon: Icons.flag_rounded,
                    searchable: true,
                    options: [
                      for (final c in _capaianOptions)
                        AuroraPickerOption<int>(
                          value: safeJsonInt(c['id']),
                          label: c['capaian_pembelajaran']?.toString() ?? '-',
                          subtitle: c['elemen']?.toString(),
                        ),
                    ],
                    currentValue: _cpId,
                    onSelected: (id) async {
                      final c = _capaianOptions.firstWhere(
                          (x) => safeJsonInt(x['id']) == id,
                          orElse: () => const {});
                      setState(() {
                        _cpId = id;
                        _cpText =
                            c['capaian_pembelajaran']?.toString() ?? '';
                        _tpId = null;
                      });
                      await _loadTp();
                      if (mounted) setState(() {});
                    },
                  ),
                  const SizedBox(height: 10),
                  AuroraPickerField<int>(
                    label: 'Tujuan Pembelajaran (TP)',
                    valueText: _tpText.isEmpty ? null : _tpText,
                    placeholder: _tujuanOptions.isEmpty
                        ? 'Belum ada TP pada CP terpilih'
                        : 'Pilih TP',
                    prefixIcon: Icons.track_changes_rounded,
                    searchable: true,
                    options: [
                      for (final t in _tujuanOptions)
                        AuroraPickerOption<int>(
                          value: safeJsonInt(t['id']),
                          label: t['tujuan_pembelajaran']?.toString() ?? '-',
                        ),
                    ],
                    currentValue: _tpId,
                    onSelected: (id) {
                      final t = _tujuanOptions.firstWhere(
                          (x) => safeJsonInt(x['id']) == id,
                          orElse: () => const {});
                      setState(() {
                        _tpId = id;
                        _tpText =
                            t['tujuan_pembelajaran']?.toString() ?? '';
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _materiCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Materi / Topik Bahasan',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Dimensi Profil Pelajar Pancasila',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final d in widget.dimensiOptions)
                        FilterChip(
                          label: Text(d, style: const TextStyle(fontSize: 11.5)),
                          selected: _selectedDimensi.contains(d),
                          selectedColor: AppTheme.emerald.withValues(alpha: 0.18),
                          onSelected: (v) {
                            setState(() {
                              if (v) {
                                _selectedDimensi.add(d);
                              } else {
                                _selectedDimensi.remove(d);
                              }
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: AuroraPickerField<String>(
                          label: 'Model / Metode Pembelajaran',
                          valueText: _metode,
                          prefixIcon: Icons.psychology_rounded,
                          searchable: true,
                          compact: true,
                          options: [
                            for (final m in widget.metodeOptions)
                              AuroraPickerOption(value: m, label: m),
                          ],
                          currentValue: _metode,
                          onSelected: (v) => setState(() => _metode = v),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AuroraPickerField<int>(
                          label: 'Pertemuan',
                          valueText: '$_jumlahPertemuan x',
                          prefixIcon: Icons.repeat_rounded,
                          compact: true,
                          options: [
                            for (var i = 1; i <= 20; i++)
                              AuroraPickerOption(
                                value: i,
                                label: '$i Pertemuan',
                              ),
                          ],
                          currentValue: _jumlahPertemuan,
                          onSelected: (v) =>
                              setState(() => _jumlahPertemuan = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Langkah Pembelajaran',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: AppTheme.ink,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _generatingLangkah
                            ? null
                            : () => _generateAi('langkah'),
                        icon: _generatingLangkah
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.auto_awesome_rounded, size: 16),
                        label: Text(
                          _generatingLangkah ? 'Menyusun...' : 'Buat dengan AI',
                        ),
                      ),
                    ],
                  ),
                  TextField(
                    controller: _langkahCtrl,
                    maxLines: 7,
                    decoration: InputDecoration(
                      hintText: 'Kegiatan pendahuluan, inti & penutup...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Rencana Asesmen',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: AppTheme.ink,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _generatingAsesmen
                            ? null
                            : () => _generateAi('asesmen'),
                        icon: _generatingAsesmen
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.auto_awesome_rounded, size: 16),
                        label: Text(
                          _generatingAsesmen ? 'Menyusun...' : 'Buat dengan AI',
                        ),
                      ),
                    ],
                  ),
                  TextField(
                    controller: _asesmenCtrl,
                    maxLines: 5,
                    decoration: InputDecoration(
                      hintText: 'Asesmen diagnostik, formatif & sumatif...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.emerald,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.save_rounded),
                    label: Text(
                      _saving
                          ? 'Menyimpan...'
                          : (isEdit
                              ? 'Simpan Perubahan'
                              : 'Simpan Perangkat Pembelajaran'),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }
}

/// Halaman Cari & Salin Perangkat Pembelajaran Referensi dari Semua Guru.
class CariRppScreen extends ConsumerStatefulWidget {
  const CariRppScreen({
    super.key,
    required this.dimensiOptions,
    required this.metodeOptions,
  });

  final List<String> dimensiOptions;
  final List<String> metodeOptions;

  @override
  ConsumerState<CariRppScreen> createState() => _CariRppScreenState();
}

class _CariRppScreenState extends ConsumerState<CariRppScreen> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  List<Map<String, dynamic>> _list = [];
  List<String> _mapelOpts = [];
  String _mapelFilter = '';
  String _faseFilter = '';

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
      final res = await ref.read(sismikRepositoryProvider).cariRppReferensi(
            q: _searchCtrl.text.trim(),
            mapel: _mapelFilter,
            fase: _faseFilter,
          );
      if (!mounted) return;
      setState(() {
        _list = safeJsonMapList(res['rencana']);
        _mapelOpts = safeJsonStringList(res['mapel_options']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(
        title: 'Cari Referensi RPP',
        subtitle: 'Adaptasi perangkat guru lain ke rombel Anda',
        gradient: AppTheme.sismikGradient,
      ),
      body: ResponsiveBodyFrame(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TugasSearchField(
                          controller: _searchCtrl,
                          hintText: 'Cari topik, mapel, atau nama guru...',
                          onChanged: (_) {},
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _load,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.emerald,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 14),
                        ),
                        child: const Text('Cari'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: AuroraPickerField<String>(
                          label: 'Filter Mapel',
                          valueText:
                              _mapelFilter.isEmpty ? 'Semua Mapel' : _mapelFilter,
                          prefixIcon: Icons.book_rounded,
                          compact: true,
                          searchable: true,
                          options: [
                            const AuroraPickerOption(
                                value: '', label: 'Semua Mapel'),
                            for (final m in _mapelOpts)
                              AuroraPickerOption(value: m, label: m),
                          ],
                          currentValue: _mapelFilter,
                          onSelected: (v) {
                            setState(() => _mapelFilter = v);
                            _load();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AuroraPickerField<String>(
                          label: 'Fase',
                          valueText:
                              _faseFilter.isEmpty ? 'Semua' : 'Fase $_faseFilter',
                          prefixIcon: Icons.layers_rounded,
                          compact: true,
                          options: const [
                            AuroraPickerOption(value: '', label: 'Semua Fase'),
                            AuroraPickerOption(value: 'E', label: 'Fase E'),
                            AuroraPickerOption(value: 'F', label: 'Fase F'),
                          ],
                          currentValue: _faseFilter,
                          onSelected: (v) {
                            setState(() => _faseFilter = v);
                            _load();
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _list.isEmpty
                      ? const EmptyModernState(
                          icon: Icons.search_off_rounded,
                          title: 'Referensi Tidak Ditemukan',
                          subtitle: 'Coba ubah kata kunci atau filter pencarian.',
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _list.length,
                          itemBuilder: (_, idx) {
                            final r = _list[idx];
                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: AppTheme.cardBorder),
                              ),
                              child: ListTile(
                                title: Text(
                                  r['materi_topik']?.toString() ?? '-',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                subtitle: Text(
                                  '${r['nama_mapel'] ?? '-'} • Fase ${r['fase'] ?? '-'} • ${r['nama_guru'] ?? '-'}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: const Icon(Icons.chevron_right_rounded),
                                onTap: () async {
                                  final copied =
                                      await Navigator.of(context).push<bool>(
                                    MaterialPageRoute(
                                      builder: (_) => RppDetailScreen(
                                        rpp: r,
                                        dimensiOptions: widget.dimensiOptions,
                                        metodeOptions: widget.metodeOptions,
                                        readOnlyReference: true,
                                      ),
                                    ),
                                  );
                                  if (copied == true && context.mounted) {
                                    Navigator.of(context).pop(true);
                                  }
                                },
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
