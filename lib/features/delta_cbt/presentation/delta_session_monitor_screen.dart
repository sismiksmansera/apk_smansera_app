import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/local_file_helper.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../sismik/data/sismik_repository.dart';
import '../../sismik/presentation/guru_bk_widgets.dart';
import '../data/delta_repository.dart';
import 'delta_category_analysis_screen.dart';
import 'delta_student_result_screen.dart';
import 'teacher_omr_scan_screen.dart';

class DeltaSessionMonitorScreen extends ConsumerStatefulWidget {
  const DeltaSessionMonitorScreen({super.key, required this.sessionId});

  final int sessionId;

  @override
  ConsumerState<DeltaSessionMonitorScreen> createState() =>
      _DeltaSessionMonitorScreenState();
}

class _DeltaSessionMonitorScreenState
    extends ConsumerState<DeltaSessionMonitorScreen> {
  Timer? _pollTimer;
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

  String _statusFilter = 'semua';
  String _rombelFilter = 'semua';
  final _searchCtrl = TextEditingController();

  bool _sismikSending = false;
  bool _recalcSending = false;
  bool _excelDownloading = false;

  // Analisis Kategori Panel state
  bool _analisisOpen = false;
  bool _analisisLoading = false;
  String? _analisisError;
  Map<String, dynamic>? _analisisData;
  String _analisisTingkat = 'semua';
  int? _expandedExamId;
  final Map<String, List<Map<String, dynamic>>> _butirCache = {};
  final Set<String> _butirLoading = {};
  int? _expandedQuestionId;
  final Map<String, List<Map<String, dynamic>>> _siswaButirCache = {};
  final Set<String> _siswaButirLoading = {};

  @override
  void initState() {
    super.initState();
    _fetchMonitor();
    _pollTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      _fetchMonitor(silent: true);
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchMonitor({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await ref
          .read(deltaRepositoryProvider)
          .fetchSessionMonitor(widget.sessionId);
      if (mounted) {
        setState(() {
          _data = res;
          _loading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted && !silent) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  String _statusOf(Map<String, dynamic> ss) {
    if (ss['is_locked'] == true || ss['is_locked'] == 1) return 'terkunci';
    final st = (ss['status'] ?? '').toString();
    if (st == 'selesai') return 'selesai';
    if (st == 'mengerjakan') return 'mengerjakan';
    return 'belum';
  }

  String _fmtWib(dynamic raw) {
    if (raw == null) return '';
    final dt = DateTime.tryParse(raw.toString());
    if (dt == null) return '';
    return DateFormat('HH:mm').format(dt.toLocal());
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

  Future<void> _doAction(
    String action, {
    int? studentId,
    Map<String, dynamic>? body,
    String? successMsg,
  }) async {
    try {
      await ref.read(deltaRepositoryProvider).postSessionAction(
            widget.sessionId,
            action,
            studentId: studentId,
            body: body,
          );
      if (successMsg != null) _snack(successMsg);
      await _fetchMonitor(silent: true);
    } catch (e) {
      _snack('Gagal: $e', ok: false);
    }
  }

  Future<void> _confirmStudentAction({
    required String title,
    required String studentName,
    required String message,
    required String confirmLabel,
    required Color color,
    required Future<void> Function() onConfirm,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(studentName,
                style: TextStyle(fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 8),
            Text(message, style: const TextStyle(fontSize: 13)),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: color),
            onPressed: () => Navigator.pop(c, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    if (ok == true) await onConfirm();
  }

  Future<void> _openSendAllSismikModal({
    required List<Map<String, dynamic>> allStudents,
    required List<Map<String, dynamic>> filteredStudents,
    required String rombelAktif,
    required Map<String, dynamic> resultsMap,
    required List<int> attemptNumbers,
    required Map<String, dynamic> retakeCounts,
  }) async {
    String targetRombel = rombelAktif != 'semua' ? 'terfilter' : 'semua';
    String cakupan = 'ada_nilai';
    String percobaan = 'semua';

    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final useFiltered = rombelAktif != 'semua' && targetRombel == 'terfilter';
          final targetList = useFiltered ? filteredStudents : allStudents;
          final bernilai = targetList.where((s) {
            final sid = (s['student_id'] ?? '').toString();
            final r = resultsMap[sid] ?? s['result'];
            return r is Map && r['skor'] != null;
          }).length;
          final belumBernilai = targetList.length - bernilai;

          return AlertDialog(
            title: const Text('Kirim Nilai ke SISMIK'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Pilih cakupan nilai yang akan dikirim ke database SISMIK. Data yang sudah ada akan diperbarui.',
                    style: TextStyle(fontSize: 12.5, color: AppTheme.muted),
                  ),
                  if (rombelAktif != 'semua') ...[
                    const SizedBox(height: 12),
                    const Text('Target Rombel',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 12)),
                    RadioGroup<String>(
                      groupValue: targetRombel,
                      onChanged: (v) {
                        if (v != null) setDlg(() => targetRombel = v);
                      },
                      child: Column(
                        children: [
                          RadioListTile<String>(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: 'terfilter',
                            title: Text(
                                'Rombel $rombelAktif (${filteredStudents.length} siswa)',
                                style: const TextStyle(fontSize: 12.5)),
                          ),
                          RadioListTile<String>(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: 'semua',
                            title: Text(
                                'Semua rombel (${allStudents.length} siswa)',
                                style: const TextStyle(fontSize: 12.5)),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  const Text('Percobaan yang Dikirim',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: percobaan,
                    isDense: true,
                    items: [
                      const DropdownMenuItem(
                        value: 'semua',
                        child: Text('Semua Percobaan',
                            style: TextStyle(fontSize: 12.5)),
                      ),
                      ...attemptNumbers.map((att) {
                        if (att == 1) {
                          return const DropdownMenuItem(
                            value: '1',
                            child: Text('Hanya Percobaan ke-1',
                                style: TextStyle(fontSize: 12.5)),
                          );
                        }
                        final rc = safeJsonMap(retakeCounts['$att']);
                        final byR = safeJsonMap(rc['byRombel']);
                        final jml = useFiltered
                            ? safeJsonInt(byR[rombelAktif])
                            : safeJsonInt(rc['total']);
                        return DropdownMenuItem(
                          value: '$att',
                          child: Text('Percobaan ke-$att ($jml siswa)',
                              style: const TextStyle(fontSize: 12.5)),
                        );
                      }),
                    ],
                    onChanged: (v) {
                      if (v != null) setDlg(() => percobaan = v);
                    },
                  ),
                  if (percobaan == 'semua' || percobaan == '1') ...[
                    const SizedBox(height: 12),
                    const Text('Cakupan Siswa (Percobaan ke-1)',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 12)),
                    RadioGroup<String>(
                      groupValue: cakupan,
                      onChanged: (v) {
                        if (v != null) setDlg(() => cakupan = v);
                      },
                      child: Column(
                        children: [
                          RadioListTile<String>(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: 'ada_nilai',
                            title: Text(
                                'Hanya yang bernilai ($bernilai siswa)',
                                style: const TextStyle(fontSize: 12.5)),
                            subtitle: const Text(
                                'Siswa belum bernilai dilewati',
                                style: TextStyle(fontSize: 11)),
                          ),
                          RadioListTile<String>(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: 'semua',
                            title: Text(
                                'Keseluruhan (${targetList.length} siswa)',
                                style: const TextStyle(fontSize: 12.5)),
                            subtitle: Text(
                                '$belumBernilai siswa belum bernilai dikirim nilai 0',
                                style: const TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Batal')),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Ya, Kirim'),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true) return;

    setState(() => _sismikSending = true);
    try {
      final res = await ref.read(deltaRepositoryProvider).sendAllToSismik(
        widget.sessionId,
        {
          'cakupan': cakupan,
          'rombel': (rombelAktif != 'semua' && targetRombel == 'terfilter')
              ? rombelAktif
              : 'semua',
          'percobaan': percobaan == 'semua'
              ? 'semua'
              : (int.tryParse(percobaan) ?? 'semua'),
        },
      );
      if (!mounted) return;
      final success = res['success'] != false;
      final sent = res['sent'];
      final total = res['total'];
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(success ? 'Berhasil Dikirim ke SISMIK' : 'Gagal Mengirim'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text((res['message'] ?? 'Proses selesai.').toString()),
              if (sent != null) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Column(
                      children: [
                        Text('$sent',
                            style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: AppTheme.emerald)),
                        const Text('Terkirim',
                            style: TextStyle(fontSize: 11, color: AppTheme.muted)),
                      ],
                    ),
                    Column(
                      children: [
                        Text('${total ?? '-'}',
                            style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: AppTheme.ink)),
                        const Text('Total Siswa',
                            style: TextStyle(fontSize: 11, color: AppTheme.muted)),
                      ],
                    ),
                  ],
                ),
              ],
            ],
          ),
          actions: [
            FilledButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('OK, Mengerti')),
          ],
        ),
      );
    } catch (e) {
      _snack('Gagal mengirim ke SISMIK: $e', ok: false);
    } finally {
      if (mounted) setState(() => _sismikSending = false);
    }
  }

  Future<void> _recalculateAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hitung Ulang Semua (Kunci Terbaru)'),
        content: const Text(
          'Seluruh hasil siswa di sesi ini akan dinilai ulang memakai KUNCI JAWABAN TERKINI dari bank soal. Nilai yang sudah ada akan diperbarui.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Ya, Hitung Ulang')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _recalcSending = true);
    try {
      final res = await ref
          .read(deltaRepositoryProvider)
          .recalculateAllKunciTerbaru(widget.sessionId);
      _snack(
        (res['message'] ?? 'Hitung ulang selesai').toString(),
        ok: res['success'] != false,
      );
      await _fetchMonitor(silent: true);
    } catch (e) {
      _snack('Gagal menghitung ulang: $e', ok: false);
    } finally {
      if (mounted) setState(() => _recalcSending = false);
    }
  }

  Future<void> _downloadExcel() async {
    setState(() => _excelDownloading = true);
    try {
      final bytes = await ref
          .read(deltaRepositoryProvider)
          .downloadSessionResultsExcel(widget.sessionId);
      if (bytes.isEmpty) {
        _snack('File hasil ujian kosong.', ok: false);
        return;
      }
      if (kIsWeb) {
        _snack('Berhasil mengunduh data (${bytes.length} byte). Untuk simpan file .xlsx langsung, gunakan aplikasi Android.');
      } else {
        final path = await resolveCachePath(
            'delta_exports', 'Hasil_Ujian_Sesi_${widget.sessionId}.xlsx');
        if (path != null) {
          await writeCachedFileBytes(path, bytes);
          _snack('Excel tersimpan di: $path');
        }
      }
    } catch (e) {
      _snack('Gagal mengunduh Excel: $e', ok: false);
    } finally {
      if (mounted) setState(() => _excelDownloading = false);
    }
  }

  Future<void> _loadAnalisisKategori(String rombelAktif) async {
    setState(() {
      _analisisLoading = true;
      _analisisError = null;
    });
    try {
      final res = await ref
          .read(deltaRepositoryProvider)
          .fetchAnalisisKategori(widget.sessionId, rombel: rombelAktif);
      if (mounted) {
        setState(() {
          _analisisData = res;
          _analisisLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _analisisError = e.toString();
          _analisisLoading = false;
        });
      }
    }
  }

  Future<void> _toggleAnalisisExam(int examId, String rombelAktif) async {
    if (_expandedExamId == examId) {
      setState(() => _expandedExamId = null);
      return;
    }
    setState(() => _expandedExamId = examId);
    final key = '$rombelAktif:$examId';
    if (_butirCache.containsKey(key) || _butirLoading.contains(key)) return;
    setState(() => _butirLoading.add(key));
    try {
      final list = await ref
          .read(deltaRepositoryProvider)
          .fetchAnalisisKategoriDetail(
            widget.sessionId,
            examId,
            rombel: rombelAktif,
          );
      if (mounted) {
        setState(() {
          _butirCache[key] = list;
          _butirLoading.remove(key);
        });
      }
    } catch (_) {
      if (mounted) setState(() => _butirLoading.remove(key));
    }
  }

  Future<void> _toggleAnalisisSoal(int qid, String rombelAktif) async {
    if (_expandedQuestionId == qid) {
      setState(() => _expandedQuestionId = null);
      return;
    }
    setState(() => _expandedQuestionId = qid);
    final key = '$rombelAktif:$qid';
    if (_siswaButirCache.containsKey(key) || _siswaButirLoading.contains(key)) {
      return;
    }
    setState(() => _siswaButirLoading.add(key));
    try {
      final list = await ref
          .read(deltaRepositoryProvider)
          .fetchAnalisisSoalSiswa(
            widget.sessionId,
            qid,
            rombel: rombelAktif,
          );
      if (mounted) {
        setState(() {
          _siswaButirCache[key] = list;
          _siswaButirLoading.remove(key);
        });
      }
    } catch (_) {
      if (mounted) setState(() => _siswaButirLoading.remove(key));
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = safeJsonMap(_data?['session']);
    final students = safeJsonMapList(
        _data?['sessionStudents'] ?? _data?['students']);
    final resultsMap = safeJsonMap(_data?['results']);
    final attemptNumbers = _data?['attemptNumbers'] is List
        ? (_data!['attemptNumbers'] as List)
            .map(safeJsonInt)
            .where((e) => e > 0)
            .toList()
        : <int>[1];
    if (attemptNumbers.isEmpty) attemptNumbers.add(1);
    final retakeCounts = safeJsonMap(_data?['retakeCounts']);

    final rombelList = students
        .map((s) => (safeJsonMap(s['student'])['kelas'] ?? '').toString())
        .where((r) => r.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    final rombelAktif =
        (_rombelFilter != 'semua' && rombelList.contains(_rombelFilter))
            ? _rombelFilter
            : 'semua';

    final studentsR = rombelAktif == 'semua'
        ? students
        : students
            .where((s) =>
                (safeJsonMap(s['student'])['kelas'] ?? '').toString() ==
                rombelAktif)
            .toList();

    final counts = {
      'mengerjakan':
          studentsR.where((s) => _statusOf(s) == 'mengerjakan').length,
      'selesai': studentsR.where((s) => _statusOf(s) == 'selesai').length,
      'terkunci': studentsR.where((s) => _statusOf(s) == 'terkunci').length,
      'belum': studentsR.where((s) => _statusOf(s) == 'belum').length,
    };

    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = studentsR.where((s) {
      if (_statusFilter != 'semua' && _statusOf(s) != _statusFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      final st = safeJsonMap(s['student']);
      final hay =
          '${st['nama'] ?? s['nama'] ?? ''} ${st['nisn'] ?? s['nisn'] ?? ''} ${st['kelas'] ?? ''}'
              .toLowerCase();
      return hay.contains(q);
    }).toList();

    final scores = studentsR
        .map((s) {
          final sid = (s['student_id'] ?? '').toString();
          final r = resultsMap[sid] ?? s['result'];
          if (r is Map && r['skor'] != null) {
            return double.tryParse(r['skor'].toString());
          }
          return null;
        })
        .whereType<double>()
        .toList();
    final avgScore = scores.isEmpty
        ? '-'
        : (scores.reduce((a, b) => a + b) / scores.length).toStringAsFixed(1);

    final statusStr = (session['status'] ?? 'pending').toString();
    final modeStr = (session['mode'] ?? 'digital').toString();
    final tokenStr = (session['token'] ?? '-').toString();

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Monitor Sesi Ujian',
        subtitle: (session['nama_sesi'] ?? 'Memuat...').toString(),
        gradient: AppTheme.deltaGradient,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            tooltip: 'Muat Ulang',
            onPressed: () => _fetchMonitor(),
          ),
        ],
      ),
      body: ResponsiveBodyFrame(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: EmptyModernState(
                        icon: Icons.error_outline_rounded,
                        title: 'Gagal memuat monitor sesi',
                        subtitle: _error!,
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () => _fetchMonitor(silent: true),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
                      children: [
                        // 1. Info Sesi & Menu Aksi Hamburger
                        ModernCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      (session['nama_sesi'] ?? '-').toString(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                        color: AppTheme.ink,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 9, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: (statusStr == 'active'
                                              ? AppTheme.emerald
                                              : statusStr == 'pending'
                                                  ? AppTheme.accentAmber
                                                  : const Color(0xFFDC2626))
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      statusStr == 'active'
                                          ? 'AKTIF'
                                          : statusStr == 'pending'
                                              ? 'PENDING'
                                              : 'SELESAI',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 10.5,
                                        color: statusStr == 'active'
                                            ? AppTheme.emerald
                                            : statusStr == 'pending'
                                                ? AppTheme.accentAmber
                                                : const Color(0xFFDC2626),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  PopupMenuButton<String>(
                                    tooltip: 'Aksi Sesi',
                                    icon: Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: AppTheme.indigo
                                            .withValues(alpha: 0.10),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(Icons.menu_rounded,
                                          size: 18, color: AppTheme.indigo),
                                    ),
                                    onSelected: (val) async {
                                      if (val == 'toggle') {
                                        if (statusStr == 'active') {
                                          final ok = await showDialog<bool>(
                                            context: context,
                                            builder: (c) => AlertDialog(
                                              title: const Text('Akhiri Sesi?'),
                                              content: const Text(
                                                  'Status sesi akan diubah menjadi selesai.'),
                                              actions: [
                                                TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(c, false),
                                                    child: const Text('Batal')),
                                                FilledButton(
                                                    onPressed: () =>
                                                        Navigator.pop(c, true),
                                                    child:
                                                        const Text('Ya, Akhiri')),
                                              ],
                                            ),
                                          );
                                          if (ok != true) return;
                                        }
                                        await _doAction('toggle-status');
                                      } else if (val == 'unlock_all') {
                                        await _confirmStudentAction(
                                          title: 'Buka Kunci Semua',
                                          studentName:
                                              '${counts['terkunci']} siswa terkunci',
                                          message:
                                              'Semua siswa yang terkunci akan dibuka kembali.',
                                          confirmLabel: 'Buka Semua',
                                          color: AppTheme.emerald,
                                          onConfirm: () => _doAction(
                                              'unlock-all',
                                              successMsg:
                                                  'Semua siswa dibuka kuncinya'),
                                        );
                                      } else if (val == 'sismik') {
                                        if (!_sismikSending) {
                                          await _openSendAllSismikModal(
                                            allStudents: students,
                                            filteredStudents: studentsR,
                                            rombelAktif: rombelAktif,
                                            resultsMap: resultsMap,
                                            attemptNumbers: attemptNumbers,
                                            retakeCounts: retakeCounts,
                                          );
                                        }
                                      } else if (val == 'recalc') {
                                        if (!_recalcSending) {
                                          await _recalculateAll();
                                        }
                                      } else if (val == 'excel') {
                                        if (!_excelDownloading) {
                                          await _downloadExcel();
                                        }
                                      } else if (val == 'analisis') {
                                        await Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                DeltaCategoryAnalysisScreen(
                                              sessionId: widget.sessionId,
                                              sessionName:
                                                  (session['nama_sesi'] ?? '')
                                                      .toString(),
                                              initialRombel: rombelAktif,
                                              rombels: rombelList,
                                            ),
                                          ),
                                        );
                                      } else if (val == 'baca_ljk') {
                                        await Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) => TeacherOmrScanScreen(
                                              sessionId: widget.sessionId,
                                              sessionName:
                                                  (session['nama_sesi'] ?? '')
                                                      .toString(),
                                              varian: modeStr == 'paper'
                                                  ? 'qr'
                                                  : 'umum',
                                            ),
                                          ),
                                        );
                                        await _fetchMonitor(silent: true);
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      const PopupMenuItem(
                                        value: 'analisis',
                                        child: Row(
                                          children: [
                                            Icon(Icons.analytics_rounded,
                                                size: 18,
                                                color: AppTheme.indigo),
                                            SizedBox(width: 10),
                                            Text('Analisis Kategori Soal'),
                                          ],
                                        ),
                                      ),
                                      if (modeStr == 'paper' ||
                                          modeStr == 'paper_paket')
                                        const PopupMenuItem(
                                          value: 'baca_ljk',
                                          child: Row(
                                            children: [
                                              Icon(
                                                  Icons
                                                      .document_scanner_rounded,
                                                  size: 18,
                                                  color: Color(0xFF0EA5E9)),
                                              SizedBox(width: 10),
                                              Text('Baca LJK (PDF / Kamera)'),
                                            ],
                                          ),
                                        ),
                                      if (modeStr != 'paper' &&
                                          (statusStr == 'pending' ||
                                              statusStr == 'active'))
                                        PopupMenuItem(
                                          value: 'toggle',
                                          child: Row(
                                            children: [
                                              Icon(
                                                statusStr == 'pending'
                                                    ? Icons.play_arrow_rounded
                                                    : Icons
                                                        .stop_circle_outlined,
                                                size: 18,
                                                color: statusStr == 'pending'
                                                    ? AppTheme.emerald
                                                    : AppTheme.accentAmber,
                                              ),
                                              const SizedBox(width: 10),
                                              Text(statusStr == 'pending'
                                                  ? 'Aktifkan Sesi'
                                                  : 'Akhiri Sesi'),
                                            ],
                                          ),
                                        ),
                                      if ((counts['terkunci'] ?? 0) > 0)
                                        const PopupMenuItem(
                                          value: 'unlock_all',
                                          child: Row(
                                            children: [
                                              Icon(Icons.lock_open_rounded,
                                                  size: 18,
                                                  color: Color(0xFFDC2626)),
                                              SizedBox(width: 10),
                                              Text('Buka Kunci Semua'),
                                            ],
                                          ),
                                        ),
                                      PopupMenuItem(
                                        value: 'sismik',
                                        child: Row(
                                          children: [
                                            const Icon(
                                                Icons.cloud_upload_rounded,
                                                size: 18,
                                                color: AppTheme.indigo),
                                            const SizedBox(width: 10),
                                            Text(_sismikSending
                                                ? 'Mengirim ke SISMIK...'
                                                : 'Kirim ke SISMIK'),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'recalc',
                                        child: Row(
                                          children: [
                                            const Icon(Icons.calculate_rounded,
                                                size: 18,
                                                color: AppTheme.secondary),
                                            const SizedBox(width: 10),
                                            Text(_recalcSending
                                                ? 'Menghitung Ulang...'
                                                : 'Hitung Ulang (Kunci Terbaru)'),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'excel',
                                        child: Row(
                                          children: [
                                            const Icon(Icons.table_view_rounded,
                                                size: 18,
                                                color: AppTheme.emerald),
                                            const SizedBox(width: 10),
                                            Text(_excelDownloading
                                                ? 'Mengunduh Excel...'
                                                : 'Download Excel'),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  _metaPill(Icons.timer_outlined,
                                      '${session['durasi'] ?? '-'} mnt'),
                                  const SizedBox(width: 6),
                                  _metaPill(
                                      Icons.devices_rounded,
                                      modeStr == 'paper'
                                          ? 'Kertas LJK'
                                          : modeStr == 'paper_paket'
                                              ? 'Paket Soal'
                                              : 'Digital CBT',
                                      color: AppTheme.indigo),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: InkWell(
                                      onTap: () {
                                        Clipboard.setData(
                                            ClipboardData(text: tokenStr));
                                        _snack('Token $tokenStr disalin');
                                      },
                                      child: _metaPill(Icons.key_rounded,
                                          'Token: $tokenStr',
                                          color: AppTheme.accentAmber),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),

                        // 2. Stat Cards (1 Baris: Mengerjakan, Selesai, Terkunci, Belum, Rata-rata)
                        Row(
                          children: [
                            _statTile(
                              'Mengerjakan',
                              '${counts['mengerjakan'] ?? 0}',
                              AppTheme.accentAmber,
                              _statusFilter == 'mengerjakan',
                              () => setState(() => _statusFilter =
                                  _statusFilter == 'mengerjakan'
                                      ? 'semua'
                                      : 'mengerjakan'),
                            ),
                            const SizedBox(width: 5),
                            _statTile(
                              'Selesai',
                              '${counts['selesai'] ?? 0}',
                              AppTheme.emerald,
                              _statusFilter == 'selesai',
                              () => setState(() => _statusFilter =
                                  _statusFilter == 'selesai'
                                      ? 'semua'
                                      : 'selesai'),
                            ),
                            const SizedBox(width: 5),
                            _statTile(
                              'Terkunci',
                              '${counts['terkunci'] ?? 0}',
                              const Color(0xFFDC2626),
                              _statusFilter == 'terkunci',
                              () => setState(() => _statusFilter =
                                  _statusFilter == 'terkunci'
                                      ? 'semua'
                                      : 'terkunci'),
                            ),
                            const SizedBox(width: 5),
                            _statTile(
                              'Belum',
                              '${counts['belum'] ?? 0}',
                              AppTheme.muted,
                              _statusFilter == 'belum',
                              () => setState(() => _statusFilter =
                                  _statusFilter == 'belum' ? 'semua' : 'belum'),
                            ),
                            const SizedBox(width: 5),
                            _statTile(
                              'Rata-rata',
                              avgScore,
                              AppTheme.indigo,
                              false,
                              () {},
                            ),
                          ],
                        ),
                        if (rombelList.length > 1) ...[
                          const SizedBox(height: 10),
                          BkDatePickerField(
                            label: 'Filter Rombel (${rombelList.length})',
                            compact: true,
                            valueText: rombelAktif == 'semua'
                                ? 'Semua Rombel'
                                : rombelAktif,
                            onTap: () async {
                              final p =
                                  await showAuroraOptionPickerModal<String>(
                                context: context,
                                title: 'Pilih Rombel',
                                options: [
                                  AuroraPickerOption<String>(
                                    value: 'semua',
                                    label:
                                        'Semua Rombel (${students.length} siswa)',
                                  ),
                                  ...rombelList.map((r) {
                                    final cnt = students
                                        .where((s) =>
                                            (safeJsonMap(s['student'])['kelas'] ??
                                                    '')
                                                .toString() ==
                                            r)
                                        .length;
                                    return AuroraPickerOption<String>(
                                      value: r,
                                      label: '$r ($cnt siswa)',
                                    );
                                  }),
                                ],
                                currentValue: rombelAktif,
                              );
                              if (p != null) {
                                setState(() {
                                  _rombelFilter = p;
                                  _expandedExamId = null;
                                  _expandedQuestionId = null;
                                  _butirCache.clear();
                                  _siswaButirCache.clear();
                                });
                                if (_analisisOpen) {
                                  _loadAnalisisKategori(p);
                                }
                              }
                            },
                          ),
                        ],
                        const SizedBox(height: 12),

                        // Daftar Peserta
                        ModernSectionHeader(
                          title: 'Daftar Peserta (${filtered.length})',
                          subtitle: _statusFilter == 'semua'
                              ? 'Auto-refresh setiap 15 detik'
                              : 'Filter status: $_statusFilter',
                          accentColor: AppTheme.indigo,
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'Cari nama siswa, NISN, atau kelas...',
                            prefixIcon: Icon(Icons.search_rounded),
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (filtered.isEmpty)
                          const EmptyModernState(
                            icon: Icons.people_outline_rounded,
                            title: 'Belum ada peserta',
                            subtitle:
                                'Tidak ada peserta sesuai filter yang dipilih.',
                          )
                        else
                          ...filtered.asMap().entries.map((entry) {
                            final idx = entry.key;
                            final ss = entry.value;
                            return _buildStudentCard(
                              idx: idx,
                              ss: ss,
                              resultsMap: resultsMap,
                            );
                          }),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _buildAnalisisPanel(String rombelAktif) {
    final kategori = safeJsonMapList(_analisisData?['kategori']);
    final tampil = _analisisTingkat == 'semua'
        ? kategori
        : kategori
            .where((k) => (k['tingkat'] ?? '').toString() == _analisisTingkat)
            .toList();

    return ModernCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () {
              final next = !_analisisOpen;
              setState(() => _analisisOpen = next);
              if (next) _loadAnalisisKategori(rombelAktif);
            },
            child: Row(
              children: [
                const Icon(Icons.analytics_rounded,
                    color: AppTheme.indigo, size: 20),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Analisis Kekuatan Kategori Soal',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                  ),
                ),
                Icon(
                  _analisisOpen
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: AppTheme.muted,
                ),
              ],
            ),
          ),
          if (_analisisOpen) ...[
            const SizedBox(height: 10),
            if (_analisisLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_analisisError != null)
              Text(
                _analisisError!,
                style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12),
              )
            else if (kategori.isEmpty)
              const Text(
                'Belum ada data analisis kategori untuk rombel ini.',
                style: TextStyle(fontSize: 12, color: AppTheme.muted),
              )
            else ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _tingkatChip('semua', 'Semua (${kategori.length})'),
                    _tingkatChip(
                        'kuat',
                        'Kuat (${kategori.where((k) => k['tingkat'] == 'kuat').length})'),
                    _tingkatChip(
                        'sedang',
                        'Sedang (${kategori.where((k) => k['tingkat'] == 'sedang').length})'),
                    _tingkatChip(
                        'lemah',
                        'Lemah (${kategori.where((k) => k['tingkat'] == 'lemah').length})'),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              ...tampil.map((k) {
                final eid = safeJsonInt(k['exam_id']);
                final tingkat = (k['tingkat'] ?? 'sedang').toString();
                final warna = tingkat == 'kuat'
                    ? AppTheme.emerald
                    : tingkat == 'lemah'
                        ? const Color(0xFFDC2626)
                        : AppTheme.accentAmber;
                final isOpen = _expandedExamId == eid;
                final cacheKey = '$rombelAktif:$eid';
                final butirList = _butirCache[cacheKey] ?? const [];
                final butirBusy = _butirLoading.contains(cacheKey);

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.cardBorder),
                  ),
                  child: Column(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _toggleAnalisisExam(eid, rombelAktif),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      (k['kategori'] ?? '-').toString(),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5),
                                    ),
                                    Text(
                                      'Persentase: ${k['persentase'] ?? k['rata_persen'] ?? 0}% • ${k['jumlah_butir'] ?? k['total_soal'] ?? '-'} soal',
                                      style: const TextStyle(
                                          fontSize: 11, color: AppTheme.muted),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: warna.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  tingkat.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: warna,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (isOpen) ...[
                        const Divider(height: 1),
                        if (butirBusy)
                          const Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(),
                          )
                        else if (butirList.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(10),
                            child: Text('Belum ada rincian butir soal.',
                                style: TextStyle(
                                    fontSize: 11.5, color: AppTheme.muted)),
                          )
                        else
                          ...butirList.asMap().entries.map((be) {
                            final b = be.value;
                            final qid = safeJsonInt(b['question_id'] ?? b['id']);
                            final qOpen = _expandedQuestionId == qid;
                            final qKey = '$rombelAktif:$qid';
                            final siswaList = _siswaButirCache[qKey] ?? const [];
                            final siswaBusy = _siswaButirLoading.contains(qKey);
                            return Container(
                              margin: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppTheme.cardBorder),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  InkWell(
                                    onTap: () =>
                                        _toggleAnalisisSoal(qid, rombelAktif),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            'Butir #${be.key + 1} • Ketuntasan ${b['persentase'] ?? b['persen_benar'] ?? 0}%',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 11.5),
                                          ),
                                        ),
                                        Icon(
                                          qOpen
                                              ? Icons.keyboard_arrow_up_rounded
                                              : Icons
                                                  .keyboard_arrow_down_rounded,
                                          size: 18,
                                          color: AppTheme.muted,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (qOpen) ...[
                                    const SizedBox(height: 6),
                                    if (siswaBusy)
                                      const Center(
                                          child: CircularProgressIndicator())
                                    else ...[
                                      Text(
                                        'Tuntas (${siswaList.where((x) => x['status'] == 'benar').length})',
                                        style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.emerald),
                                      ),
                                      Wrap(
                                        spacing: 4,
                                        runSpacing: 4,
                                        children: siswaList
                                            .where((x) => x['status'] == 'benar')
                                            .map((x) => Chip(
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  label: Text(
                                                    (x['nama'] ?? '-').toString(),
                                                    style: const TextStyle(
                                                        fontSize: 10.5),
                                                  ),
                                                ))
                                            .toList(),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Belum tuntas (${siswaList.where((x) => x['status'] != 'benar').length})',
                                        style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFFDC2626)),
                                      ),
                                      Wrap(
                                        spacing: 4,
                                        runSpacing: 4,
                                        children: siswaList
                                            .where((x) => x['status'] != 'benar')
                                            .map((x) => Chip(
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  label: Text(
                                                    (x['nama'] ?? '-').toString(),
                                                    style: const TextStyle(
                                                        fontSize: 10.5),
                                                  ),
                                                ))
                                            .toList(),
                                      ),
                                    ],
                                  ],
                                ],
                              ),
                            );
                          }),
                      ],
                    ],
                  ),
                );
              }),
            ],
          ],
        ],
      ),
    );
  }

  Widget _tingkatChip(String key, String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        selected: _analisisTingkat == key,
        label: Text(label, style: const TextStyle(fontSize: 11.5)),
        onSelected: (_) => setState(() => _analisisTingkat = key),
      ),
    );
  }

  Widget _buildStudentCard({
    required int idx,
    required Map<String, dynamic> ss,
    required Map<String, dynamic> resultsMap,
  }) {
    final st = _statusOf(ss);
    final student = safeJsonMap(ss['student']);
    final sid = safeJsonInt(ss['student_id'] ?? student['id']);
    final nama = (student['nama'] ?? ss['nama'] ?? '-').toString();
    final nisn = (student['nisn'] ?? ss['nisn'] ?? '-').toString();
    final kelas = (student['kelas'] ?? '-').toString();

    final res = resultsMap['$sid'] ?? ss['result'];
    final skor = res is Map ? res['skor'] : null;
    final skorNum = skor != null ? double.tryParse(skor.toString()) : null;

    Color stColor = AppTheme.muted;
    String stLabel = 'Belum Mulai';
    if (st == 'terkunci') {
      stColor = const Color(0xFFDC2626);
      stLabel = 'Terkunci';
    } else if (st == 'selesai') {
      stColor = AppTheme.emerald;
      stLabel = 'Selesai';
    } else if (st == 'mengerjakan') {
      stColor = AppTheme.accentAmber;
      stLabel = 'Mengerjakan';
    }

    final mulai = _fmtWib(ss['waktu_mulai']);
    final selesai = _fmtWib(ss['waktu_selesai']);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: st == 'terkunci'
              ? const Color(0xFFDC2626).withValues(alpha: 0.45)
              : AppTheme.cardBorder,
        ),
        boxShadow: AppTheme.softShadow(stColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: stColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: st == 'terkunci'
                    ? Icon(Icons.lock_rounded, color: stColor, size: 18)
                    : Text(
                        '${idx + 1}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: stColor,
                        ),
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: AppTheme.ink),
                    ),
                    Text(
                      'NISN: $nisn • $kelas',
                      style:
                          const TextStyle(fontSize: 11.5, color: AppTheme.muted),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: stColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            stLabel,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: stColor,
                            ),
                          ),
                        ),
                        if (mulai.isNotEmpty)
                          Text(
                            selesai.isNotEmpty ? '$mulai - $selesai' : mulai,
                            style: const TextStyle(
                                fontSize: 10.5, color: AppTheme.muted),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: sid > 0 && skor != null
                    ? () => Navigator.of(context)
                        .push(
                          MaterialPageRoute<void>(
                            builder: (_) => DeltaStudentResultScreen(
                              sessionId: widget.sessionId,
                              studentId: sid,
                            ),
                          ),
                        )
                        .then((_) => _fetchMonitor(silent: true))
                    : null,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: (skorNum != null
                            ? (skorNum >= 70
                                ? AppTheme.emerald
                                : const Color(0xFFDC2626))
                            : AppTheme.muted)
                        .withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      Text(
                        skor != null ? '$skor' : '-',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          color: skorNum != null
                              ? (skorNum >= 70
                                  ? AppTheme.emerald
                                  : const Color(0xFFDC2626))
                              : AppTheme.muted,
                        ),
                      ),
                      if (skor != null)
                        const Text(
                          'Detail',
                          style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.indigo),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (st == 'mengerjakan' || st == 'terkunci' || st == 'selesai') ...[
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (st == 'mengerjakan' || st == 'terkunci')
                  _actionBtn(
                    icon: Icons.visibility_rounded,
                    label: 'Lihat Jawaban',
                    color: AppTheme.indigo,
                    onTap: () => showRealtimeJawabanModal(
                      context: context,
                      ref: ref,
                      sessionId: widget.sessionId,
                      studentId: sid,
                      studentName: nama,
                    ),
                  ),
                if (st == 'terkunci')
                  _actionBtn(
                    icon: Icons.lock_open_rounded,
                    label: 'Buka Kunci',
                    color: AppTheme.emerald,
                    onTap: () => _confirmStudentAction(
                      title: 'Buka Kunci Siswa',
                      studentName: nama,
                      message:
                          'Siswa akan bisa login dan melanjutkan ujian kembali.',
                      confirmLabel: 'Ya, Buka',
                      color: AppTheme.emerald,
                      onConfirm: () => _doAction('unlock-student',
                          studentId: sid,
                          successMsg: 'Kunci $nama dibuka'),
                    ),
                  ),
                if (st == 'mengerjakan') ...[
                  _actionBtn(
                    icon: Icons.lock_rounded,
                    label: 'Kunci',
                    color: const Color(0xFFDC2626),
                    onTap: () => _confirmStudentAction(
                      title: 'Kunci Siswa',
                      studentName: nama,
                      message:
                          'Siswa tidak akan bisa melanjutkan ujian sampai dibuka kuncinya.',
                      confirmLabel: 'Ya, Kunci',
                      color: const Color(0xFFDC2626),
                      onConfirm: () => _doAction('lock-student',
                          studentId: sid, successMsg: '$nama dikunci'),
                    ),
                  ),
                  _actionBtn(
                    icon: Icons.logout_rounded,
                    label: 'Logout',
                    color: AppTheme.accentAmber,
                    onTap: () => _confirmStudentAction(
                      title: 'Logout Paksa',
                      studentName: nama,
                      message:
                          'Siswa akan ter-logout tanpa dikunci dan tetap bisa login kembali.',
                      confirmLabel: 'Ya, Logout',
                      color: AppTheme.accentAmber,
                      onConfirm: () => _doAction('force-logout',
                          studentId: sid,
                          successMsg: '$nama di-logout paksa'),
                    ),
                  ),
                  _actionBtn(
                    icon: Icons.send_rounded,
                    label: 'Kumpulkan',
                    color: const Color(0xFF2563EB),
                    onTap: () => _confirmStudentAction(
                      title: 'Kumpulkan Paksa',
                      studentName: nama,
                      message:
                          'Jawaban siswa akan langsung dikumpulkan dan dinilai. Tidak bisa dibatalkan.',
                      confirmLabel: 'Ya, Kumpulkan',
                      color: const Color(0xFF2563EB),
                      onConfirm: () => _doAction('force-submit',
                          studentId: sid,
                          successMsg: 'Ujian $nama dikumpulkan paksa'),
                    ),
                  ),
                ],
                if (st == 'selesai')
                  _actionBtn(
                    icon: Icons.assessment_rounded,
                    label: 'Detail Hasil & Ujian Ulang',
                    color: AppTheme.indigo,
                    onTap: () => Navigator.of(context)
                        .push(
                          MaterialPageRoute<void>(
                            builder: (_) => DeltaStudentResultScreen(
                              sessionId: widget.sessionId,
                              studentId: sid,
                            ),
                          ),
                        )
                        .then((_) => _fetchMonitor(silent: true)),
                  ),
                _actionBtn(
                  icon: Icons.restart_alt_rounded,
                  label: 'Reset',
                  color: const Color(0xFFEA580C),
                  onTap: () => _confirmStudentAction(
                    title: 'Reset Siswa',
                    studentName: nama,
                    message:
                        'Status, jawaban, dan nilai siswa ini akan dihapus. Siswa harus mengerjakan ulang dari awal.',
                    confirmLabel: 'Ya, Reset',
                    color: const Color(0xFFEA580C),
                    onConfirm: () => _doAction('reset-student',
                        studentId: sid, successMsg: '$nama berhasil direset'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _actionBtn({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statTile(
    String label,
    String value,
    Color color,
    bool active,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            color: active ? color.withValues(alpha: 0.12) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? color : AppTheme.cardBorder,
              width: active ? 1.6 : 1,
            ),
          ),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metaPill(IconData icon, String text, {Color color = AppTheme.muted}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
