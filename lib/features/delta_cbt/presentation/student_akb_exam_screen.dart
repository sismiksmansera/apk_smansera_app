import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../sismik/data/sismik_repository.dart';
import '../../sismik/presentation/guru_bk_widgets.dart';
import '../data/delta_repository.dart';
import 'widgets/question_html_view.dart';

// ============================================================================
// STUDENT AKB EXAM RUNNER
// ============================================================================

class StudentAkbKerjakanScreen extends ConsumerStatefulWidget {
  const StudentAkbKerjakanScreen({super.key, required this.percobaanId});

  final int percobaanId;

  @override
  ConsumerState<StudentAkbKerjakanScreen> createState() =>
      _StudentAkbKerjakanScreenState();
}

class _StudentAkbKerjakanScreenState
    extends ConsumerState<StudentAkbKerjakanScreen> {
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  String _namaSesi = 'Asesmen AKB';
  String _namaSesiWaktu = '';
  List<Map<String, dynamic>> _questions = [];
  final Map<int, dynamic> _answers = {};
  final Map<int, String> _committed = {};
  final Set<int> _flagged = {};
  int _current = 0;

  final ValueNotifier<int> _remainingSec = ValueNotifier<int>(0);
  Timer? _countdownTimer;
  Timer? _statusTimer;
  bool _finished = false;
  final TextEditingController _textController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadSoal();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _statusTimer?.cancel();
    _remainingSec.dispose();
    _textController.dispose();
    super.dispose();
  }

  Future<void> _loadSoal() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(deltaRepositoryProvider);
      final data = await repo.fetchAkbSoal(widget.percobaanId);
      if (data['success'] != true) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _error = data['message']?.toString() ?? 'Gagal memuat soal asesmen.';
        });
        return;
      }
      final qs = safeJsonMapList(data['questions']);
      final rawAns = safeJsonMap(data['answers']);
      _answers.clear();
      _committed.clear();
      _flagged.clear();

      for (final entry in rawAns.entries) {
        final qid = int.tryParse(entry.key);
        if (qid == null) continue;
        final val = safeJsonMap(entry.value);
        final j = val['jawaban'];
        if (j != null && j.toString().isNotEmpty) {
          _answers[qid] = _decodeAnswer(j);
          _committed[qid] = _encodeAnswer(_answers[qid]);
        }
        if (val['is_flagged'] == true || val['is_flagged'] == 1) {
          _flagged.add(qid);
        }
      }

      final remaining = safeJsonInt(data['remaining']);
      _remainingSec.value = remaining;

      if (!mounted) return;
      setState(() {
        _namaSesi = data['nama_sesi']?.toString() ?? 'Asesmen AKB';
        _namaSesiWaktu = data['nama_sesi_waktu']?.toString() ?? '';
        _questions = qs;
        _current = 0;
        _loading = false;
      });
      _syncTextController();
      _startTimers();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  dynamic _decodeAnswer(dynamic raw) {
    if (raw is List) return raw.map((e) => safeJsonInt(e)).toList();
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.startsWith('[')) {
        try {
          final parsed = jsonDecode(trimmed);
          if (parsed is List) {
            return parsed.map((e) => safeJsonInt(e)).toList();
          }
        } catch (_) {}
      }
      return raw;
    }
    return raw.toString();
  }

  String _encodeAnswer(dynamic val) {
    if (val == null) return '';
    if (val is String) return val;
    return jsonEncode(val);
  }

  void _startTimers() {
    _countdownTimer?.cancel();
    _statusTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_finished || !mounted) return;
      if (_remainingSec.value <= 1) {
        _remainingSec.value = 0;
        _countdownTimer?.cancel();
        _handleSubmit(auto: true);
      } else {
        _remainingSec.value = _remainingSec.value - 1;
      }
    });

    _statusTimer = Timer.periodic(const Duration(seconds: 15), (_) async {
      if (_finished || !mounted) return;
      try {
        final repo = ref.read(deltaRepositoryProvider);
        final st = await repo.fetchAkbStatus(widget.percobaanId);
        if (!mounted || _finished) return;
        if (st['force_logout'] == true) {
          _finished = true;
          _countdownTimer?.cancel();
          _statusTimer?.cancel();
          await _commitAll();
          if (!mounted) return;
          final msg = st['locked'] == true
              ? 'Pengerjaan Anda dikunci pengawas.'
              : st['selesai'] == true
                  ? 'Asesmen telah diselesaikan.'
                  : 'Anda telah dikeluarkan dari sesi asesmen.';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg)),
          );
          Navigator.of(context).pop(true);
          return;
        }
        if (st['remaining'] != null) {
          _remainingSec.value = safeJsonInt(st['remaining']);
        }
      } catch (_) {}
    });
  }

  void _syncTextController() {
    if (_questions.isEmpty) return;
    final qid = safeJsonInt(_questions[_current]['id']);
    final ans = _answers[qid];
    _textController.text = ans is String ? ans : '';
  }

  Future<void> _commitQuestion(int qid) async {
    if (!_answers.containsKey(qid)) return;
    final encoded = _encodeAnswer(_answers[qid]);
    if (_committed[qid] == encoded) return;
    try {
      await ref.read(deltaRepositoryProvider).saveAkbJawaban(
            percobaanId: widget.percobaanId,
            questionId: qid,
            jawaban: encoded,
          );
      _committed[qid] = encoded;
    } catch (_) {}
  }

  Future<void> _commitAll() async {
    await Future.wait(_answers.keys.map(_commitQuestion));
  }

  void _goToQuestion(int index) {
    if (index < 0 || index >= _questions.length || index == _current) return;
    final currentQid = safeJsonInt(_questions[_current]['id']);
    _commitQuestion(currentQid);
    setState(() => _current = index);
    _syncTextController();
  }

  Future<void> _toggleRagu(int qid) async {
    setState(() {
      if (_flagged.contains(qid)) {
        _flagged.remove(qid);
      } else {
        _flagged.add(qid);
      }
    });
    try {
      await ref.read(deltaRepositoryProvider).toggleAkbRagu(
            percobaanId: widget.percobaanId,
            questionId: qid,
          );
    } catch (_) {}
  }

  Future<void> _handleSubmit({bool auto = false}) async {
    if (_submitting || _finished) return;
    if (!auto) {
      final unanswered = _questions.where((q) {
        final qid = safeJsonInt(q['id']);
        final ans = _answers[qid];
        if (ans == null) return true;
        if (ans is String) return ans.trim().isEmpty;
        if (ans is List) return ans.isEmpty;
        return false;
      }).length;

      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Kumpulkan Asesmen?'),
          content: Text(
            unanswered > 0
                ? 'Masih ada $unanswered soal yang belum dijawab. Yakin ingin mengumpulkan sekarang?'
                : 'Semua soal sudah dijawab. Yakin ingin mengumpulkan jawaban sekarang?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Kumpulkan'),
            ),
          ],
        ),
      );
      if (confirm != true) return;
    }

    setState(() => _submitting = true);
    try {
      await _commitAll();
      final res = await ref
          .read(deltaRepositoryProvider)
          .submitAkbPercobaan(widget.percobaanId);
      if (!mounted) return;
      _finished = true;
      _countdownTimer?.cancel();
      _statusTimer?.cancel();
      if (res['success'] == true) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) =>
                StudentAkbHasilScreen(percobaanId: widget.percobaanId),
          ),
        );
      } else {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message']?.toString() ?? 'Gagal mengumpulkan asesmen.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengumpulkan: $e')),
      );
    }
  }

  String _formatDuration(int totalSeconds) {
    final s = totalSeconds < 0 ? 0 : totalSeconds;
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final sec = s % 60;
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }

  void _showQuestionGrid() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Navigasi Nomor Soal',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(_questions.length, (i) {
                  final qid = safeJsonInt(_questions[i]['id']);
                  final ans = _answers[qid];
                  final answered = ans != null &&
                      ((ans is String && ans.trim().isNotEmpty) ||
                          (ans is List && ans.isNotEmpty));
                  final isFlagged = _flagged.contains(qid);
                  final isCurrent = i == _current;

                  Color bg = const Color(0xFFF1F5F9);
                  Color fg = AppTheme.ink;
                  if (isCurrent) {
                    bg = AppTheme.primary;
                    fg = Colors.white;
                  } else if (isFlagged) {
                    bg = const Color(0xFFFEF3C7);
                    fg = const Color(0xFFB45309);
                  } else if (answered) {
                    bg = const Color(0xFFD1FAE5);
                    fg = const Color(0xFF065F46);
                  }

                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      Navigator.pop(ctx);
                      _goToQuestion(i);
                    },
                    child: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isCurrent
                              ? AppTheme.primary
                              : isFlagged
                                  ? const Color(0xFFF59E0B)
                                  : Colors.black12,
                        ),
                      ),
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: fg,
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surface,
      appBar: AuroraGlassAppBar(
        title: _namaSesi,
        subtitle: _namaSesiWaktu.isEmpty ? 'Asesmen AKB' : _namaSesiWaktu,
        actions: [
          ValueListenableBuilder<int>(
            valueListenable: _remainingSec,
            builder: (_, sec, __) {
              final danger = sec > 0 && sec < 60;
              final warning = sec >= 60 && sec < 300;
              return Container(
                margin: const EdgeInsets.only(right: 12),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: danger
                      ? const Color(0xFFDC2626)
                      : warning
                          ? const Color(0xFFD97706)
                          : Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.timer_outlined,
                        size: 15, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(
                      _formatDuration(sec),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.lock_clock_outlined,
                            size: 48, color: AppTheme.muted),
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.arrow_back_rounded),
                          label: const Text('Kembali'),
                        ),
                      ],
                    ),
                  ),
                )
              : _questions.isEmpty
                  ? const Center(child: Text('Tidak ada soal pada sesi ini.'))
                  : Column(
                      children: [
                        _buildTopBar(),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                            child: _buildQuestionCard(_questions[_current]),
                          ),
                        ),
                        _buildBottomBar(),
                      ],
                    ),
    );
  }

  Widget _buildTopBar() {
    final qid = safeJsonInt(_questions[_current]['id']);
    final isFlagged = _flagged.contains(qid);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: Colors.white,
      child: Row(
        children: [
          InkWell(
            onTap: _showQuestionGrid,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.grid_view_rounded,
                      size: 16, color: AppTheme.primary),
                  const SizedBox(width: 6),
                  Text(
                    'Soal ${_current + 1}/${_questions.length}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: AppTheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          OutlinedButton.icon(
            onPressed: () => _toggleRagu(qid),
            style: OutlinedButton.styleFrom(
              foregroundColor:
                  isFlagged ? const Color(0xFFB45309) : AppTheme.muted,
              backgroundColor:
                  isFlagged ? const Color(0xFFFEF3C7) : Colors.transparent,
              side: BorderSide(
                color: isFlagged ? const Color(0xFFF59E0B) : Colors.black12,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
            icon: Icon(
              isFlagged ? Icons.flag_rounded : Icons.outlined_flag_rounded,
              size: 16,
            ),
            label: const Text('Ragu', style: TextStyle(fontSize: 12)),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: _submitting ? null : () => _handleSubmit(auto: false),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            ),
            icon: _submitting
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check_circle_outline_rounded, size: 16),
            label: const Text('Kumpulkan', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionCard(Map<String, dynamic> q) {
    final qid = safeJsonInt(q['id']);
    final tipe = (q['tipe'] ?? 'pilihan_ganda').toString().toLowerCase();
    final pertanyaan = q['pertanyaan']?.toString() ?? '';
    final gambar = q['gambar']?.toString() ?? '';
    final options = safeJsonMapList(q['options']);

    return ModernCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (gambar.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                gambar,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
            const SizedBox(height: 10),
          ],
          QuestionHtmlView(
            key: ValueKey('akb_q_$qid'),
            htmlContent: pertanyaan,
            minHeight: 48,
          ),
          const SizedBox(height: 14),
          if (tipe.contains('isian') || tipe.contains('uraian') || options.isEmpty)
            TextField(
              controller: _textController,
              maxLines: tipe.contains('uraian') ? 5 : 2,
              decoration: InputDecoration(
                hintText: 'Tulis jawaban Anda di sini...',
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (val) {
                setState(() => _answers[qid] = val);
              },
            )
          else if (tipe.contains('kompleks') || tipe == 'pgk')
            ...options.asMap().entries.map((entry) {
              final idx = entry.key;
              final opt = entry.value;
              final oid = safeJsonInt(opt['id']);
              final label = String.fromCharCode(65 + idx);
              final currentList = _answers[qid] is List
                  ? List<int>.from(_answers[qid] as List)
                  : <int>[];
              final selected = currentList.contains(oid);
              return _buildOptionTile(
                label: label,
                html: opt['teks_opsi']?.toString() ?? '',
                selected: selected,
                isMulti: true,
                onTap: () {
                  setState(() {
                    final next = List<int>.from(currentList);
                    if (selected) {
                      next.remove(oid);
                    } else {
                      next.add(oid);
                    }
                    _answers[qid] = next;
                  });
                },
              );
            })
          else
            ...options.asMap().entries.map((entry) {
              final idx = entry.key;
              final opt = entry.value;
              final oid = safeJsonInt(opt['id']);
              final label = String.fromCharCode(65 + idx);
              final selected = _answers[qid]?.toString() == oid.toString();
              return _buildOptionTile(
                label: label,
                html: opt['teks_opsi']?.toString() ?? '',
                selected: selected,
                isMulti: false,
                onTap: () {
                  setState(() {
                    _answers[qid] = oid.toString();
                  });
                },
              );
            }),
        ],
      ),
    );
  }

  Widget _buildOptionTile({
    required String label,
    required String html,
    required bool selected,
    required bool isMulti,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected
            ? AppTheme.primary.withValues(alpha: 0.08)
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? AppTheme.primary : Colors.black12,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? AppTheme.primary : Colors.white,
                    borderRadius: BorderRadius.circular(isMulti ? 7 : 999),
                    border: Border.all(
                      color:
                          selected ? AppTheme.primary : Colors.black26,
                    ),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      color: selected ? Colors.white : AppTheme.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: IgnorePointer(
                    child: QuestionHtmlView(
                      htmlContent: html,
                      minHeight: 28,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    final isFirst = _current == 0;
    final isLast = _current >= _questions.length - 1;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.black12)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: isFirst ? null : () => _goToQuestion(_current - 1),
                icon: const Icon(Icons.chevron_left_rounded),
                label: const Text('Sebelumnya'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: isLast
                    ? (_submitting ? null : () => _handleSubmit(auto: false))
                    : () => _goToQuestion(_current + 1),
                icon: Icon(
                  isLast
                      ? Icons.check_rounded
                      : Icons.chevron_right_rounded,
                ),
                label: Text(isLast ? 'Selesai' : 'Selanjutnya'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// STUDENT AKB HASIL & PEMBAHASAN + KLAIM
// ============================================================================

class StudentAkbHasilScreen extends ConsumerStatefulWidget {
  const StudentAkbHasilScreen({super.key, required this.percobaanId});

  final int percobaanId;

  @override
  ConsumerState<StudentAkbHasilScreen> createState() =>
      _StudentAkbHasilScreenState();
}

class _StudentAkbHasilScreenState extends ConsumerState<StudentAkbHasilScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _percobaan = const {};
  List<Map<String, dynamic>> _soal = const [];
  final Map<int, Map<String, dynamic>> _klaimByQid = {};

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
      final repo = ref.read(deltaRepositoryProvider);
      final results = await Future.wait([
        repo.fetchAkbHasil(widget.percobaanId),
        repo.fetchAkbKlaim(widget.percobaanId),
      ]);
      final hasil = results[0] as Map<String, dynamic>;
      final klaimList = results[1] as List<Map<String, dynamic>>;

      if (hasil['success'] != true) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _error = hasil['message']?.toString() ?? 'Hasil belum tersedia.';
        });
        return;
      }

      _klaimByQid.clear();
      for (final k in klaimList) {
        _klaimByQid[safeJsonInt(k['question_id'])] = k;
      }

      if (!mounted) return;
      setState(() {
        _percobaan = safeJsonMap(hasil['percobaan']);
        _soal = safeJsonMapList(hasil['soal']);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _openKlaimDialog(int questionId, int number) async {
    String jenis = 'kunci';
    final alasanCtrl = TextEditingController();
    bool sending = false;

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ajukan Klaim Soal #$number',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'Gunakan fitur ini jika Anda yakin kunci jawaban atau pembahasan soal ini keliru.',
                style: TextStyle(fontSize: 12.5, color: AppTheme.muted),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: jenis,
                decoration: InputDecoration(
                  labelText: 'Jenis Klaim',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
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
              const SizedBox(height: 12),
              TextField(
                controller: alasanCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Alasan Klaim (min. 10 karakter)',
                  hintText: 'Jelaskan mengapa kunci/pembahasan dianggap keliru...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed:
                          sending ? null : () => Navigator.pop(ctx, false),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: sending
                          ? null
                          : () async {
                              if (alasanCtrl.text.trim().length < 10) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Alasan klaim minimal 10 karakter.',
                                    ),
                                  ),
                                );
                                return;
                              }
                              setModalState(() => sending = true);
                              try {
                                final res = await ref
                                    .read(deltaRepositoryProvider)
                                    .submitAkbKlaim(
                                      percobaanId: widget.percobaanId,
                                      questionId: questionId,
                                      jenis: jenis,
                                      alasan: alasanCtrl.text.trim(),
                                    );
                                if (!ctx.mounted) return;
                                if (res['success'] == true) {
                                  Navigator.pop(ctx, true);
                                } else {
                                  setModalState(() => sending = false);
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        res['message']?.toString() ??
                                            'Gagal mengirim klaim.',
                                      ),
                                    ),
                                  );
                                }
                              } catch (e) {
                                if (!ctx.mounted) return;
                                setModalState(() => sending = false);
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(content: Text('Error: $e')),
                                );
                              }
                            },
                      child: Text(sending ? 'Mengirim...' : 'Kirim Klaim'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    alasanCtrl.dispose();
    if (submitted == true) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final namaSesi =
        _percobaan['nama_sesi_soal']?.toString() ?? 'Hasil Asesmen AKB';
    final percobaanKe = safeJsonInt(_percobaan['percobaan_ke']);

    return Scaffold(
      backgroundColor: AppTheme.surface,
      appBar: AuroraGlassAppBar(
        title: namaSesi,
        subtitle: percobaanKe > 0 ? 'Percobaan #$percobaanKe' : 'Pembahasan AKB',
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!, textAlign: TextAlign.center),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                  children: [
                    _buildSummaryCard(),
                    const SizedBox(height: 14),
                    ..._soal.asMap().entries.map(
                          (entry) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _buildSoalCard(entry.key, entry.value),
                          ),
                        ),
                  ],
                ),
    );
  }

  Widget _buildSummaryCard() {
    final skor = (_percobaan['skor'] ?? 0).toString();
    final tuntas = _percobaan['tuntas'] == true || _percobaan['tuntas'] == 1;
    final kkm = (_percobaan['kkm'] ?? 0).toString();
    final benar = safeJsonInt(_percobaan['benar']);
    final total = safeJsonInt(_percobaan['total_soal']);
    final dijawab = safeJsonInt(_percobaan['dijawab']);

    return HeroAuroraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Skor Akhir',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      skor,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: tuntas
                      ? const Color(0xFF10B981)
                      : const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  tuntas ? 'TUNTAS' : 'BELUM TUNTAS',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: [
              _pill('KKM $kkm'),
              _pill('Benar $benar / $total'),
              _pill('Dijawab $dijawab'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pill(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      );

  Widget _buildSoalCard(int index, Map<String, dynamic> q) {
    final qid = safeJsonInt(q['id']);
    final isCorrect = q['is_correct'] == true || q['is_correct'] == 1;
    final jawabanSiswa = q['jawaban_siswa']?.toString() ?? '';
    final pertanyaan = q['pertanyaan']?.toString() ?? '';
    final pembahasan = q['pembahasan']?.toString() ?? '';
    final options = safeJsonMapList(q['options']);
    final klaim = _klaimByQid[qid];

    List<int> selectedIds = [];
    if (jawabanSiswa.trim().startsWith('[')) {
      try {
        final decoded = jsonDecode(jawabanSiswa);
        if (decoded is List) {
          selectedIds = decoded.map((e) => safeJsonInt(e)).toList();
        }
      } catch (_) {}
    }

    return ModernCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isCorrect
                      ? const Color(0xFFD1FAE5)
                      : const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Soal #${index + 1} • ${isCorrect ? 'Benar' : 'Salah'}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: isCorrect
                        ? const Color(0xFF065F46)
                        : const Color(0xFF991B1B),
                  ),
                ),
              ),
              const Spacer(),
              if (klaim == null)
                TextButton.icon(
                  onPressed: () => _openKlaimDialog(qid, index + 1),
                  icon: const Icon(Icons.flag_outlined, size: 15),
                  label: const Text('Klaim', style: TextStyle(fontSize: 12)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          QuestionHtmlView(
            key: ValueKey('akb_res_$qid'),
            htmlContent: pertanyaan,
            minHeight: 40,
          ),
          const SizedBox(height: 10),
          if (options.isNotEmpty)
            ...options.map((o) {
              final oid = safeJsonInt(o['id']);
              final optCorrect = o['is_correct'] == true || o['is_correct'] == 1;
              final picked = selectedIds.isNotEmpty
                  ? selectedIds.contains(oid)
                  : jawabanSiswa == oid.toString();

              Color bg = Colors.transparent;
              Color border = Colors.black12;
              if (optCorrect) {
                bg = const Color(0xFFECFDF5);
                border = const Color(0xFF10B981);
              } else if (picked) {
                bg = const Color(0xFFFEF2F2);
                border = const Color(0xFFEF4444);
              }
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: border),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      optCorrect
                          ? Icons.check_circle_rounded
                          : picked
                              ? Icons.cancel_rounded
                              : Icons.radio_button_unchecked_rounded,
                      size: 16,
                      color: optCorrect
                          ? const Color(0xFF10B981)
                          : picked
                              ? const Color(0xFFEF4444)
                              : Colors.black26,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: QuestionHtmlView(
                        htmlContent: o['teks_opsi']?.toString() ?? '',
                        minHeight: 24,
                      ),
                    ),
                  ],
                ),
              );
            })
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Jawaban Anda: ${jawabanSiswa.isEmpty ? '-' : jawabanSiswa}',
                style: const TextStyle(fontSize: 13),
              ),
            ),
          if (pembahasan.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.lightbulb_outline_rounded,
                          size: 15, color: Color(0xFF2563EB)),
                      SizedBox(width: 6),
                      Text(
                        'PEMBAHASAN',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF2563EB),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  QuestionHtmlView(
                    htmlContent: pembahasan,
                    minHeight: 32,
                  ),
                ],
              ),
            ),
          ],
          if (klaim != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F3FF),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFDDD6FE)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Klaim (${klaim['status'] ?? 'pending'}) • ${klaim['jenis'] ?? ''}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF6D28D9),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '"${klaim['alasan'] ?? ''}"',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  if ((klaim['catatan_admin']?.toString() ?? '').isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Tanggapan admin: ${klaim['catatan_admin']}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E40AF),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
