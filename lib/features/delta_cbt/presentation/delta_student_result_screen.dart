import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../sismik/data/sismik_repository.dart';
import '../../sismik/presentation/guru_bk_widgets.dart';
import '../data/delta_repository.dart';
import 'delta_print_student_result_screen.dart';
import 'widgets/question_html_view.dart';

String _fmtWibTime(dynamic raw) {
  if (raw == null) return '';
  final dt = DateTime.tryParse(raw.toString());
  if (dt == null) return '';
  return DateFormat('HH:mm:ss').format(dt.toLocal());
}

List<int> _parseIntList(dynamic raw) {
  if (raw == null) return const [];
  if (raw is List) {
    return raw.map(safeJsonInt).where((e) => e > 0).toList();
  }
  try {
    final decoded = jsonDecode(raw.toString());
    if (decoded is List) {
      return decoded.map(safeJsonInt).where((e) => e > 0).toList();
    }
  } catch (_) {}
  return const [];
}

Map<String, String> _parseStringMap(dynamic raw) {
  if (raw == null) return const {};
  if (raw is Map) {
    return raw.map((k, v) => MapEntry(k.toString(), (v ?? '').toString()));
  }
  try {
    final decoded = jsonDecode(raw.toString());
    if (decoded is Map) {
      return decoded.map((k, v) => MapEntry(k.toString(), (v ?? '').toString()));
    }
  } catch (_) {}
  return const {};
}

Future<void> showRealtimeJawabanModal({
  required BuildContext context,
  required WidgetRef ref,
  required int sessionId,
  required int studentId,
  required String studentName,
}) async {
  Timer? pollTimer;
  Map<String, dynamic>? data;
  bool loading = true;
  String? error;
  bool closed = false;
  bool started = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setModal) {
        Future<void> loadNow() async {
          try {
            final res = await ref
                .read(deltaRepositoryProvider)
                .fetchStudentSessionDetail(sessionId, studentId);
            if (!closed) {
              setModal(() {
                data = res;
                error = null;
                loading = false;
              });
            }
          } catch (e) {
            if (!closed) {
              setModal(() {
                error = e.toString();
                loading = false;
              });
            }
          }
        }

        if (!started) {
          started = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            loadNow();
            pollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
              loadNow();
            });
          });
        }

        final questions = safeJsonMapList(data?['questions']);
        final answersList = safeJsonMapList(data?['answers']);
        final Map<int, Map<String, dynamic>> answersMap = {};
        for (final a in answersList) {
          final qid = safeJsonInt(a['question_id']);
          if (qid > 0) answersMap[qid] = a;
        }
        final answeredCount = answersList
            .where((a) =>
                a['jawaban'] != null && a['jawaban'].toString().trim().isNotEmpty)
            .length;

        return Container(
          height: MediaQuery.of(ctx).size.height * 0.88,
          decoration: const BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(18, 14, 10, 12),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  border: Border(bottom: BorderSide(color: AppTheme.cardBorder)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.indigo.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.visibility_rounded,
                          color: AppTheme.indigo, size: 18),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  studentName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                    color: AppTheme.ink,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppTheme.emerald.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  'Realtime • 5d',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.emerald,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            loading
                                ? 'Memuat soal & jawaban...'
                                : questions.isNotEmpty
                                    ? '$answeredCount / ${questions.length} soal terjawab'
                                    : 'Belum ada soal dimuat peserta',
                            style: const TextStyle(
                                fontSize: 11.5, color: AppTheme.muted),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh_rounded, size: 20),
                      onPressed: loadNow,
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: loading
                    ? const Center(child: CircularProgressIndicator())
                    : error != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: EmptyModernState(
                                icon: Icons.error_outline_rounded,
                                title: 'Gagal memuat jawaban',
                                subtitle: error!,
                              ),
                            ),
                          )
                        : questions.isEmpty
                            ? const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(24),
                                  child: EmptyModernState(
                                    icon: Icons.inbox_rounded,
                                    title: 'Belum ada soal',
                                    subtitle:
                                        'Soal belum dimuat oleh peserta ini.',
                                  ),
                                ),
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.all(14),
                                itemCount: questions.length,
                                itemBuilder: (_, idx) {
                                  final q = questions[idx];
                                  final qid = safeJsonInt(q['id']);
                                  final ans = answersMap[qid];
                                  return _QuestionAnswerCard(
                                    index: idx,
                                    question: q,
                                    answer: ans,
                                  );
                                },
                              ),
              ),
            ],
          ),
        );
      },
    ),
  ).whenComplete(() {
    closed = true;
    pollTimer?.cancel();
  });
}

