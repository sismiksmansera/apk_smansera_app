import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/api_config.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/sync/sync_engine.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/delta_repository.dart';
import '../data/exam_security_service.dart';
import 'widgets/question_html_view.dart';

class StudentExamRunnerScreen extends ConsumerStatefulWidget {
  const StudentExamRunnerScreen({
    super.key,
    required this.sessionId,
    required this.title,
    this.sessionToken,
  });

  final int sessionId;
  final String title;
  final String? sessionToken;

  @override
  ConsumerState<StudentExamRunnerScreen> createState() =>
      _StudentExamRunnerScreenState();
}

class _StudentExamRunnerScreenState
    extends ConsumerState<StudentExamRunnerScreen> with WidgetsBindingObserver {
  final _security = ExamSecurityService();
  final _essayCtrl = TextEditingController();

  bool _loading = true;
  bool _submitting = false;
  String? _error;
  List<Map<String, dynamic>> _questions = [];
  Map<int, String> _answers = {};
  Set<int> _flagged = {};
  int _currentIndex = 0;
  int _remainingSeconds = 0;
  int _violations = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _security.enableSecureMode();
    _initExam();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _essayCtrl.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _security.disableSecureMode();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && !_loading && !_submitting) {
      _violations++;
      if (_violations >= 3) {
        ref.read(deltaRepositoryProvider).lockStudentExam(widget.sessionId);
        if (mounted) {
          showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (_) => AlertDialog(
              title: const Text('Ujian Dikunci'),
              content: const Text(
                'Anda meninggalkan layar ujian melebihi batas (3×). Hubungi pengawas untuk membuka kembali.',
              ),
              actions: [
                FilledButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    Navigator.of(context).pop();
                  },
                  child: const Text('Keluar'),
                ),
              ],
            ),
          );
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: Text(
              'Peringatan ($_violations/3): Dilarang berpindah aplikasi saat ujian berlangsung!',
            ),
          ),
        );
      }
    }
  }

  Future<void> _initExam() async {
    try {
      final repo = ref.read(deltaRepositoryProvider);
      final packet = await repo.prefetchExamPacket(
        sessionId: widget.sessionId,
        sessionToken: widget.sessionToken,
      );
      if (packet['success'] != true) {
        setState(() {
          _error = packet['error']?.toString() ??
              packet['message']?.toString() ??
              'Gagal memuat soal ujian.';
          _loading = false;
        });
        return;
      }

      final rawQ = (packet['questions'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final serverAnswers = (packet['answers'] as Map<String, dynamic>?) ?? const {};
      final localState = await repo.loadLocalExamAnswers(widget.sessionId);

      final mergedAnswers = <int, String>{};
      for (final e in serverAnswers.entries) {
        final qid = int.tryParse(e.key);
        if (qid != null && e.value != null) {
          mergedAnswers[qid] = e.value.toString();
        }
      }
      mergedAnswers.addAll(localState.answers);

      final rem = (packet['remaining'] as num?)?.toInt() ?? 3600;
      setState(() {
        _questions = rawQ;
        _answers = mergedAnswers;
        _flagged = localState.flagged;
        _remainingSeconds = rem > 0 ? rem : 0;
        _loading = false;
      });
      _syncEssayController();
      _startTimer();
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_remainingSeconds <= 1) {
        t.cancel();
        _submitExam(autoSubmit: true);
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  void _syncEssayController() {
    if (_questions.isEmpty) return;
    final qid = (_questions[_currentIndex]['id'] as num).toInt();
    _essayCtrl.text = _answers[qid] ?? '';
  }

  Future<void> _setAnswer(int questionId, String jawaban) async {
    setState(() => _answers[questionId] = jawaban);
    final repo = ref.read(deltaRepositoryProvider);
    await repo.saveLocalExamAnswers(widget.sessionId, _answers, _flagged);
    await repo.saveOrQueueAnswer(
      sessionId: widget.sessionId,
      questionId: questionId,
      jawaban: jawaban,
      isFlagged: _flagged.contains(questionId),
      sessionToken: widget.sessionToken,
    );
  }

  Future<void> _toggleFlag(int questionId) async {
    setState(() {
      if (_flagged.contains(questionId)) {
        _flagged.remove(questionId);
      } else {
        _flagged.add(questionId);
      }
    });
    await ref
        .read(deltaRepositoryProvider)
        .saveLocalExamAnswers(widget.sessionId, _answers, _flagged);
  }

  Future<void> _submitExam({bool autoSubmit = false}) async {
    if (_submitting) return;
    setState(() => _submitting = true);

    final online = await ref.read(connectivityServiceProvider).isOnline();
    if (!online) {
      await ref.read(syncEngineProvider.notifier).enqueue(
        service: BackendService.delta,
        method: 'POST',
        endpoint: '/student/exam/${widget.sessionId}/submit',
        payload: const {},
        entityKey: 'delta_submit:${widget.sessionId}',
        priority: 2,
      );
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Menunggu Koneksi untuk Kirim Jawaban. Jawaban tersimpan aman di perangkat.',
            ),
          ),
        );
      }
      return;
    }

    try {
      final res = await ref.read(deltaRepositoryProvider).flushAndSubmitExam(
            sessionId: widget.sessionId,
            answers: _answers,
            flagged: _flagged,
            sessionToken: widget.sessionToken,
          );
      if (mounted) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => AlertDialog(
            title: Text(autoSubmit ? 'Waktu Habis' : 'Ujian Selesai'),
            content: Text(
              res['message']?.toString() ?? 'Jawaban berhasil dikirim ke server.',
            ),
            actions: [
              FilledButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).pop();
                },
                child: const Text('Kembali'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  String _formatDuration(int totalSec) {
    final h = (totalSec ~/ 3600).toString().padLeft(2, '0');
    final m = ((totalSec % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AuroraGlassAppBar(
          title: widget.title,
          gradient: AppTheme.deltaGradient,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null || _questions.isEmpty) {
      return Scaffold(
        appBar: AuroraGlassAppBar(
          title: widget.title,
          gradient: AppTheme.deltaGradient,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(_error ?? 'Tidak ada soal pada sesi ini.'),
          ),
        ),
      );
    }

    final q = _questions[_currentIndex];
    final qid = (q['id'] as num).toInt();
    final tipe = q['tipe']?.toString() ?? 'multiple_choice';
    final soalHtml = q['pertanyaan']?.toString() ?? q['soal']?.toString() ?? '';
    final options = (q['options'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final currentAnswer = _answers[qid] ?? '';
    final isFlagged = _flagged.contains(qid);

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Soal ${_currentIndex + 1} / ${_questions.length}',
        subtitle: widget.title,
        gradient: AppTheme.deltaGradient,
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: _remainingSeconds < 300
                  ? const Color(0xFFEF4444).withValues(alpha: 0.28)
                  : Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.28),
              ),
            ),
            child: Text(
              _formatDuration(_remainingSeconds),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.04, 0),
              end: Offset.zero,
            ).animate(anim),
            child: child,
          ),
        ),
        child: ListView(
          key: ValueKey<int>(qid),
          padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Chip(label: Text('Soal ${_currentIndex + 1}')),
              const Spacer(),
              FilterChip(
                selected: isFlagged,
                label: const Text('Ragu-ragu'),
                onSelected: (_) => _toggleFlag(qid),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: QuestionHtmlView(htmlContent: soalHtml),
            ),
          ),
          const SizedBox(height: 12),
          if (options.isNotEmpty)
            ...options.asMap().entries.map((entry) {
              final opt = entry.value;
              final optId = opt['id']?.toString() ?? '';
              final optHtml = opt['teks_opsi']?.toString() ?? opt['teks']?.toString() ?? '';
              final isSelected = tipe == 'multiple_answer'
                  ? currentAnswer.split(',').contains(optId)
                  : currentAnswer == optId;

              return Card(
                color: isSelected ? Colors.indigo.shade50 : Colors.white,
                margin: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    if (tipe == 'multiple_answer') {
                      final set = currentAnswer
                          .split(',')
                          .where((e) => e.isNotEmpty)
                          .toSet();
                      if (set.contains(optId)) {
                        set.remove(optId);
                      } else {
                        set.add(optId);
                      }
                      _setAnswer(qid, set.join(','));
                    } else {
                      _setAnswer(qid, optId);
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          isSelected
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: isSelected ? Colors.indigo : Colors.grey,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: QuestionHtmlView(htmlContent: optHtml, minHeight: 36),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            })
          else
            TextField(
              controller: _essayCtrl,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Jawaban Anda',
                hintText: 'Ketik jawaban di sini...',
              ),
              onChanged: (val) => _setAnswer(qid, val),
            ),
        ],
      ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              OutlinedButton(
                onPressed: _currentIndex > 0
                    ? () {
                        setState(() => _currentIndex--);
                        _syncEssayController();
                      }
                    : null,
                child: const Text('Sebelumnya'),
              ),
              const Spacer(),
              if (_currentIndex < _questions.length - 1)
                FilledButton(
                  onPressed: () {
                    setState(() => _currentIndex++);
                    _syncEssayController();
                  },
                  child: const Text('Berikutnya'),
                )
              else
                FilledButton.icon(
                  onPressed: _submitting ? null : () => _submitExam(),
                  icon: const Icon(Icons.send),
                  label: Text(_submitting ? 'Mengirim...' : 'Selesai Ujian'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
