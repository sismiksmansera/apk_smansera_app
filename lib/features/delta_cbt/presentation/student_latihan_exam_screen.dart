import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../sismik/data/sismik_repository.dart';
import '../../sismik/presentation/guru_bk_widgets.dart';
import '../data/delta_repository.dart';
import 'widgets/question_html_view.dart';

enum _LatihanPhase { loading, info, preparing, exam, result, review, error }

class StudentLatihanExamScreen extends ConsumerStatefulWidget {
  const StudentLatihanExamScreen({
    super.key,
    required this.sessionId,
    required this.initialTitle,
    this.apiPath = '/auth/guest/latihan/harian',
  });

  final int sessionId;
  final String initialTitle;
  final String apiPath;

  @override
  ConsumerState<StudentLatihanExamScreen> createState() =>
      _StudentLatihanExamScreenState();
}

class _StudentLatihanExamScreenState
    extends ConsumerState<StudentLatihanExamScreen> {
  _LatihanPhase _phase = _LatihanPhase.loading;
  String _errorMsg = '';
  Map<String, dynamic> _session = const {};
  List<Map<String, dynamic>> _categories = const [];
  List<Map<String, dynamic>> _questions = const [];
  final Map<int, dynamic> _answers = {};
  final Set<int> _checkedIndices = {};
  final Map<int, Map<String, dynamic>> _klaimByQid = {};

  int _currentIdx = 0;
  final ValueNotifier<int> _remainingNotifier = ValueNotifier<int>(0);
  Timer? _timer;
  String _reviewFilter = 'all';

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _remainingNotifier.dispose();
    super.dispose();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _phase = _LatihanPhase.loading;
      _errorMsg = '';
    });
    try {
      final data = await ref
          .read(deltaRepositoryProvider)
          .fetchLatihanSessionDetail(widget.sessionId, apiPath: widget.apiPath);
      if (!mounted) return;
      setState(() {
        _session = safeJsonMap(data['session']);
        _categories = safeJsonMapList(data['categories']);
        _phase = _LatihanPhase.info;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMsg = e.toString();
        _phase = _LatihanPhase.error;
      });
    }
  }

  List<T> _shuffled<T>(List<T> list) {
    final copy = List<T>.from(list);
    copy.shuffle(math.Random());
    return copy;
  }

  Future<void> _startExam() async {
    setState(() => _phase = _LatihanPhase.preparing);
    try {
      final repo = ref.read(deltaRepositoryProvider);
      final acakSoal =
          _session['acak_soal'] == true || _session['acak_soal'] == 1;
      final acakPilihan =
          _session['acak_pilihan'] == true || _session['acak_pilihan'] == 1;

      final allQ = <Map<String, dynamic>>[];
      for (final cat in _categories) {
        final examId = safeJsonInt(cat['exam_id']);
        var qs = await repo.fetchLatihanExamQuestions(
          examId: examId,
          sessionId: widget.sessionId,
        );
        final displayMode = cat['display_mode']?.toString() ?? 'semua';
        if (displayMode == 'statis' && cat['soal_ids'] is List) {
          final idSet = (cat['soal_ids'] as List)
              .map((e) => safeJsonInt(e))
              .toSet();
          qs = qs.where((q) => idSet.contains(safeJsonInt(q['id']))).toList();
        }
        if (acakSoal) qs = _shuffled(qs);
        final jml = safeJsonInt(cat['jumlah_soal']);
        if (displayMode == 'sebagian' && jml > 0 && qs.length > jml) {
          qs = qs.take(jml).toList();
        }

        for (final q in qs) {
          final rawOpts = safeJsonMapList(q['options']);
          final orderedOpts = acakPilihan ? _shuffled(rawOpts) : rawOpts;
          final opts = <Map<String, dynamic>>[];
          for (var i = 0; i < orderedOpts.length; i++) {
            final o = Map<String, dynamic>.from(orderedOpts[i]);
            o['huruf'] = String.fromCharCode(65 + i);
            opts.add(o);
          }
          allQ.add({
            'nomor': allQ.length + 1,
            'id': safeJsonInt(q['id']),
            'teks': q['teks']?.toString() ?? '',
            'tipe': q['tipe']?.toString() ?? 'multiple_choice',
            'cat_label': cat['exam_name']?.toString() ?? 'Kategori',
            'pembahasan': q['pembahasan']?.toString(),
            'mm_config': q['mm_config'],
            'options': opts,
          });
        }
      }

      if (allQ.isEmpty) {
        throw Exception('Tidak ada soal tersedia pada sesi latihan ini.');
      }

      final durasiMenit = safeJsonInt(_session['durasi'], 30);
      _timer?.cancel();
      if (!mounted) return;
      setState(() {
        _questions = allQ;
        _answers.clear();
        _checkedIndices.clear();
        _currentIdx = 0;
        _remainingNotifier.value = durasiMenit * 60;
        _phase = _LatihanPhase.exam;
      });
      _startTimer();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMsg = e.toString();
        _phase = _LatihanPhase.error;
      });
    }
  }

  void _startTimer() {
    _timer?.cancel();
    if (_remainingNotifier.value <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_remainingNotifier.value <= 1) {
        _remainingNotifier.value = 0;
        t.cancel();
        _submitExam();
      } else {
        _remainingNotifier.value = _remainingNotifier.value - 1;
      }
    });
  }

  void _submitExam() {
    _timer?.cancel();
    setState(() {
      _phase = _LatihanPhase.result;
    });
  }

  Future<void> _openReview() async {
    setState(() {
      _reviewFilter = 'all';
      _phase = _LatihanPhase.review;
    });
    _loadKlaim();
  }

  Future<void> _loadKlaim() async {
    try {
      final list = await ref
          .read(deltaRepositoryProvider)
          .fetchLatihanKlaim(widget.sessionId);
      if (!mounted) return;
      setState(() {
        _klaimByQid.clear();
        for (final k in list) {
          _klaimByQid[safeJsonInt(k['question_id'])] = k;
        }
      });
    } catch (_) {}
  }

  // ==================== SCORING HELPERS (PARITY DELTA WEB) ====================

  bool _isTFM(Map<String, dynamic> q) {
    final tipe = q['tipe']?.toString() ?? '';
    if (tipe == 'true_false_multi') return true;
    final opts = safeJsonMapList(q['options']);
    if (tipe == 'multiple_choice' &&
        opts.isNotEmpty &&
        opts.every((o) =>
            o['kategori']?.toString().toLowerCase() == 'pernyataan')) {
      return true;
    }
    return false;
  }

  bool _isMM(Map<String, dynamic> q) =>
      q['tipe']?.toString() == 'multiple_matching';

  bool _isWO(Map<String, dynamic> q) =>
      q['tipe']?.toString() == 'word_order';

  bool _isAnswered(Map<String, dynamic> q, dynamic ans) {
    if (ans == null) return false;
    if (_isWO(q) || _isMM(q) || q['tipe'] == 'multiple_answer') {
      return ans is List && ans.isNotEmpty;
    }
    if (_isTFM(q)) {
      return ans is Map && ans.isNotEmpty;
    }
    return true;
  }

  bool _isOptCorrect(Map<String, dynamic> o) =>
      o['is_correct'] == true || o['is_correct'] == 1;

  double _calcMultiAnswerScore(Map<String, dynamic> q, List<int> ans) {
    final opts = safeJsonMapList(q['options']);
    final nBenar = opts.where(_isOptCorrect).length;
    final nSalah = opts.length - nBenar;
    if (nBenar == 0) return 0;
    var total = 0.0;
    for (final opt in opts) {
      final oid = safeJsonInt(opt['id']);
      if (ans.contains(oid)) {
        if (_isOptCorrect(opt)) {
          total += 1 / nBenar;
        } else if (nSalah > 0) {
          total -= 1 / nSalah;
        }
      }
    }
    return math.max(0.0, total);
  }

  double _calcTFMScore(Map<String, dynamic> q, Map<dynamic, dynamic> ans) {
    final opts = safeJsonMapList(q['options']);
    if (opts.isEmpty) return 0;
    var benar = 0;
    for (final o in opts) {
      final v = ans['${o['id']}'];
      if (v != null && (v == true || v == 'true') == _isOptCorrect(o)) {
        benar++;
      }
    }
    return benar / opts.length;
  }

  double _calcWOScore(Map<String, dynamic> q, List<int> ans) {
    final opts = safeJsonMapList(q['options'])
      ..sort((a, b) =>
          safeJsonInt(a['urutan']).compareTo(safeJsonInt(b['urutan'])));
    if (opts.length != ans.length) return 0;
    for (var i = 0; i < opts.length; i++) {
      if (safeJsonInt(opts[i]['id']) != ans[i]) return 0;
    }
    return 1;
  }

  String _getQStatus(Map<String, dynamic> q, dynamic ans) {
    if (!_isAnswered(q, ans)) return 'unanswered';
    if (_isWO(q)) {
      final arr = (ans as List).map((e) => safeJsonInt(e)).toList();
      return _calcWOScore(q, arr) >= 1 ? 'correct' : 'wrong';
    }
    if (_isTFM(q)) {
      final s = _calcTFMScore(q, ans as Map);
      if (s >= 1) return 'correct';
      if (s > 0) return 'partial';
      return 'wrong';
    }
    if (q['tipe'] == 'multiple_answer' || _isMM(q)) {
      final arr = (ans as List).map((e) => safeJsonInt(e)).toList();
      final s = _calcMultiAnswerScore(q, arr);
      if (s >= 1) return 'correct';
      if (s > 0) return 'partial';
      return 'wrong';
    }
    final opts = safeJsonMapList(q['options']);
    final picked = safeJsonInt(ans);
    final found = opts.cast<Map<String, dynamic>?>().firstWhere(
          (o) => safeJsonInt(o?['id']) == picked,
          orElse: () => null,
        );
    return (found != null && _isOptCorrect(found)) ? 'correct' : 'wrong';
  }

  ({int total, int answered, int correct, int partial, int wrong, int empty, int score})
      _computeSummary() {
    final total = _questions.length;
    var answered = 0;
    var correct = 0;
    var partial = 0;
    var rawScore = 0.0;

    for (var i = 0; i < total; i++) {
      final q = _questions[i];
      final ans = _answers[i];
      final st = _getQStatus(q, ans);
      if (st != 'unanswered') answered++;
      if (st == 'correct') {
        correct++;
        rawScore += 1;
      } else if (st == 'partial') {
        partial++;
        if (_isTFM(q)) {
          rawScore += _calcTFMScore(q, ans as Map);
        } else {
          final arr = (ans as List).map((e) => safeJsonInt(e)).toList();
          rawScore += _calcMultiAnswerScore(q, arr);
        }
      }
    }

    final score = total > 0 ? ((rawScore / total) * 100).round() : 0;
    return (
      total: total,
      answered: answered,
      correct: correct,
      partial: partial,
      wrong: answered - correct - partial,
      empty: total - answered,
      score: score,
    );
  }

  String _formatClock(int s) {
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final sec = s % 60;
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }

  // ==================== BUILD ====================

  @override
  Widget build(BuildContext context) {
    final title = _session['nama_sesi']?.toString() ?? widget.initialTitle;
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: title,
        subtitle: _session['subject_name']?.toString() ?? 'Latihan Harian',
        gradient: AppTheme.deltaGradient,
        actions: _phase == _LatihanPhase.exam
            ? [
                ValueListenableBuilder<int>(
                  valueListenable: _remainingNotifier,
                  builder: (_, sec, __) => Container(
                    margin: const EdgeInsets.only(right: 12),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(99),
                      border:
                          Border.all(color: Colors.white.withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.timer_rounded,
                          size: 14,
                          color: sec < 300
                              ? const Color(0xFFFCA5A5)
                              : const Color(0xFF6EE7B7),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _formatClock(sec),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ]
            : null,
      ),
      body: switch (_phase) {
        _LatihanPhase.loading || _LatihanPhase.preparing => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 12),
                Text(
                  _phase == _LatihanPhase.preparing
                      ? 'Menyiapkan paket soal latihan...'
                      : 'Memuat detail sesi...',
                  style: const TextStyle(color: AppTheme.muted),
                ),
              ],
            ),
          ),
        _LatihanPhase.error => Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: ModernCard(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline_rounded,
                        color: Color(0xFFDC2626), size: 38),
                    const SizedBox(height: 10),
                    Text(_errorMsg, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _loadDetail,
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        _LatihanPhase.info => _buildInfoPhase(),
        _LatihanPhase.exam => _buildExamPhase(),
        _LatihanPhase.result => _buildResultPhase(),
        _LatihanPhase.review => _buildReviewPhase(),
      },
    );
  }

  Widget _buildInfoPhase() {
    final durasi = safeJsonInt(_session['durasi'], 30);
    final showDetail = _session['show_answer_detail'] == true ||
        _session['show_answer_detail'] == 1;
    final instant = _session['pembahasan_langsung'] == true ||
        _session['pembahasan_langsung'] == 1;

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, constraints.maxHeight - 46),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HeroAuroraCard(
                    gradient: AppTheme.deltaGradient,
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.28),
                            ),
                          ),
                          child: const Icon(
                            Icons.auto_stories_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            (_session['subject_name']?.toString() ??
                                    'LATIHAN MANDIRI')
                                .toUpperCase(),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFFC7D2FE),
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.9,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _session['nama_sesi']?.toString() ??
                              widget.initialTitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            _InfoPill(
                              icon: Icons.timer_rounded,
                              text: '$durasi Menit',
                            ),
                            if (instant)
                              const _InfoPill(
                                icon: Icons.bolt_rounded,
                                text: 'Pembahasan Langsung',
                              ),
                            if (showDetail)
                              const _InfoPill(
                                icon: Icons.menu_book_rounded,
                                text: 'Pembahasan Lengkap',
                              ),
                            const _InfoPill(
                              icon: Icons.all_inclusive_rounded,
                              text: 'Bisa Diulang',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  ModernCard(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.tips_and_updates_rounded,
                                size: 13.5,
                                color: AppTheme.primary,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'PANDUAN MENGERJAKAN',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.primary,
                                  letterSpacing: 0.7,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Belajar Lebih Terarah & Mendalam',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _GuideStepTile(
                          number: '1',
                          color: AppTheme.indigo,
                          title: 'Kerjakan Soal dengan Teliti',
                          description: instant
                              ? 'Baca setiap pertanyaan dengan cermat. Anda dapat langsung menekan "Cek Jawaban" di tiap nomor untuk menguji pemahaman.'
                              : 'Baca setiap pertanyaan dengan cermat dan pilih jawaban terbaik Anda sebelum waktu sesi berakhir.',
                        ),
                        const SizedBox(height: 10),
                        const _GuideStepTile(
                          number: '2',
                          color: AppTheme.primary,
                          title: 'Periksa Jawaban & Pembahasannya',
                          description:
                              'Setelah selesai, buka menu pembahasan untuk menelaah kunci jawaban serta langkah penyelesaiannya sebagai bahan belajar kembali.',
                        ),
                        const SizedBox(height: 10),
                        const _GuideStepTile(
                          number: '3',
                          color: AppTheme.emerald,
                          title: 'Ulangi Hingga Benar-Benar Paham',
                          description:
                              'Latihan ini dapat dikerjakan berulang kali. Terus berlatih hingga Anda benar-benar memahami seluruh konsep materi.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    decoration: BoxDecoration(
                      gradient: AppTheme.sismikGradient,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.emerald.withValues(alpha: 0.28),
                          blurRadius: 16,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        onTap: _categories.isEmpty ? null : _startExam,
                        borderRadius: BorderRadius.circular(16),
                        child: const SizedBox(
                          height: 50,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.play_circle_fill_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Mulai Latihan Sekarang',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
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
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildExamPhase() {
    final q = _questions[_currentIdx];
    final instant = _session['pembahasan_langsung'] == true ||
        _session['pembahasan_langsung'] == 1;
    final isChecked = _checkedIndices.contains(_currentIdx);
    final ans = _answers[_currentIdx];
    final answered = _isAnswered(q, ans);

    return Column(
      children: [
        // Top question progress bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          color: Colors.white,
          child: Row(
            children: [
              InkWell(
                onTap: _showNavSheet,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.indigo.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.grid_view_rounded,
                          size: 15, color: AppTheme.indigo),
                      const SizedBox(width: 6),
                      Text(
                        'Soal ${_currentIdx + 1}/${_questions.length}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: AppTheme.indigo,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  q['cat_label']?.toString() ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _confirmFinish,
                icon: const Icon(Icons.flag_rounded, size: 16),
                label: const Text('Selesai'),
              ),
            ],
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: ListView(
              key: ValueKey<int>(_currentIdx),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
              children: [
                ModernCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      QuestionHtmlView(
                        htmlContent: q['teks']?.toString() ?? '',
                        minHeight: 48,
                      ),
                      const SizedBox(height: 14),
                      _buildQuestionInput(q, ans, isChecked),
                      if (instant && !isChecked && answered) ...[
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () =>
                                setState(() => _checkedIndices.add(_currentIdx)),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.emerald,
                            ),
                            icon: const Icon(Icons.fact_check_rounded),
                            label: const Text('Cek Jawaban'),
                          ),
                        ),
                      ],
                      if (isChecked) ...[
                        const SizedBox(height: 14),
                        _buildInstantFeedback(q, ans),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        // Bottom nav
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppTheme.cardBorder)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _currentIdx > 0
                        ? () => setState(() => _currentIdx--)
                        : null,
                    icon: const Icon(Icons.chevron_left_rounded),
                    label: const Text('Sebelumnya'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _currentIdx < _questions.length - 1
                      ? FilledButton.icon(
                          onPressed: () => setState(() => _currentIdx++),
                          icon: const Icon(Icons.chevron_right_rounded),
                          label: const Text('Selanjutnya'),
                        )
                      : FilledButton.icon(
                          onPressed: _confirmFinish,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.emerald,
                          ),
                          icon: const Icon(Icons.check_circle_rounded),
                          label: const Text('Selesai'),
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuestionInput(
    Map<String, dynamic> q,
    dynamic ans,
    bool locked,
  ) {
    final opts = safeJsonMapList(q['options']);

    if (_isTFM(q)) {
      final map = ans is Map ? Map<String, dynamic>.from(ans) : <String, dynamic>{};
      return Column(
        children: [
          for (final o in opts)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  QuestionHtmlView(
                    htmlContent: o['teks']?.toString() ?? '',
                    minHeight: 28,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _BoolChoiceChip(
                          label: 'Benar',
                          selected: map['${o['id']}'] == true,
                          activeColor: AppTheme.emerald,
                          onTap: locked
                              ? null
                              : () => setState(() {
                                    map['${o['id']}'] = true;
                                    _answers[_currentIdx] = map;
                                  }),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _BoolChoiceChip(
                          label: 'Salah',
                          selected: map['${o['id']}'] == false,
                          activeColor: const Color(0xFFDC2626),
                          onTap: locked
                              ? null
                              : () => setState(() {
                                    map['${o['id']}'] = false;
                                    _answers[_currentIdx] = map;
                                  }),
                        ),
                      ),
                    ],
                  ),
                  if (locked)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Kunci: ${_isOptCorrect(o) ? 'Benar' : 'Salah'}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: map['${o['id']}'] == _isOptCorrect(o)
                              ? AppTheme.emerald
                              : const Color(0xFFDC2626),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
    }

    if (_isWO(q)) {
      final selectedIds = ans is List
          ? ans.map((e) => safeJsonInt(e)).toList()
          : <int>[];
      final optById = {for (final o in opts) safeJsonInt(o['id']): o};
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            child: selectedIds.isEmpty
                ? const Text(
                    'Ketuk kata-kata di bawah secara berurutan:',
                    style: TextStyle(fontSize: 12, color: AppTheme.muted),
                  )
                : Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < selectedIds.length; i++)
                        ActionChip(
                          label: Text(
                            optById[selectedIds[i]]?['teks']?.toString() ?? '',
                          ),
                          onPressed: locked
                              ? null
                              : () => setState(() {
                                    final next = List<int>.from(selectedIds)
                                      ..removeAt(i);
                                    _answers[_currentIdx] = next;
                                  }),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final o in opts)
                if (!selectedIds.contains(safeJsonInt(o['id'])))
                  OutlinedButton(
                    onPressed: locked
                        ? null
                        : () => setState(() {
                              _answers[_currentIdx] = [
                                ...selectedIds,
                                safeJsonInt(o['id']),
                              ];
                            }),
                    child: Text(o['teks']?.toString() ?? ''),
                  ),
            ],
          ),
        ],
      );
    }

    final isMulti = q['tipe'] == 'multiple_answer' || _isMM(q);
    final selectedList = ans is List
        ? ans.map((e) => safeJsonInt(e)).toList()
        : <int>[];
    final selectedSingle = ans is int ? ans : null;

    return Column(
      children: [
        for (final o in opts)
          Builder(builder: (context) {
            final oid = safeJsonInt(o['id']);
            final selected = isMulti
                ? selectedList.contains(oid)
                : selectedSingle == oid;
            final isRight = _isOptCorrect(o);
            Color borderColor = selected ? AppTheme.emerald : AppTheme.cardBorder;
            Color bg = selected
                ? AppTheme.emerald.withValues(alpha: 0.08)
                : Colors.white;
            if (locked) {
              if (isRight) {
                borderColor = AppTheme.emerald;
                bg = AppTheme.emerald.withValues(alpha: 0.12);
              } else if (selected && !isRight) {
                borderColor = const Color(0xFFDC2626);
                bg = const Color(0xFFDC2626).withValues(alpha: 0.08);
              }
            }

            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: borderColor,
                  width: selected || (locked && isRight) ? 1.7 : 1,
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: locked
                    ? null
                    : () => setState(() {
                          if (isMulti) {
                            final next = List<int>.from(selectedList);
                            if (next.contains(oid)) {
                              next.remove(oid);
                            } else {
                              next.add(oid);
                            }
                            _answers[_currentIdx] = next;
                          } else {
                            _answers[_currentIdx] = oid;
                          }
                        }),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected
                              ? AppTheme.emerald
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          o['huruf']?.toString() ?? '',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: selected ? Colors.white : AppTheme.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_isMM(q) &&
                                o['kategori']?.toString().isNotEmpty == true)
                              Container(
                                margin: const EdgeInsets.only(bottom: 4),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color:
                                      AppTheme.indigo.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  o['kategori'].toString(),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.indigo,
                                  ),
                                ),
                              ),
                            IgnorePointer(
                              child: QuestionHtmlView(
                                htmlContent: o['teks']?.toString() ?? '',
                                minHeight: 26,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (locked && isRight)
                        const Padding(
                          padding: EdgeInsets.only(left: 6, top: 2),
                          child: Icon(
                            Icons.check_circle_rounded,
                            size: 18,
                            color: AppTheme.emerald,
                          ),
                        )
                      else if (locked && selected && !isRight)
                        const Padding(
                          padding: EdgeInsets.only(left: 6, top: 2),
                          child: Icon(
                            Icons.cancel_rounded,
                            size: 18,
                            color: Color(0xFFDC2626),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildInstantFeedback(Map<String, dynamic> q, dynamic ans) {
    final st = _getQStatus(q, ans);
    final color = st == 'correct'
        ? AppTheme.emerald
        : st == 'partial'
            ? AppTheme.accentAmber
            : const Color(0xFFDC2626);
    final label = st == 'correct'
        ? '✓ Jawaban Anda benar'
        : st == 'partial'
            ? '◑ Jawaban Anda benar sebagian'
            : '✗ Jawaban Anda salah';
    final pemb = q['pembahasan']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 12.5,
            ),
          ),
        ),
        if (_isWO(q)) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.emerald.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border:
                  Border.all(color: AppTheme.emerald.withValues(alpha: 0.25)),
            ),
            child: Text(
              'Kunci: ${(safeJsonMapList(q['options'])..sort((a, b) => safeJsonInt(a['urutan']).compareTo(safeJsonInt(b['urutan'])))).map((o) => o['teks']?.toString() ?? '').join(' ')}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTheme.emerald,
              ),
            ),
          ),
        ],
        if (pemb.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppTheme.primary.withValues(alpha: 0.2),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'PEMBAHASAN',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(height: 6),
                QuestionHtmlView(htmlContent: pemb, minHeight: 32),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildResultPhase() {
    final sum = _computeSummary();
    final scoreColor = sum.score >= 75
        ? AppTheme.emerald
        : sum.score >= 50
            ? AppTheme.accentAmber
            : const Color(0xFFDC2626);
    final showDetail = _session['show_answer_detail'] == true ||
        _session['show_answer_detail'] == 1;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
      children: [
        ModernCard(
          child: Column(
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: scoreColor.withValues(alpha: 0.12),
                  border: Border.all(color: scoreColor, width: 3.5),
                ),
                alignment: Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${sum.score}',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: scoreColor,
                      ),
                    ),
                    Text(
                      'SKOR',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: scoreColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                sum.score >= 75
                    ? 'Bagus Sekali!'
                    : sum.score >= 50
                        ? 'Cukup Baik!'
                        : 'Tetap Semangat!',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _session['nama_sesi']?.toString() ?? widget.initialTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12.5, color: AppTheme.muted),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  _ScoreStatBox('Benar', sum.correct, AppTheme.emerald),
                  const SizedBox(width: 8),
                  _ScoreStatBox('Sebagian', sum.partial, AppTheme.accentAmber),
                  const SizedBox(width: 8),
                  _ScoreStatBox('Salah', sum.wrong, const Color(0xFFDC2626)),
                  const SizedBox(width: 8),
                  _ScoreStatBox('Kosong', sum.empty, AppTheme.muted),
                ],
              ),
              const SizedBox(height: 18),
              if (showDetail)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _openReview,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                    ),
                    icon: const Icon(Icons.auto_stories_rounded),
                    label: const Text('Lihat Pembahasan & Koreksi'),
                  ),
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Kembali'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        setState(() {
                          _answers.clear();
                          _checkedIndices.clear();
                          _currentIdx = 0;
                          _phase = _LatihanPhase.info;
                        });
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.emerald,
                      ),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Ulangi'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReviewPhase() {
    final sum = _computeSummary();
    final filteredIndices = <int>[];
    for (var i = 0; i < _questions.length; i++) {
      final st = _getQStatus(_questions[i], _answers[i]);
      if (_reviewFilter == 'all' ||
          (_reviewFilter == 'correct' && st == 'correct') ||
          (_reviewFilter == 'wrong' && (st == 'wrong' || st == 'partial')) ||
          (_reviewFilter == 'empty' && st == 'unanswered')) {
        filteredIndices.add(i);
      }
    }

    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Column(
            children: [
              Row(
                children: [
                  Text(
                    'Skor: ${sum.score}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: AppTheme.ink,
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _phase = _LatihanPhase.result),
                    icon: const Icon(Icons.arrow_back_rounded, size: 16),
                    label: const Text('Kembali ke Hasil'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _ReviewFilterPill('Semua (${sum.total})', 'all'),
                    const SizedBox(width: 6),
                    _ReviewFilterPill('Benar (${sum.correct})', 'correct'),
                    const SizedBox(width: 6),
                    _ReviewFilterPill(
                        'Salah (${sum.wrong + sum.partial})', 'wrong'),
                    const SizedBox(width: 6),
                    _ReviewFilterPill('Kosong (${sum.empty})', 'empty'),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
            itemCount: filteredIndices.length,
            itemBuilder: (context, idx) {
              final qIdx = filteredIndices[idx];
              final q = _questions[qIdx];
              final ans = _answers[qIdx];
              final st = _getQStatus(q, ans);
              final qid = safeJsonInt(q['id']);
              final klaim = _klaimByQid[qid];
              final statusColor = st == 'correct'
                  ? AppTheme.emerald
                  : st == 'partial'
                      ? AppTheme.accentAmber
                      : st == 'wrong'
                          ? const Color(0xFFDC2626)
                          : AppTheme.muted;
              final statusText = st == 'correct'
                  ? '✓ Benar'
                  : st == 'partial'
                      ? '◑ Benar Sebagian'
                      : st == 'wrong'
                          ? '✗ Salah'
                          : 'Tidak Dijawab';

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.35),
                    width: 1.4,
                  ),
                  boxShadow: AppTheme.softShadow(),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Soal ${q['nomor']}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 11.5,
                              color: statusColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          statusText,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 11.5,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    QuestionHtmlView(
                      htmlContent: q['teks']?.toString() ?? '',
                      minHeight: 40,
                    ),
                    const SizedBox(height: 10),
                    _buildQuestionInput(q, ans, true),
                    if (q['pembahasan']?.toString().isNotEmpty == true) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppTheme.primary.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'PEMBAHASAN',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.primary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            QuestionHtmlView(
                              htmlContent: q['pembahasan'].toString(),
                              minHeight: 32,
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    if (klaim != null)
                      _KlaimStatusBox(klaim: klaim)
                    else
                      OutlinedButton.icon(
                        onPressed: () => _showKlaimSheet(q, ans),
                        icon: const Icon(Icons.flag_outlined, size: 16),
                        label: const Text('Klaim / Koreksi Soal Ini'),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _ReviewFilterPill(String label, String value) {
    final selected = _reviewFilter == value;
    return InkWell(
      onTap: () => setState(() => _reviewFilter = value),
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppTheme.ink,
          ),
        ),
      ),
    );
  }

  String _formatAnswerSnapshot(Map<String, dynamic> q, dynamic ans) {
    if (ans == null) return '';
    final opts = safeJsonMapList(q['options']);
    if (_isTFM(q) && ans is Map) {
      return ans.entries.map((e) => '${e.key}:${e.value}').join(', ');
    }
    if (ans is List) {
      final byId = {for (final o in opts) safeJsonInt(o['id']): o};
      return ans
          .map((id) => byId[safeJsonInt(id)]?['teks']?.toString() ?? '$id')
          .join(', ');
    }
    final picked = safeJsonInt(ans);
    final found = opts.cast<Map<String, dynamic>?>().firstWhere(
          (o) => safeJsonInt(o?['id']) == picked,
          orElse: () => null,
        );
    if (found != null) {
      return '${found['huruf'] ?? ''}. ${found['teks'] ?? ''}'.trim();
    }
    return ans.toString();
  }

  Future<void> _showKlaimSheet(Map<String, dynamic> q, dynamic ans) async {
    var jenis = 'kunci';
    final alasanCtrl = TextEditingController();
    var sending = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 18,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Klaim / Banding Soal #${q['nomor']}',
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Gunakan bila Anda yakin kunci jawaban atau pembahasan soal ini keliru. Admin akan memeriksanya.',
                style: TextStyle(fontSize: 12, color: AppTheme.muted),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: jenis,
                decoration: const InputDecoration(
                  labelText: 'Jenis Koreksi',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'kunci',
                    child: Text('Kunci jawaban kurang tepat'),
                  ),
                  DropdownMenuItem(
                    value: 'pembahasan',
                    child: Text('Pembahasan keliru / kurang jelas'),
                  ),
                  DropdownMenuItem(
                    value: 'lainnya',
                    child: Text('Lainnya'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setModalState(() => jenis = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: alasanCtrl,
                maxLines: 3,
                onChanged: (_) => setModalState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Alasan Koreksi (minimal 10 karakter)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: sending || alasanCtrl.text.trim().length < 10
                      ? null
                      : () async {
                          setModalState(() => sending = true);
                          try {
                            final r = await ref
                                .read(deltaRepositoryProvider)
                                .submitLatihanKlaim(
                                  sessionId: widget.sessionId,
                                  questionId: safeJsonInt(q['id']),
                                  jenis: jenis,
                                  alasan: alasanCtrl.text.trim(),
                                  pertanyaanSnapshot:
                                      q['teks']?.toString() ?? '',
                                  jawabanSiswaSnapshot: _formatAnswerSnapshot(q, ans),
                                );
                            if (!ctx.mounted) return;
                            Navigator.of(ctx).pop();
                            if (r['success'] == true) {
                              _loadKlaim();
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Klaim berhasil dikirim.'),
                                  ),
                                );
                              }
                            }
                          } catch (e) {
                            setModalState(() => sending = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(content: Text('Gagal: $e')),
                              );
                            }
                          }
                        },
                  icon: const Icon(Icons.send_rounded),
                  label: Text(sending ? 'Mengirim...' : 'Kirim Klaim'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showNavSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Navigasi Nomor Soal',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _questions.length; i++)
                  InkWell(
                    onTap: () {
                      Navigator.of(ctx).pop();
                      setState(() => _currentIdx = i);
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == _currentIdx
                            ? AppTheme.indigo
                            : (_isAnswered(_questions[i], _answers[i])
                                ? AppTheme.emerald
                                : const Color(0xFFF1F5F9)),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: (i == _currentIdx ||
                                  _isAnswered(_questions[i], _answers[i]))
                              ? Colors.white
                              : AppTheme.ink,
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

  Future<void> _confirmFinish() async {
    final answered = [
      for (var i = 0; i < _questions.length; i++)
        if (_isAnswered(_questions[i], _answers[i])) i,
    ].length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Selesaikan Latihan?'),
        content: Text(
          'Anda telah menjawab $answered dari ${_questions.length} soal. Lanjut lihat hasil?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Lihat Hasil'),
          ),
        ],
      ),
    );
    if (ok == true) _submitExam();
  }
}

class _GuideStepTile extends StatelessWidget {
  const _GuideStepTile({
    required this.number,
    required this.color,
    required this.title,
    required this.description,
  });

  final String number;
  final Color color;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              number,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 2.5),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: AppTheme.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _BoolChoiceChip extends StatelessWidget {
  const _BoolChoiceChip({
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? activeColor.withValues(alpha: 0.15) : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? activeColor : AppTheme.cardBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 12,
            color: selected ? activeColor : AppTheme.muted,
          ),
        ),
      ),
    );
  }
}