class DeltaStudentResultScreen extends ConsumerStatefulWidget {
  const DeltaStudentResultScreen({
    super.key,
    required this.sessionId,
    required this.studentId,
  });

  final int sessionId;
  final int studentId;

  @override
  ConsumerState<DeltaStudentResultScreen> createState() =>
      _DeltaStudentResultScreenState();
}

class _DeltaStudentResultScreenState
    extends ConsumerState<DeltaStudentResultScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;
  int _activeTab = 0;
  String _qFilter = 'all';
  int _currentIndex = 0;
  bool _slideForward = true;
  bool _busy = false;
  String _scoreSource = 'attempt_1';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(deltaRepositoryProvider)
          .fetchStudentSessionDetail(widget.sessionId, widget.studentId);
      if (mounted) {
        final result = safeJsonMap(res['result']);
        setState(() {
          _data = res;
          if ((result['score_source'] ?? '').toString().isNotEmpty) {
            _scoreSource = result['score_source'].toString();
          }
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

  void _snack(String msg, {bool ok = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: ok ? AppTheme.emerald : const Color(0xFFDC2626),
      ),
    );
  }

  Future<void> _recalculate() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hitung Ulang Nilai'),
        content: const Text(
            'Nilai siswa akan dihitung ulang berdasarkan jawaban tersimpan.'),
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
    if (confirm != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(deltaRepositoryProvider).postSessionAction(
            widget.sessionId,
            'recalculate',
            studentId: widget.studentId,
          );
      _snack('Nilai berhasil dihitung ulang');
      await _load();
    } catch (e) {
      _snack('Gagal menghitung ulang: $e', ok: false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createRetake() async {
    bool useNewToken = false;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Buat Ujian Ulang'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                  'Jawaban saat ini akan di-backup dan siswa direset untuk ujian ulang.'),
              const SizedBox(height: 10),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: useNewToken,
                onChanged: (v) => setDlg(() => useNewToken = v == true),
                title: const Text('Gunakan token baru untuk ujian ulang',
                    style: TextStyle(fontSize: 13)),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Batal')),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Buat Ujian Ulang')),
          ],
        ),
      ),
    );
    if (confirm != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(deltaRepositoryProvider).postSessionAction(
            widget.sessionId,
            'create-retake',
            studentId: widget.studentId,
            body: {'use_new_token': useNewToken},
          );
      _snack('Ujian ulang berhasil dibuat');
      await _load();
    } catch (e) {
      _snack('Gagal membuat ujian ulang: $e', ok: false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendToSismik(List<Map<String, dynamic>> scoredAttempts) async {
    String selectedSource = _scoreSource;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Kirim Nilai ke SISMIK'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                  'Nilai terpilih akan dikirim ke tabel penilaian SISMIK.'),
              if (scoredAttempts.length > 1) ...[
                const SizedBox(height: 12),
                const Text('Sumber Nilai:',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                const SizedBox(height: 6),
                RadioGroup<String>(
                  groupValue: selectedSource,
                  onChanged: (v) {
                    if (v != null) setDlg(() => selectedSource = v);
                  },
                  child: Column(
                    children: [
                      ...scoredAttempts.map((a) {
                        final numAtt = safeJsonInt(a['num']);
                        final srcKey = 'attempt_$numAtt';
                        return RadioListTile<String>(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: srcKey,
                          title: Text(
                              'Percobaan $numAtt (Skor: ${a['skor']})',
                              style: const TextStyle(fontSize: 12.5)),
                        );
                      }),
                      const RadioListTile<String>(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: 'highest',
                        title: Text('Nilai Tertinggi',
                            style: TextStyle(fontSize: 12.5)),
                      ),
                      const RadioListTile<String>(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: 'average',
                        title: Text('Rata-rata Semua Percobaan',
                            style: TextStyle(fontSize: 12.5)),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Batal')),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Ya, Kirim')),
          ],
        ),
      ),
    );
    if (confirm != true) return;
    setState(() => _busy = true);
    try {
      final repo = ref.read(deltaRepositoryProvider);
      await repo.postSessionAction(
        widget.sessionId,
        'set-score-source',
        studentId: widget.studentId,
        body: {'score_source': selectedSource},
      );
      await repo.sendStudentScoreToSismik(widget.sessionId, widget.studentId);
      _snack('Nilai berhasil dikirim ke SISMIK');
      await _load();
    } catch (e) {
      _snack('Gagal mengirim ke SISMIK: $e', ok: false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final student = safeJsonMap(_data?['student']);
    final session = safeJsonMap(_data?['session']);
    final result = _data?['result'] is Map ? safeJsonMap(_data?['result']) : null;
    final questions = safeJsonMapList(_data?['questions']);
    final answersList = safeJsonMapList(_data?['answers']);
    final Map<int, Map<String, dynamic>> answersMap = {};
    for (final a in answersList) {
      final qid = safeJsonInt(a['question_id']);
      if (qid > 0) answersMap[qid] = a;
    }

    final retakes = safeJsonMapList(_data?['retakes'])
      ..sort((a, b) => safeJsonInt(a['attempt_number'])
          .compareTo(safeJsonInt(b['attempt_number'])));
    final passingGrade = _data?['passingGrade'] != null
        ? double.tryParse(_data!['passingGrade'].toString()) ?? 70.0
        : 70.0;

    final List<({String label, dynamic score, List<Map<String, dynamic>> qs, Map<int, Map<String, dynamic>> ans})> tabs = [];
    if (retakes.isEmpty && questions.isNotEmpty) {
      tabs.add((
        label: 'Percobaan 1',
        score: result?['skor'],
        qs: questions,
        ans: answersMap,
      ));
    }
    final maxAttemptNum = retakes.isEmpty
        ? 0
        : retakes
            .map((r) => safeJsonInt(r['attempt_number']))
            .reduce((a, b) => a > b ? a : b);

    final Map<int, Map<String, dynamic>> qById = {
      for (final q in questions) safeJsonInt(q['id']): q,
    };

    for (final rt in retakes) {
      final rtAnsList = safeJsonMapList(rt['answers']);
      final Map<int, Map<String, dynamic>> rtAnsMap = {};
      for (final a in rtAnsList) {
        final qid = safeJsonInt(a['question_id']);
        if (qid > 0) rtAnsMap[qid] = a;
      }
      final attNum = safeJsonInt(rt['attempt_number']);
      final isLatest = attNum == maxAttemptNum;
      List<Map<String, dynamic>> tabQs = questions;
      Map<int, Map<String, dynamic>> tabAs = answersMap;
      if (rtAnsMap.isNotEmpty) {
        tabQs = rtAnsList
            .map((a) {
              if (a['question'] is Map) return safeJsonMap(a['question']);
              return qById[safeJsonInt(a['question_id'])];
            })
            .whereType<Map<String, dynamic>>()
            .toList();
        tabAs = rtAnsMap;
      } else if (isLatest) {
        tabQs = questions;
        tabAs = answersMap;
      }
      final rtRes = rt['result'] is Map ? safeJsonMap(rt['result']) : null;
      tabs.add((
        label: 'Percobaan $attNum',
        score: rtRes?['skor'],
        qs: tabQs,
        ans: tabAs,
      ));
    }
    if (tabs.isEmpty) {
      tabs.add((label: 'Percobaan 1', score: result?['skor'], qs: const [], ans: const {}));
    }

    final safeTabIndex = _activeTab < tabs.length ? _activeTab : 0;
    final currentTab = tabs[safeTabIndex];
    final tabQs = currentTab.qs;
    final tabAs = currentTab.ans;

    final benarCount =
        tabQs.where((q) => tabAs[safeJsonInt(q['id'])]?['is_correct'] == true).length;
    final sebagianCount = tabQs.where((q) {
      final a = tabAs[safeJsonInt(q['id'])];
      final sk = double.tryParse((a?['skor'] ?? '0').toString()) ?? 0;
      return a?['is_correct'] == false && sk > 0;
    }).length;
    final salahCount = tabQs.where((q) {
      final a = tabAs[safeJsonInt(q['id'])];
      final sk = double.tryParse((a?['skor'] ?? '0').toString()) ?? 0;
      return a?['is_correct'] == false && sk <= 0;
    }).length;
    final kosongCount = tabQs.where((q) {
      final a = tabAs[safeJsonInt(q['id'])];
      return a == null ||
          a['jawaban'] == null ||
          a['jawaban'].toString().isEmpty;
    }).length;

    final filteredQs = _qFilter == 'all'
        ? tabQs
        : tabQs.where((q) {
            final a = tabAs[safeJsonInt(q['id'])];
            final sk = double.tryParse((a?['skor'] ?? '0').toString()) ?? 0;
            if (_qFilter == 'benar') return a?['is_correct'] == true;
            if (_qFilter == 'sebagian') return a?['is_correct'] == false && sk > 0;
            if (_qFilter == 'salah') return a?['is_correct'] == false && sk <= 0;
            return a == null ||
                a['jawaban'] == null ||
                a['jawaban'].toString().isEmpty;
          }).toList();

    final scoredAttempts = retakes
        .where((r) => r['result'] is Map)
        .map((r) => {
              'num': safeJsonInt(r['attempt_number']),
              'skor': safeJsonMap(r['result'])['skor'],
            })
        .toList();
    if (scoredAttempts.isEmpty && result != null) {
      scoredAttempts.add({'num': 1, 'skor': result['skor']});
    }

    final appliedScore =
        double.tryParse((result?['skor'] ?? '').toString());
    final lulus = appliedScore != null && appliedScore >= passingGrade;

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: (student['nama'] ?? 'Detail Hasil Siswa').toString(),
        subtitle:
            '${student['nisn'] ?? '-'} • ${student['kelas'] ?? '-'} • ${session['nama_sesi'] ?? ''}',
        gradient: AppTheme.deltaGradient,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            onPressed: _load,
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
                        title: 'Gagal memuat detail siswa',
                        subtitle: _error!,
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
                    children: [
                      if (result != null)
                        ModernCard(
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Nilai Akhir Sesi',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.muted,
                                          fontWeight: FontWeight.w600),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      appliedScore != null
                                          ? '${appliedScore.toStringAsFixed(1)}%'
                                          : '-',
                                      style: TextStyle(
                                        fontSize: 30,
                                        fontWeight: FontWeight.w900,
                                        color: lulus
                                            ? AppTheme.emerald
                                            : const Color(0xFFDC2626),
                                      ),
                                    ),
                                    Text(
                                      '${result['dijawab'] ?? 0}/${result['total_soal'] ?? 0} soal dijawab',
                                      style: const TextStyle(
                                          fontSize: 12, color: AppTheme.muted),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: (lulus
                                          ? AppTheme.emerald
                                          : const Color(0xFFDC2626))
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  lulus ? 'LULUS' : 'TIDAK LULUS',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11.5,
                                    color: lulus
                                        ? AppTheme.emerald
                                        : const Color(0xFFDC2626),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              _buildResultActionMenu(
                                scoredAttempts,
                                tabQs: tabQs,
                                tabAs: tabAs,
                                attemptLabel: currentTab.label,
                                attemptScore: currentTab.score,
                              ),
                            ],
                          ),
                        )
                      else
                        Align(
                          alignment: Alignment.centerRight,
                          child: _buildResultActionMenu(
                            scoredAttempts,
                            tabQs: tabQs,
                            tabAs: tabAs,
                            attemptLabel: currentTab.label,
                            attemptScore: currentTab.score,
                          ),
                        ),
                      if (tabs.length > 1) ...[
                        const SizedBox(height: 12),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: List.generate(tabs.length, (i) {
                              final t = tabs[i];
                              final sel = i == safeTabIndex;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  selected: sel,
                                  label: Text(
                                    t.score != null
                                        ? '${t.label} (${t.score})'
                                        : t.label,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  onSelected: (_) => setState(() {
                                    _activeTab = i;
                                    _currentIndex = 0;
                                  }),
                                ),
                              );
                            }),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _filterChip('all', 'Semua (${tabQs.length})'),
                            _filterChip('benar', 'Benar ($benarCount)'),
                            if (sebagianCount > 0)
                              _filterChip(
                                  'sebagian', 'Sebagian ($sebagianCount)'),
                            _filterChip('salah', 'Salah ($salahCount)'),
                            _filterChip('kosong', 'Kosong ($kosongCount)'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (filteredQs.isEmpty)
                        const EmptyModernState(
                          icon: Icons.filter_none_rounded,
                          title: 'Tidak ada butir soal',
                          subtitle: 'Tidak ada soal pada filter ini.',
                        )
                      else
                        Builder(builder: (_) {
                          final safeQIndex =
                              _currentIndex.clamp(0, filteredQs.length - 1);
                          final q = filteredQs[safeQIndex];
                          final qid = safeJsonInt(q['id']);
                          final origIdx = tabQs.indexOf(q);
                          return Column(
                            children: [
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 240),
                                switchInCurve: Curves.easeOutCubic,
                                switchOutCurve: Curves.easeInCubic,
                                transitionBuilder: (child, anim) =>
                                    FadeTransition(
                                  opacity: anim,
                                  child: SlideTransition(
                                    position: Tween<Offset>(
                                      begin: Offset(
                                          _slideForward ? 0.05 : -0.05, 0),
                                      end: Offset.zero,
                                    ).animate(anim),
                                    child: child,
                                  ),
                                ),
                                child: _QuestionAnswerCard(
                                  key: ValueKey('qa_${qid}_$safeTabIndex'),
                                  index: origIdx >= 0 ? origIdx : safeQIndex,
                                  question: q,
                                  answer: tabAs[qid],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border:
                                      Border.all(color: AppTheme.cardBorder),
                                ),
                                child: Row(
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: safeQIndex > 0
                                          ? () => setState(() {
                                                _slideForward = false;
                                                _currentIndex = safeQIndex - 1;
                                              })
                                          : null,
                                      icon: const Icon(
                                          Icons.chevron_left_rounded,
                                          size: 18),
                                      label: const Text('Sebelumnya',
                                          style: TextStyle(fontSize: 12)),
                                    ),
                                    const Spacer(),
                                    InkWell(
                                      borderRadius: BorderRadius.circular(10),
                                      onTap: () => _openQuestionJumpModal(
                                        filteredQs: filteredQs,
                                        tabQs: tabQs,
                                        tabAs: tabAs,
                                        currentIdx: safeQIndex,
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 7),
                                        decoration: BoxDecoration(
                                          color: AppTheme.indigo
                                              .withValues(alpha: 0.10),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.menu_rounded,
                                                size: 16,
                                                color: AppTheme.indigo),
                                            const SizedBox(width: 6),
                                            Text(
                                              '${safeQIndex + 1} / ${filteredQs.length}',
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w800,
                                                color: AppTheme.indigo,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    FilledButton.icon(
                                      onPressed:
                                          safeQIndex < filteredQs.length - 1
                                              ? () => setState(() {
                                                    _slideForward = true;
                                                    _currentIndex =
                                                        safeQIndex + 1;
                                                  })
                                              : null,
                                      icon: const Icon(
                                          Icons.chevron_right_rounded,
                                          size: 18),
                                      label: const Text('Selanjutnya',
                                          style: TextStyle(fontSize: 12)),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        }),
                    ],
                  ),
      ),
    );
  }

  Widget _buildResultActionMenu(
    List<Map<String, dynamic>> scoredAttempts, {
    required List<Map<String, dynamic>> tabQs,
    required Map<int, Map<String, dynamic>> tabAs,
    required String attemptLabel,
    dynamic attemptScore,
  }) {
    return PopupMenuButton<String>(
      tooltip: 'Aksi Hasil Siswa',
      enabled: !_busy,
      icon: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: AppTheme.indigo.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(Icons.menu_rounded, size: 18, color: AppTheme.indigo),
      ),
      onSelected: (val) {
        if (val == 'print' && _data != null) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => DeltaPrintStudentResultScreen(
                data: _data!,
                questions: tabQs,
                answersMap: tabAs,
                attemptLabel: attemptLabel,
                attemptScore: attemptScore,
              ),
            ),
          );
        } else if (val == 'recalc') {
          _recalculate();
        } else if (val == 'retake') {
          _createRetake();
        } else if (val == 'sismik') {
          _sendToSismik(scoredAttempts);
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: 'print',
          child: Row(
            children: [
              Icon(Icons.print_rounded, size: 18, color: Color(0xFFDC2626)),
              SizedBox(width: 10),
              Text('Cetak Hasil / PDF'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'recalc',
          child: Row(
            children: [
              Icon(Icons.calculate_rounded, size: 18, color: AppTheme.indigo),
              SizedBox(width: 10),
              Text('Hitung Ulang Nilai'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'retake',
          child: Row(
            children: [
              Icon(Icons.replay_rounded, size: 18, color: AppTheme.accentAmber),
              SizedBox(width: 10),
              Text('Buat Ujian Ulang'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'sismik',
          child: Row(
            children: [
              Icon(Icons.send_rounded, size: 18, color: AppTheme.emerald),
              SizedBox(width: 10),
              Text('Kirim ke SISMIK'),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openQuestionJumpModal({
    required List<Map<String, dynamic>> filteredQs,
    required List<Map<String, dynamic>> tabQs,
    required Map<int, Map<String, dynamic>> tabAs,
    required int currentIdx,
  }) async {
    await showBkFormModal<void>(
      context: context,
      title: 'Pilih Nomor Soal',
      subtitle: 'Ketuk nomor soal untuk langsung melompat',
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: filteredQs.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 5,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.15,
        ),
        itemBuilder: (ctx, i) {
          final q = filteredQs[i];
          final qid = safeJsonInt(q['id']);
          final a = tabAs[qid];
          final hasAns = a != null &&
              a['jawaban'] != null &&
              a['jawaban'].toString().trim().isNotEmpty;
          final isCorrect = a?['is_correct'];
          final sk = double.tryParse((a?['skor'] ?? '0').toString()) ?? 0;

          Color bg = AppTheme.surface;
          Color fg = AppTheme.muted;
          if (hasAns) {
            if (isCorrect == true) {
              bg = AppTheme.emerald.withValues(alpha: 0.14);
              fg = AppTheme.emerald;
            } else if (isCorrect == false && sk > 0) {
              bg = AppTheme.accentAmber.withValues(alpha: 0.14);
              fg = AppTheme.accentAmber;
            } else if (isCorrect == false) {
              bg = const Color(0xFFDC2626).withValues(alpha: 0.12);
              fg = const Color(0xFFDC2626);
            } else {
              bg = AppTheme.indigo.withValues(alpha: 0.12);
              fg = AppTheme.indigo;
            }
          }
          final active = i == currentIdx;
          final origIdx = tabQs.indexOf(q);
          final dispNum = origIdx >= 0 ? origIdx + 1 : i + 1;

          return InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () {
              setState(() => _currentIndex = i);
              Navigator.of(ctx).pop();
            },
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? AppTheme.indigo : bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: active ? AppTheme.indigo : fg.withValues(alpha: 0.35),
                  width: active ? 2 : 1,
                ),
              ),
              child: Text(
                '$dispNum',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: active ? Colors.white : fg,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _filterChip(String key, String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        selected: _qFilter == key,
        label: Text(label, style: const TextStyle(fontSize: 12)),
        onSelected: (_) => setState(() {
          _qFilter = key;
          _currentIndex = 0;
        }),
      ),
    );
  }
}

class _QuestionAnswerCard extends StatelessWidget {
  const _QuestionAnswerCard({
    super.key,
    required this.index,
    required this.question,
    required this.answer,
  });

  final int index;
  final Map<String, dynamic> question;
  final Map<String, dynamic>? answer;

  @override
  Widget build(BuildContext context) {
    final tipe = (question['tipe'] ?? 'multiple_choice').toString();
    final options = safeJsonMapList(question['options']);
    final rawAns = answer?['jawaban']?.toString() ?? '';
    final hasAns = rawAns.trim().isNotEmpty;
    final isCorrect = answer?['is_correct'];
    final waktu = _fmtWibTime(answer?['updated_at']);

    Color badgeColor = AppTheme.muted;
    String badgeText = 'Belum Dijawab';
    if (hasAns) {
      if (isCorrect == true) {
        badgeColor = AppTheme.emerald;
        badgeText = 'Benar';
      } else if (isCorrect == false) {
        final sk = double.tryParse((answer?['skor'] ?? '0').toString()) ?? 0;
        if (sk > 0) {
          badgeColor = AppTheme.accentAmber;
          badgeText = 'Sebagian ($sk)';
        } else {
          badgeColor = const Color(0xFFDC2626);
          badgeText = 'Salah';
        }
      } else {
        badgeColor = AppTheme.indigo;
        badgeText = 'Terjawab';
      }
    }

    final pickedMulti =
        tipe == 'multiple_answer' ? _parseIntList(rawAns) : const <int>[];
    final matchingPairs =
        tipe == 'matching' ? _parseStringMap(rawAns) : const <String, String>{};

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: const BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
              border: Border(bottom: BorderSide(color: AppTheme.cardBorder)),
            ),
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  tipe.replaceAll('_', ' '),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.muted,
                  ),
                ),
                const Spacer(),
                if (waktu.isNotEmpty) ...[
                  Text(
                    waktu,
                    style: const TextStyle(fontSize: 10.5, color: AppTheme.muted),
                  ),
                  const SizedBox(width: 6),
                ],
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: badgeColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SmartHtmlText(
                  html: (question['pertanyaan'] ?? '-').toString(),
                  fontSize: 13.5,
                  minHeight: 40,
                ),
                const SizedBox(height: 8),
                if (tipe == 'multiple_choice' || tipe == 'true_false')
                  ...options.map((opt) {
                    final oid = safeJsonInt(opt['id']);
                    final picked = rawAns == oid.toString();
                    final keyOpt =
                        opt['is_correct'] == true || opt['is_correct'] == 1;
                    return _optionTile(
                      html: (opt['teks_opsi'] ?? '-').toString(),
                      picked: picked,
                      isKey: keyOpt,
                    );
                  })
                else if (tipe == 'multiple_answer')
                  ...options.map((opt) {
                    final oid = safeJsonInt(opt['id']);
                    final picked = pickedMulti.contains(oid);
                    final keyOpt =
                        opt['is_correct'] == true || opt['is_correct'] == 1;
                    return _optionTile(
                      html: (opt['teks_opsi'] ?? '-').toString(),
                      picked: picked,
                      isKey: keyOpt,
                    );
                  })
                else if (tipe == 'matching')
                  ...options.map((opt) {
                    final oid = safeJsonInt(opt['id']).toString();
                    final ansPair = matchingPairs[oid] ?? '';
                    final expected = (opt['teks_pasangan'] ?? '').toString();
                    final okPair = ansPair.isNotEmpty && ansPair == expected;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: ansPair.isEmpty
                            ? AppTheme.surface
                            : (okPair
                                ? AppTheme.emerald.withValues(alpha: 0.10)
                                : const Color(0xFFDC2626)
                                    .withValues(alpha: 0.08)),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: ansPair.isEmpty
                              ? AppTheme.cardBorder
                              : (okPair
                                  ? AppTheme.emerald
                                  : const Color(0xFFDC2626)),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _SmartHtmlText(
                              html: (opt['teks_opsi'] ?? '-').toString(),
                              fontSize: 12.5,
                              minHeight: 28,
                            ),
                          ),
                          const Icon(Icons.arrow_forward_rounded,
                              size: 16, color: AppTheme.muted),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              ansPair.isEmpty ? '-' : ansPair,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: ansPair.isEmpty
                                    ? AppTheme.muted
                                    : (okPair
                                        ? AppTheme.emerald
                                        : const Color(0xFFDC2626)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  })
                else
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.indigo.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: AppTheme.indigo.withValues(alpha: 0.2)),
                    ),
                    child: Text(
                      hasAns ? rawAns : 'Belum dijawab',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontStyle: hasAns ? FontStyle.normal : FontStyle.italic,
                        color: hasAns ? AppTheme.ink : AppTheme.muted,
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

  Widget _optionTile({
    required String html,
    required bool picked,
    required bool isKey,
  }) {
    Color bg = AppTheme.surface;
    Color border = AppTheme.cardBorder;
    if (picked && isKey) {
      bg = AppTheme.emerald.withValues(alpha: 0.14);
      border = AppTheme.emerald;
    } else if (picked && !isKey) {
      bg = const Color(0xFFDC2626).withValues(alpha: 0.10);
      border = const Color(0xFFDC2626);
    } else if (isKey) {
      bg = AppTheme.emerald.withValues(alpha: 0.07);
      border = AppTheme.emerald.withValues(alpha: 0.5);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(
            picked
                ? (isKey ? Icons.check_circle_rounded : Icons.cancel_rounded)
                : (isKey
                    ? Icons.check_circle_outline_rounded
                    : Icons.radio_button_unchecked_rounded),
            size: 18,
            color: picked
                ? (isKey ? AppTheme.emerald : const Color(0xFFDC2626))
                : (isKey ? AppTheme.emerald : AppTheme.muted),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _SmartHtmlText(
              html: html,
              fontSize: 12.5,
              minHeight: 26,
            ),
          ),
          if (picked)
            Container(
              margin: const EdgeInsets.only(left: 6),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: (isKey ? AppTheme.emerald : const Color(0xFFDC2626))
                    .withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'Dipilih',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: isKey ? AppTheme.emerald : const Color(0xFFDC2626),
                ),
              ),
            ),
          if (isKey)
            Container(
              margin: const EdgeInsets.only(left: 4),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppTheme.emerald.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'Kunci',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.emerald,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SmartHtmlText extends StatelessWidget {
  const _SmartHtmlText({
    required this.html,
    required this.fontSize,
    required this.minHeight,
  });

  final String html;
  final double fontSize;
  final double minHeight;

  static final _complexPattern = RegExp(
    r'(\$|\\\(|\\\[|\\frac|\\sqrt|<\s*(img|svg|table|math|iframe|sub|sup|ul|ol|blockquote|pre)\b|style\s*=)',
    caseSensitive: false,
  );

  static String _toPlainText(String raw) {
    var s = raw
        .replaceAll(RegExp(r'<\s*br\s*/?\s*>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</\s*(p|div|h[1-6])\s*>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&ldquo;', '“')
        .replaceAll('&rdquo;', '”')
        .replaceAll('&lsquo;', '‘')
        .replaceAll('&rsquo;', '’')
        .replaceAll('&ndash;', '–')
        .replaceAll('&mdash;', '—')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
    return s.isEmpty ? '-' : s;
  }

  @override
  Widget build(BuildContext context) {
    if (!_complexPattern.hasMatch(html)) {
      return Text(
        _toPlainText(html),
        style: TextStyle(
          fontSize: fontSize,
          height: 1.5,
          color: AppTheme.ink,
        ),
      );
    }
    return QuestionHtmlView(htmlContent: html, minHeight: minHeight);
  }
}
