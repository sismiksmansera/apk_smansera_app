import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../sismik/data/sismik_repository.dart';
import '../../sismik/presentation/guru_bk_widgets.dart';
import '../data/delta_repository.dart';

class _QueuedOmrFile {
  _QueuedOmrFile({
    required this.name,
    required this.bytes,
    required this.isPdf,
  });

  final String name;
  final Uint8List bytes;
  final bool isPdf;
  String pagesInput = '';
}

class TeacherOmrScanScreen extends ConsumerStatefulWidget {
  const TeacherOmrScanScreen({
    super.key,
    this.sessionId,
    this.sessionName,
    this.varian = 'umum',
  });

  final int? sessionId;
  final String? sessionName;
  final String varian; // 'umum' | 'qr'

  @override
  ConsumerState<TeacherOmrScanScreen> createState() =>
      _TeacherOmrScanScreenState();
}

class _TeacherOmrScanScreenState extends ConsumerState<TeacherOmrScanScreen>
    with SingleTickerProviderStateMixin {
  final _picker = ImagePicker();
  late String _varian;
  late final TabController _tabCtrl;

  final List<_QueuedOmrFile> _queue = [];
  bool _timpaUlang = false;

  // Upload & Job Progress
  bool _processing = false;
  String _stageText = '';
  double _progressRatio = 0;
  String? _error;

  // Hasil baca (draft)
  List<Map<String, dynamic>> _results = [];
  String _modeKonflik = 'timpa';
  bool _kirimSismik = true;
  bool _submitting = false;

  // Riwayat
  bool _loadingRiwayat = false;
  List<Map<String, dynamic>> _riwayat = [];
  final _riwayatSearchCtrl = TextEditingController();
  final Set<String> _expandedDocs = {};

  @override
  void initState() {
    super.initState();
    _varian = widget.varian;
    _tabCtrl = TabController(length: 2, vsync: this);
    if (_varian == 'umum') {
      _loadRiwayat();
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _riwayatSearchCtrl.dispose();
    super.dispose();
  }

  void _snack(String msg, {bool ok = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: ok ? AppTheme.emerald : const Color(0xFFDC2626),
      ),
    );
  }

  List<int>? _parsePageRanges(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final out = <int>{};
    for (final part in trimmed.split(',')) {
      final p = part.trim();
      if (p.isEmpty) continue;
      if (p.contains('-')) {
        final bounds = p.split('-');
        if (bounds.length == 2) {
          final a = int.tryParse(bounds[0].trim());
          final b = int.tryParse(bounds[1].trim());
          if (a != null && b != null && a > 0 && b >= a) {
            for (var k = a; k <= b && out.length < 150; k++) {
              out.add(k);
            }
          }
        }
      } else {
        final n = int.tryParse(p);
        if (n != null && n > 0) out.add(n);
      }
    }
    if (out.isEmpty) return null;
    final sorted = out.toList()..sort();
    return sorted;
  }

  Future<void> _pickPdfOrImages() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
      allowMultiple: true,
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;
    final added = <_QueuedOmrFile>[];
    for (final f in picked.files) {
      final bytes = f.bytes;
      if (bytes == null || bytes.isEmpty) continue;
      final isPdf = f.name.toLowerCase().endsWith('.pdf');
      added.add(_QueuedOmrFile(name: f.name, bytes: bytes, isPdf: isPdf));
    }
    if (added.isEmpty) {
      _snack('Gagal membaca byte file yang dipilih.', ok: false);
      return;
    }
    setState(() {
      _queue.addAll(added);
      _error = null;
    });
  }

  Future<void> _pickFromCamera() async {
    final file =
        await _picker.pickImage(source: ImageSource.camera, imageQuality: 92);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() {
      _queue.add(_QueuedOmrFile(name: file.name, bytes: bytes, isPdf: false));
      _error = null;
    });
  }

  Future<void> _pickFromGallery() async {
    final files = await _picker.pickMultiImage(imageQuality: 92);
    if (files.isEmpty) return;
    final added = <_QueuedOmrFile>[];
    for (final f in files) {
      final b = await f.readAsBytes();
      added.add(_QueuedOmrFile(name: f.name, bytes: b, isPdf: false));
    }
    setState(() {
      _queue.addAll(added);
      _error = null;
    });
  }

  Future<void> _startScan() async {
    if (_queue.isEmpty) return;
    setState(() {
      _processing = true;
      _stageText = 'Mengunggah ${_queue.length} file ke server...';
      _progressRatio = 0;
      _error = null;
    });

    try {
      final repo = ref.read(deltaRepositoryProvider);
      final Map<String, List<int>> halamanPerFile = {};
      for (var i = 0; i < _queue.length; i++) {
        if (_queue[i].isPdf) {
          final parsed = _parsePageRanges(_queue[i].pagesInput);
          if (parsed != null && parsed.isNotEmpty) {
            halamanPerFile['$i'] = parsed;
          }
        }
      }

      final resp = await repo.uploadOmrFiles(
        files: _queue.map((f) => (bytes: f.bytes, filename: f.name)).toList(),
        varian: _varian,
        sessionId: widget.sessionId,
        asyncJob: true,
        halamanPerFile: halamanPerFile.isEmpty ? null : halamanPerFile,
        timpaUlang: _timpaUlang,
        onSendProgress: (sent, total) {
          if (mounted && total > 0) {
            setState(() {
              _progressRatio = (sent / total) * 0.3;
              _stageText =
                  'Mengunggah file (${((sent / total) * 100).round()}%)...';
            });
          }
        },
      );

      final jobId = (resp['jobId'] ?? '').toString();
      List<Map<String, dynamic>> parsedResults = [];

      if (jobId.isNotEmpty) {
        // Polling job status
        while (mounted) {
          await Future.delayed(const Duration(milliseconds: 1200));
          if (!mounted) break;
          final st = await repo.fetchOmrJobStatus(jobId);
          final status = (st['status'] ?? '').toString();
          final done = safeJsonInt(st['selesai']);
          final total = safeJsonInt(st['total']);
          final msg = (st['pesan'] ?? 'Memproses lembar LJK...').toString();

          setState(() {
            _stageText = msg.isNotEmpty ? msg : 'Memproses OMR di server...';
            if (total > 0) {
              _progressRatio = 0.3 + 0.7 * (done / total).clamp(0.0, 1.0);
            }
          });

          if (status == 'selesai') {
            parsedResults = safeJsonMapList(st['hasil'] ?? st['data']);
            break;
          } else if (status == 'gagal') {
            throw Exception(
                (st['error'] ?? 'Proses pembacaan OMR di server gagal.')
                    .toString());
          }
        }
      } else {
        parsedResults = safeJsonMapList(resp['data'] ?? resp['hasil']);
      }

      if (mounted) {
        if (parsedResults.isEmpty) {
          setState(() {
            _processing = false;
            _error =
                'Server selesai memproses tetapi tidak ada lembar yang terbaca. Pastikan file adalah PDF atau foto LJK yang valid.';
          });
          return;
        }
        setState(() {
          _results = [...parsedResults, ..._results];
          _queue.clear();
          _processing = false;
          _progressRatio = 1;
        });
        _snack('Selesai membaca ${parsedResults.length} lembar LJK');
        if (_varian == 'umum') _loadRiwayat();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _processing = false;
        });
      }
    }
  }

  Future<void> _loadRiwayat() async {
    setState(() => _loadingRiwayat = true);
    try {
      final res = await ref.read(deltaRepositoryProvider).fetchOmrUmumRiwayat(
            sessionId: widget.sessionId,
            q: _riwayatSearchCtrl.text.trim(),
          );
      if (mounted) {
        setState(() {
          _riwayat = safeJsonMapList(res['logs'] ?? res['data']);
          _loadingRiwayat = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingRiwayat = false);
    }
  }

  bool _isRowValid(Map<String, dynamic> r) {
    if (_varian == 'qr') {
      return (r['kodeLembar'] ?? '').toString().trim().isNotEmpty;
    }
    final nisn = (r['nisn'] ?? '').toString().trim();
    final kode = (r['kodeSoal'] ?? '').toString().trim();
    final hasSiswa = r['siswa'] is Map || r['student_id'] != null;
    final hasSesi = r['sesi'] is Map || r['paketId'] != null;
    return nisn.isNotEmpty && kode.isNotEmpty && hasSiswa && hasSesi;
  }

  Future<void> _submitAllValid() async {
    final validRows = _results.where(_isRowValid).toList();
    if (validRows.isEmpty) {
      _snack('Belum ada lembar yang siap disimpan.', ok: false);
      return;
    }

    setState(() => _submitting = true);
    try {
      final payload = validRows.map((r) {
        final ans = r['jawaban'] is List ? r['jawaban'] as List : const [];
        if (_varian == 'qr') {
          return <String, dynamic>{
            'kodeLembar': (r['kodeLembar'] ?? '').toString(),
            'jawaban': ans,
          };
        }
        return <String, dynamic>{
          if (r['logId'] != null) 'logId': safeJsonInt(r['logId']),
          'nisn': (r['nisn'] ?? '').toString(),
          'kodeSoal': (r['kodeSoal'] ?? '').toString(),
          'jawaban': ans,
        };
      }).toList();

      final res = await ref.read(deltaRepositoryProvider).submitOmrResults(
            varian: _varian,
            hasil: payload,
            kirimSismik: _kirimSismik,
            modeKonflik: _modeKonflik,
          );
      if (!mounted) return;
      final saved = safeJsonMapList(res['data']);
      final skipped = safeJsonInt(res['dilewati']);
      setState(() {
        _results.removeWhere(_isRowValid);
        _submitting = false;
      });
      _snack(
        'Berhasil menyimpan ${saved.length} lembar${skipped > 0 ? ' ($skipped dilewati)' : ''}',
      );
      if (_varian == 'umum') _loadRiwayat();
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        _snack('Gagal menyimpan: $e', ok: false);
      }
    }
  }

  Future<void> _submitSpecificRows(
    List<Map<String, dynamic>> rows, {
    required bool kirimSismik,
    String modeKonflik = 'timpa',
  }) async {
    final validRows = rows.where(_isRowValid).toList();
    if (validRows.isEmpty) {
      _snack('Belum ada lembar valid yang siap dikirim.', ok: false);
      return;
    }
    setState(() => _submitting = true);
    try {
      final payload = validRows.map((r) {
        final ans = r['jawaban'] is List ? r['jawaban'] as List : const [];
        if (_varian == 'qr') {
          return <String, dynamic>{
            'kodeLembar': (r['kodeLembar'] ?? '').toString(),
            'jawaban': ans,
          };
        }
        final lid = safeJsonInt(r['logId'] ?? r['id']);
        return <String, dynamic>{
          if (lid > 0) 'logId': lid,
          'nisn': (r['nisn'] ?? '').toString(),
          'kodeSoal': (r['kodeSoal'] ?? r['kode_soal'] ?? '').toString(),
          'jawaban': ans,
        };
      }).toList();

      final res = await ref.read(deltaRepositoryProvider).submitOmrResults(
            varian: _varian,
            hasil: payload,
            kirimSismik: kirimSismik,
            modeKonflik: modeKonflik,
          );
      if (!mounted) return;
      final saved = safeJsonMapList(res['data']);
      final skipped = safeJsonInt(res['dilewati']);
      setState(() => _submitting = false);
      _snack(
        'Berhasil mengirim ${saved.length} lembar ke ${kirimSismik ? 'DELTA & SISMIK' : 'DELTA'}${skipped > 0 ? ' ($skipped dilewati)' : ''}',
      );
      if (_varian == 'umum') _loadRiwayat();
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        _snack('Gagal mengirim: $e', ok: false);
      }
    }
  }

  Future<void> _promptAndSendRows(List<Map<String, dynamic>> rows) async {
    bool sendSismik = _kirimSismik;
    String conflict = _modeKonflik;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Kirim ${rows.where(_isRowValid).length} Lembar'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<String>(
                initialValue: conflict,
                isDense: true,
                decoration:
                    const InputDecoration(labelText: 'Jika Nilai Sudah Ada'),
                items: const [
                  DropdownMenuItem(
                      value: 'timpa', child: Text('Timpa Nilai Lama')),
                  DropdownMenuItem(
                      value: 'lewati', child: Text('Lewati yang Sudah Ada')),
                  DropdownMenuItem(
                      value: 'percobaan',
                      child: Text('Simpan Percobaan Baru')),
                ],
                onChanged: (v) {
                  if (v != null) setDlg(() => conflict = v);
                },
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('Sekaligus Kirim ke SISMIK',
                    style: TextStyle(fontSize: 12.5)),
                value: sendSismik,
                onChanged: (v) => setDlg(() => sendSismik = v),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Batal')),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(sendSismik
                    ? 'Kirim ke DELTA & SISMIK'
                    : 'Simpan ke DELTA')),
          ],
        ),
      ),
    );
    if (ok == true) {
      await _submitSpecificRows(rows,
          kirimSismik: sendSismik, modeKonflik: conflict);
    }
  }

  Future<void> _openEditResultModal({
    int? resultIndex,
    Map<String, dynamic>? riwayatLog,
  }) async {
    final row = Map<String, dynamic>.from(
      resultIndex != null ? _results[resultIndex] : riwayatLog!,
    );
    final nisnCtrl =
        TextEditingController(text: (row['nisn'] ?? '').toString());
    final kodeCtrl = TextEditingController(
        text: (row['kodeSoal'] ?? row['kode_soal'] ?? '').toString());
    var ans = List<String?>.from(
      (row['jawaban'] is List ? row['jawaban'] as List : const [])
          .map((e) => e?.toString()),
    );
    Map<String, dynamic>? cekRes;
    bool checking = false;

    await showBkFormModal<void>(
      context: context,
      title: 'Koreksi Hasil Baca Lembar',
      subtitle: row['sumberFile'] != null
          ? '${row['sumberFile']}${row['halaman'] != null ? ' (Hal. ${row['halaman']})' : ''}'
          : 'Perbaiki NISN, Kode Soal, atau jawaban',
      child: StatefulBuilder(
        builder: (ctx, setModal) {
          Future<void> checkIdentity() async {
            setModal(() => checking = true);
            try {
              final res = await ref
                  .read(deltaRepositoryProvider)
                  .cekIdentitasOmrUmum(
                    sessionId: widget.sessionId,
                    nisn: nisnCtrl.text.trim(),
                    kodeSoal: kodeCtrl.text.trim(),
                  );
              final jml = res['jumlahSoal'] != null
                  ? safeJsonInt(res['jumlahSoal'])
                  : 0;
              setModal(() {
                cekRes = res;
                if (jml > 0 && jml < ans.length) {
                  ans = ans.sublist(0, jml);
                }
                checking = false;
              });
            } catch (_) {
              setModal(() => checking = false);
            }
          }

          final siswaInfo = cekRes?['siswa'] ?? row['siswa'];
          final sesiInfo = cekRes?['sesi'] ?? row['sesi'];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: nisnCtrl,
                      decoration: const InputDecoration(labelText: 'NISN Siswa'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: kodeCtrl,
                      decoration: const InputDecoration(labelText: 'Kode Soal'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: checking ? null : checkIdentity,
                icon: const Icon(Icons.verified_user_outlined, size: 17),
                label: Text(checking ? 'Mengecek...' : 'Cek Identitas & Paket'),
              ),
              if (siswaInfo is Map || sesiInfo is Map) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (siswaInfo is Map)
                        Text(
                          'Siswa: ${siswaInfo['nama'] ?? '-'} (${siswaInfo['kelas'] ?? '-'})',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      if (sesiInfo is Map)
                        Text(
                          'Sesi: ${sesiInfo['nama_sesi'] ?? '-'}',
                          style: const TextStyle(
                              fontSize: 11.5, color: AppTheme.muted),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'Jawaban Terbaca (${ans.length} soal) — ketuk untuk ubah:',
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: List.generate(ans.length, (qi) {
                  final cur = ans[qi];
                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      const cycle = ['A', 'B', 'C', 'D', 'E', null];
                      final pos = cycle.indexOf(cur);
                      final next = cycle[(pos + 1) % cycle.length];
                      setModal(() => ans[qi] = next);
                    },
                    child: Container(
                      width: 54,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: cur != null
                            ? AppTheme.indigo.withValues(alpha: 0.10)
                            : AppTheme.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: cur != null
                              ? AppTheme.indigo
                              : AppTheme.cardBorder,
                        ),
                      ),
                      child: Text(
                        '${qi + 1}.${cur ?? '-'}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color:
                              cur != null ? AppTheme.indigo : AppTheme.muted,
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                icon: const Icon(Icons.save_rounded),
                label: const Text('Simpan Koreksi'),
                onPressed: () async {
                  final nisn = nisnCtrl.text.trim();
                  final kode = kodeCtrl.text.trim();
                  final lid = safeJsonInt(row['logId'] ?? row['id']);
                  if (lid > 0 && _varian == 'umum') {
                    try {
                      await ref
                          .read(deltaRepositoryProvider)
                          .updateOmrUmumDraft(
                            lid,
                            {
                              'nisn': nisn,
                              'kodeSoal': kode,
                              'jawaban': ans,
                            },
                            sessionId: widget.sessionId,
                          );
                    } catch (_) {}
                  }
                  if (resultIndex != null) {
                    setState(() {
                      row['nisn'] = nisn;
                      row['kodeSoal'] = kode;
                      row['jawaban'] = ans;
                      if (cekRes?['siswa'] != null) {
                        row['siswa'] = cekRes!['siswa'];
                      }
                      if (cekRes?['sesi'] != null) {
                        row['sesi'] = cekRes!['sesi'];
                      }
                      if (cekRes?['jumlahSoal'] != null) {
                        row['jumlahSoal'] = cekRes!['jumlahSoal'];
                      }
                      _results[resultIndex] = row;
                    });
                  } else {
                    _loadRiwayat();
                  }
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final validCount = _results.where(_isRowValid).length;

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Baca LJK & OMR',
        subtitle: widget.sessionName ??
            (_varian == 'qr' ? 'Mode LJK QR' : 'Mode LJK Umum / Paket Soal'),
        gradient: AppTheme.deltaGradient,
        bottom: _varian == 'umum'
            ? TabBar(
                controller: _tabCtrl,
                indicatorColor: Colors.white,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                tabs: [
                  Tab(text: 'Scan & Review (${_results.length})'),
                  Tab(text: 'Riwayat (${_riwayat.length})'),
                ],
              )
            : null,
      ),
      body: ResponsiveBodyFrame(
        child: _varian == 'umum'
            ? TabBarView(
                controller: _tabCtrl,
                children: [
                  _buildScanTab(validCount),
                  _buildRiwayatTab(),
                ],
              )
            : _buildScanTab(validCount),
      ),
    );
  }

  Widget _buildScanTab(int validCount) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
      children: [
        if (widget.sessionId == null) ...[
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  selected: _varian == 'umum',
                  label: const Text('LJK Umum / Paket',
                      style: TextStyle(fontSize: 12)),
                  onSelected: (_) => setState(() => _varian = 'umum'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  selected: _varian == 'qr',
                  label: const Text('LJK QR Sesi',
                      style: TextStyle(fontSize: 12)),
                  onSelected: (_) => setState(() => _varian = 'qr'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],

        // 1. Pilih File PDF / Kamera / Galeri
        ModernCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Unggah Scan PDF atau Foto LJK',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
              ),
              const SizedBox(height: 4),
              const Text(
                'File PDF diproses paralel di server (maks 150 halaman per file).',
                style: TextStyle(fontSize: 11.5, color: AppTheme.muted),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _processing ? null : _pickPdfOrImages,
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                label: const Text('Pilih File PDF / Scan'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _processing ? null : _pickFromCamera,
                      icon: const Icon(Icons.camera_alt_outlined, size: 17),
                      label: const Text('Kamera'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _processing ? null : _pickFromGallery,
                      icon: const Icon(Icons.photo_library_outlined, size: 17),
                      label: const Text('Galeri'),
                    ),
                  ),
                ],
              ),
              if (_queue.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 8),
                ...List.generate(_queue.length, (i) {
                  final f = _queue[i];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              f.isPdf
                                  ? Icons.picture_as_pdf_rounded
                                  : Icons.image_rounded,
                              size: 18,
                              color: f.isPdf
                                  ? const Color(0xFFDC2626)
                                  : AppTheme.indigo,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                f.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 12),
                              ),
                            ),
                            Text(
                              '${(f.bytes.length / 1024).round()} KB',
                              style: const TextStyle(
                                  fontSize: 10.5, color: AppTheme.muted),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: _processing
                                  ? null
                                  : () => setState(() => _queue.removeAt(i)),
                            ),
                          ],
                        ),
                        if (f.isPdf) ...[
                          const SizedBox(height: 6),
                          TextField(
                            enabled: !_processing,
                            onChanged: (v) => f.pagesInput = v,
                            decoration: const InputDecoration(
                              isDense: true,
                              labelText: 'Filter Halaman (opsional)',
                              hintText: 'Kosong = semua, atau mis. 1-5, 8',
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }),
                if (_varian == 'umum')
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('Timpa scan ulang halaman sama',
                        style: TextStyle(fontSize: 12)),
                    value: _timpaUlang,
                    onChanged: _processing
                        ? null
                        : (v) => setState(() => _timpaUlang = v),
                  ),
                const SizedBox(height: 6),
                FilledButton.icon(
                  onPressed: _processing ? null : _startScan,
                  icon: const Icon(Icons.document_scanner_rounded),
                  label: Text(_processing
                      ? 'Memproses...'
                      : 'Mulai Baca ${_queue.length} File di Server'),
                ),
              ],
              if (_processing) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: _progressRatio > 0 ? _progressRatio : null,
                  borderRadius: BorderRadius.circular(999),
                ),
                const SizedBox(height: 6),
                Text(
                  _stageText,
                  style: const TextStyle(fontSize: 11.5, color: AppTheme.indigo),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style:
                      const TextStyle(color: Color(0xFFDC2626), fontSize: 12),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. Hasil Baca & Simpan
        if (_results.isNotEmpty) ...[
          ModernCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Hasil Terbaca (${_results.length} lembar • $validCount siap simpan)',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 13),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _modeKonflik,
                  isDense: true,
                  decoration:
                      const InputDecoration(labelText: 'Jika Siswa Sudah Ada'),
                  items: const [
                    DropdownMenuItem(
                        value: 'timpa', child: Text('Timpa Nilai Lama')),
                    DropdownMenuItem(
                        value: 'lewati', child: Text('Lewati yang Sudah Ada')),
                    DropdownMenuItem(
                        value: 'percobaan',
                        child: Text('Simpan sebagai Percobaan Baru')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _modeKonflik = v);
                  },
                ),
                if (_varian == 'umum')
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('Sekaligus Kirim Nilai ke SISMIK',
                        style: TextStyle(fontSize: 12)),
                    value: _kirimSismik,
                    onChanged: (v) => setState(() => _kirimSismik = v),
                  ),
                const SizedBox(height: 6),
                FilledButton.icon(
                  onPressed:
                      (_submitting || validCount == 0) ? null : _submitAllValid,
                  icon: const Icon(Icons.check_circle_rounded),
                  label: Text(_submitting
                      ? 'Menyimpan...'
                      : 'Simpan $validCount Lembar ke Nilai'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          ...List.generate(_results.length, (idx) {
            final r = _results[idx];
            final ok = _isRowValid(r);
            final siswa = safeJsonMap(r['siswa']);
            final sesi = safeJsonMap(r['sesi']);
            final warnings = r['peringatan'] is List
                ? (r['peringatan'] as List).map((e) => e.toString()).toList()
                : const <String>[];
            final ans = r['jawaban'] is List ? r['jawaban'] as List : const [];
            final filled = ans
                .where((e) => e != null && e.toString().trim().isNotEmpty)
                .length;

            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: ok
                      ? AppTheme.emerald.withValues(alpha: 0.45)
                      : AppTheme.accentAmber.withValues(alpha: 0.6),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: (ok ? AppTheme.emerald : AppTheme.accentAmber)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          ok ? 'Siap Simpan' : 'Perlu Cek',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color:
                                ok ? AppTheme.emerald : AppTheme.accentAmber,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          r['sumberFile'] != null
                              ? '${r['sumberFile']}${r['halaman'] != null ? ' • Hal. ${r['halaman']}' : ''}'
                              : 'Lembar #${idx + 1}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 11.5, color: AppTheme.muted),
                        ),
                      ),
                      if (_varian == 'umum')
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () =>
                              _openEditResultModal(resultIndex: idx),
                        ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.delete_outline_rounded,
                            size: 18, color: Color(0xFFDC2626)),
                        onPressed: () => setState(() => _results.removeAt(idx)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    siswa['nama'] != null
                        ? '${siswa['nama']} (${siswa['kelas'] ?? '-'})'
                        : 'NISN: ${r['nisn'] ?? '-'}',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                  Text(
                    _varian == 'qr'
                        ? 'Kode Lembar: ${r['kodeLembar'] ?? '-'} • $filled/${ans.length} terjawab'
                        : 'NISN: ${r['nisn'] ?? '-'} • Kode: ${r['kodeSoal'] ?? '-'} • ${sesi['nama_sesi'] ?? '-'} • $filled/${ans.length} terjawab',
                    style:
                        const TextStyle(fontSize: 11.5, color: AppTheme.muted),
                  ),
                  if (ans.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        ...List.generate(
                          ans.length > 20 ? 20 : ans.length,
                          (qi) {
                            final v = ans[qi]?.toString().trim();
                            final has = v != null && v.isNotEmpty;
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: has
                                    ? AppTheme.indigo.withValues(alpha: 0.08)
                                    : AppTheme.surface,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: has
                                      ? AppTheme.indigo.withValues(alpha: 0.28)
                                      : AppTheme.cardBorder,
                                ),
                              ),
                              child: Text(
                                '${qi + 1}:${has ? v : '-'}',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color:
                                      has ? AppTheme.indigo : AppTheme.muted,
                                ),
                              ),
                            );
                          },
                        ),
                        if (ans.length > 20)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppTheme.surface,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: AppTheme.cardBorder),
                            ),
                            child: Text(
                              '+${ans.length - 20} lagi',
                              style: const TextStyle(
                                  fontSize: 10, color: AppTheme.muted),
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (warnings.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    ...warnings.take(3).map((w) => Text(
                          '• $w',
                          style: const TextStyle(
                              fontSize: 11, color: AppTheme.accentAmber),
                        )),
                    if (warnings.length > 3)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          '+${warnings.length - 3} peringatan lainnya (ketuk ikon pensil untuk koreksi)',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontStyle: FontStyle.italic,
                            color: AppTheme.muted,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildRiwayatTab() {
    // Kelompokkan berdasarkan nama dokumen (sumberFile)
    final Map<String, List<Map<String, dynamic>>> grouped = {};
    for (final log in _riwayat) {
      final rawName =
          (log['sumberFile'] ?? log['sumber_file'] ?? '').toString().trim();
      final docKey = rawName.isEmpty ? 'Scan Kamera / Tanpa Dokumen' : rawName;
      grouped.putIfAbsent(docKey, () => []).add(log);
    }
    // Urutkan setiap dokumen berdasarkan nomor halaman secara ascending
    for (final list in grouped.values) {
      list.sort((a, b) {
        final ha = safeJsonInt(a['halaman']);
        final hb = safeJsonInt(b['halaman']);
        if (ha != hb) return ha.compareTo(hb);
        return safeJsonInt(a['id']).compareTo(safeJsonInt(b['id']));
      });
    }
    final docEntries = grouped.entries.toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _riwayatSearchCtrl,
                  onSubmitted: (_) => _loadRiwayat(),
                  decoration: const InputDecoration(
                    hintText: 'Cari nama, NISN, kode soal...',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Muat Ulang',
                icon: const Icon(Icons.refresh_rounded),
                onPressed: _loadRiwayat,
              ),
              if (_riwayat.isNotEmpty)
                IconButton(
                  tooltip: 'Bersihkan Riwayat Terkirim',
                  icon: const Icon(Icons.cleaning_services_rounded,
                      color: Color(0xFFDC2626)),
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: const Text('Bersihkan Riwayat?'),
                        content: const Text(
                            'Riwayat scan yang sudah tersimpan/terkirim akan dibersihkan.'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(c, false),
                              child: const Text('Batal')),
                          FilledButton(
                              onPressed: () => Navigator.pop(c, true),
                              child: const Text('Ya, Bersihkan')),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await ref
                          .read(deltaRepositoryProvider)
                          .clearOmrUmumRiwayat(sessionId: widget.sessionId);
                      _loadRiwayat();
                    }
                  },
                ),
            ],
          ),
        ),
        Expanded(
          child: _loadingRiwayat
              ? const Center(child: CircularProgressIndicator())
              : docEntries.isEmpty
                  ? const Center(
                      child: EmptyModernState(
                        icon: Icons.history_rounded,
                        title: 'Belum ada riwayat scan',
                        subtitle:
                            'Hasil pembacaan LJK Anda akan tercatat di sini.',
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                      itemCount: docEntries.length,
                      itemBuilder: (_, di) {
                        final entry = docEntries[di];
                        final docName = entry.key;
                        final items = entry.value;
                        final isPdf = docName.toLowerCase().endsWith('.pdf');
                        final isOpen = _expandedDocs.contains(docName);

                        final belumRows = items
                            .where((x) =>
                                (x['statusKirim'] ?? 'belum').toString() ==
                                'belum')
                            .toList();
                        final validBelumRows =
                            belumRows.where(_isRowValid).toList();
                        final deltaCount = items
                            .where((x) => x['statusKirim'] == 'delta')
                            .length;
                        final sismikCount = items
                            .where((x) => x['statusKirim'] == 'sismik')
                            .length;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isOpen
                                  ? AppTheme.indigo.withValues(alpha: 0.4)
                                  : AppTheme.cardBorder,
                            ),
                            boxShadow: AppTheme.softShadow(),
                          ),
                          child: Column(
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () => setState(() {
                                  if (isOpen) {
                                    _expandedDocs.remove(docName);
                                  } else {
                                    _expandedDocs.add(docName);
                                  }
                                }),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            isPdf
                                                ? Icons.picture_as_pdf_rounded
                                                : Icons.image_rounded,
                                            color: isPdf
                                                ? const Color(0xFFDC2626)
                                                : AppTheme.indigo,
                                            size: 20,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              docName,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13,
                                                color: AppTheme.ink,
                                              ),
                                            ),
                                          ),
                                          Icon(
                                            isOpen
                                                ? Icons.keyboard_arrow_up_rounded
                                                : Icons
                                                    .keyboard_arrow_down_rounded,
                                            color: AppTheme.muted,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          _miniBadge('${items.length} Lembar',
                                              AppTheme.muted),
                                          if (belumRows.isNotEmpty)
                                            _miniBadge(
                                                '${belumRows.length} Belum',
                                                AppTheme.accentAmber),
                                          if (deltaCount > 0)
                                            _miniBadge('$deltaCount DELTA',
                                                AppTheme.indigo),
                                          if (sismikCount > 0)
                                            _miniBadge('$sismikCount SISMIK',
                                                AppTheme.emerald),
                                          if (validBelumRows.isNotEmpty)
                                            InkWell(
                                              onTap: _submitting
                                                  ? null
                                                  : () => _promptAndSendRows(
                                                      validBelumRows),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: AppTheme.indigo,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          999),
                                                ),
                                                child: Text(
                                                  'Kirim (${validBelumRows.length})',
                                                  style: const TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (isOpen) ...[
                                const Divider(height: 1),
                                Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(10, 8, 10, 10),
                                  child: Column(
                                    children: items.map((log) {
                                      return _buildRiwayatItemCard(log);
                                    }).toList(),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _miniBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _buildRiwayatItemCard(Map<String, dynamic> log) {
    final siswa = safeJsonMap(log['siswa']);
    final sesi = safeJsonMap(log['sesi']);
    final namaSiswa =
        (siswa['nama'] ?? log['nama_siswa'] ?? '').toString().trim();
    final kelasSiswa =
        (siswa['kelas'] ?? log['kelas_siswa'] ?? '-').toString();
    final nisn = (log['nisn'] ?? '-').toString();
    final kodeSoal = (log['kodeSoal'] ?? log['kode_soal'] ?? '-').toString();
    final namaSesi = (sesi['nama_sesi'] ?? log['mapel'] ?? '-').toString();
    final halaman = log['halaman'];
    final totalHal = log['totalHalaman'];
    final statusKirim = (log['statusKirim'] ?? 'belum').toString();
    final skor = log['skor'];
    final ans = log['jawaban'] is List ? log['jawaban'] as List : const [];
    final filled =
        ans.where((e) => e != null && e.toString().trim().isNotEmpty).length;
    final canSend = _isRowValid(log);

    Color stColor = AppTheme.accentAmber;
    String stLabel = 'Belum Disimpan';
    if (statusKirim == 'sismik') {
      stColor = AppTheme.emerald;
      stLabel = 'Terkirim SISMIK';
    } else if (statusKirim == 'delta') {
      stColor = AppTheme.indigo;
      stLabel = 'Tersimpan DELTA';
    } else if (statusKirim == 'gagal_sismik') {
      stColor = const Color(0xFFDC2626);
      stLabel = 'Gagal SISMIK';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (halaman != null) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppTheme.ink.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Hal. $halaman${totalHal != null ? '/$totalHal' : ''}',
                    style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              _miniBadge(stLabel, stColor),
              if (skor != null) ...[
                const SizedBox(width: 6),
                _miniBadge('Skor: $skor', AppTheme.emerald),
              ],
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.edit_outlined, size: 17),
                onPressed: () => _openEditResultModal(riwayatLog: log),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.delete_outline_rounded,
                    size: 17, color: Color(0xFFDC2626)),
                onPressed: () async {
                  final lid = safeJsonInt(log['id']);
                  if (lid > 0) {
                    await ref
                        .read(deltaRepositoryProvider)
                        .deleteOmrUmumLog(lid);
                    _loadRiwayat();
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            namaSiswa.isNotEmpty ? '$namaSiswa ($kelasSiswa)' : 'NISN: $nisn',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
          ),
          Text(
            'NISN: $nisn • Kode: $kodeSoal • $namaSesi • $filled/${ans.length} terjawab',
            style: const TextStyle(fontSize: 11, color: AppTheme.muted),
          ),
          if (canSend && (statusKirim == 'belum' || statusKirim == 'delta' || statusKirim == 'gagal_sismik')) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (statusKirim == 'belum') ...[
                  OutlinedButton.icon(
                    onPressed: _submitting
                        ? null
                        : () => _submitSpecificRows([log], kirimSismik: false),
                    icon: const Icon(Icons.save_rounded, size: 14),
                    label: const Text('Kirim ke DELTA',
                        style: TextStyle(fontSize: 11)),
                  ),
                  FilledButton.icon(
                    onPressed: _submitting
                        ? null
                        : () => _submitSpecificRows([log], kirimSismik: true),
                    icon: const Icon(Icons.send_rounded, size: 14),
                    label: const Text('DELTA & SISMIK',
                        style: TextStyle(fontSize: 11)),
                  ),
                ] else
                  FilledButton.tonalIcon(
                    onPressed: _submitting
                        ? null
                        : () async {
                            final lid = safeJsonInt(log['id']);
                            if (lid > 0) {
                              await ref
                                  .read(deltaRepositoryProvider)
                                  .kirimSismikUlangOmr([lid]);
                              _snack('Dikirim ulang ke SISMIK');
                              _loadRiwayat();
                            }
                          },
                    icon: const Icon(Icons.sync_rounded, size: 14),
                    label: const Text('Kirim Ulang SISMIK',
                        style: TextStyle(fontSize: 11)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