class _ScoreStatBox extends StatelessWidget {
  const _ScoreStatBox(this.label, this.val, this.color);
  final String label;
  final int val;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Text(
              '$val',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            Text(
              label,
              style: const TextStyle(fontSize: 10.5, color: AppTheme.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _KlaimStatusBox extends StatelessWidget {
  const _KlaimStatusBox({required this.klaim});
  final Map<String, dynamic> klaim;

  @override
  Widget build(BuildContext context) {
    final st = klaim['status']?.toString() ?? 'pending';
    final color = st == 'accepted'
        ? AppTheme.emerald
        : st == 'rejected'
            ? const Color(0xFFDC2626)
            : AppTheme.accentAmber;
    final label = st == 'accepted'
        ? 'Klaim diterima'
        : st == 'rejected'
            ? 'Klaim ditolak'
            : 'Menunggu ditinjau';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label • Klaim ${klaim['jenis'] ?? ''}',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 11.5,
              color: color,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '"${klaim['alasan'] ?? ''}"',
            style: const TextStyle(fontSize: 12, color: AppTheme.ink),
          ),
          if (klaim['catatan_admin']?.toString().isNotEmpty == true) ...[
            const SizedBox(height: 6),
            Text(
              'Tanggapan admin: ${klaim['catatan_admin']}',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.primary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
