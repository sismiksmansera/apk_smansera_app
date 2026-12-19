import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../../sismik/data/sismik_repository.dart';
import '../../sismik/presentation/guru_bk_widgets.dart';
import '../data/delta_repository.dart';
import 'widgets/question_html_view.dart';

class StudentPeriodicResultsScreen extends ConsumerStatefulWidget {
  const StudentPeriodicResultsScreen({super.key});

  @override
  ConsumerState<StudentPeriodicResultsScreen> createState() =>
      _StudentPeriodicResultsScreenState();
}

class _StudentPeriodicResultsScreenState
    extends ConsumerState<StudentPeriodicResultsScreen> {
  bool _loading = true;
  String? _error;
  bool _fromCache = false;
  DateTime? _cachedAt;
  Map<String, dynamic> _ringkasan = const {};
  List<Map<String, dynamic>> _activities = const [];
  final Set<int> _expandedActivities = {};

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
          .fetchStudentPeriodicResults();
      final list = safeJsonMapList(res.data['data']);
      if (!mounted) return;
      setState(() {
        _fromCache = res.fromCache;
        _cachedAt = res.cachedAt;
        _ringkasan = safeJsonMap(res.data['ringkasan']);
        _activities = list;
        if (_expandedActivities.isEmpty && list.isNotEmpty) {
          _expandedActivities.add(safeJsonInt(list.first['activity_id']));
        }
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

  String _fmtDate(dynamic raw) {
    if (raw == null) return '-';
    final dt = DateTime.tryParse(raw.toString())?.toLocal();
    if (dt == null) return raw.toString();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surface,
      appBar: AuroraGlassAppBar(
        title: 'Hasil Asesmen Periodik',
        subtitle: 'Rekap hasil ujian tiap kegiatan',
        gradient: AppTheme.deltaGradient,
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
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _load,
                          child: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    children: [
                      if (_fromCache)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: OfflineSnapshotBanner(
                            fromCache: _fromCache,
                            cachedAt: _cachedAt,
                          ),
                        ),
                      _buildSummaryCard(),
                      const SizedBox(height: 14),
                      if (_activities.isEmpty)
                        const ModernCard(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 28),
                            child: Center(
                              child: Text(
                                'Belum ada riwayat hasil asesmen periodik.',
                                style: TextStyle(color: AppTheme.muted),
                              ),
                            ),
                          ),
                        )
                      else
                        ..._activities.map(_buildActivityCard),
                    ],
                  ),
                ),
    );
  }

  Widget _buildSummaryCard() {
    final totalKegiatan = safeJsonInt(_ringkasan['total_kegiatan']);
    final totalSesi = safeJsonInt(_ringkasan['total_sesi']);
    final totalLulus = safeJsonInt(_ringkasan['total_lulus']);
    final rataRata = (_ringkasan['rata_rata'] ?? 0).toString();

    return HeroAuroraCard(
      gradient: AppTheme.deltaGradient,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ringkasan Asesmen Periodik',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _kpiBox('Kegiatan', '$totalKegiatan'),
              const SizedBox(width: 8),
              _kpiBox('Sesi Ujian', '$totalSesi'),
              const SizedBox(width: 8),
              _kpiBox('Lulus', '$totalLulus'),
              const SizedBox(width: 8),
              _kpiBox('Rata-Rata', rataRata),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kpiBox(String label, String value) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _buildActivityCard(Map<String, dynamic> act) {
    final actId = safeJsonInt(act['activity_id']);
    final expanded = _expandedActivities.contains(actId);
    final sessions = safeJsonMapList(act['sessions']);
    final jenis = act['jenis_ujian']?.toString() ?? '-';
    final semester = act['semester']?.toString() ?? '-';
    final tp = act['tahun_pelajaran']?.toString() ?? '-';
    final tglMulai = act['tanggal_pelaksanaan'];
    final tglSelesai = act['tanggal_selesai'];

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ModernCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () {
                setState(() {
                  if (expanded) {
                    _expandedActivities.remove(actId);
                  } else {
                    _expandedActivities.add(actId);
                  }
                });
              },
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          act['nama_kegiatan']?.toString() ??
                              'Kegiatan Ujian',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (jenis != '-')
                              _badge(
                                jenis,
                                const Color(0xFFE0E7FF),
                                const Color(0xFF3730A3),
                              ),
                            if (tp != '-' || semester != '-')
                              _badge(
                                'TP $tp • $semester',
                                const Color(0xFFF1F5F9),
                                AppTheme.ink,
                              ),
                            _badge(
                              '${sessions.length} Sesi',
                              const Color(0xFFD1FAE5),
                              const Color(0xFF065F46),
                            ),
                          ],
                        ),
                        if (tglMulai != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${_fmtDate(tglMulai)}${tglSelesai != null ? ' – ${_fmtDate(tglSelesai)}' : ''}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(
                    expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: AppTheme.muted,
                  ),
                ],
              ),
            ),
            if (expanded) ...[
              const Divider(height: 20),
              ...sessions.map(_buildSessionRow),
            ],
          ],
        ),
      ),
    );
  }

  Widget _badge(String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        ),
      );

  Widget _buildSessionRow(Map<String, dynamic> s) {
    final sessionId = safeJsonInt(s['session_id']);
    final showResult = s['show_result'] == true;
    final lulus = s['lulus'] == true;
    final skor = s['skor'];
    final mode = s['mode']?.toString() ?? 'online';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: sessionId > 0
              ? () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => _PeriodicAnswerDetailScreen(
                        sessionId: sessionId,
                        namaSesi: s['nama_sesi']?.toString() ?? 'Detail Hasil Ujian',
                        sessionSummary: s,
                      ),
                    ),
                  );
                }
              : null,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.black12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s['mata_pelajaran']?.toString() ?? '-',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: AppTheme.primary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            s['nama_sesi']?.toString() ?? 'Sesi Ujian',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (showResult)
                      _badge(
                        'Skor ${skor ?? 0}',
                        lulus
                            ? const Color(0xFFD1FAE5)
                            : const Color(0xFFFEE2E2),
                        lulus
                            ? const Color(0xFF065F46)
                            : const Color(0xFF991B1B),
                      )
                    else
                      _badge(
                        'Nilai Disembunyikan',
                        const Color(0xFFF1F5F9),
                        AppTheme.muted,
                      ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: AppTheme.muted,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  safeJsonInt(s['total_soal']) > 0
                      ? 'Mode: ${mode == 'paper' ? 'Kertas (LJK)' : 'Online CBT'} • Dijawab ${s['dijawab'] ?? 0}/${s['total_soal'] ?? 0}'
                          '${showResult && s['benar'] != null ? ' • Benar ${s['benar']}' : ''}'
                      : 'Ketuk untuk lihat detail hasil ujian',
                  style: const TextStyle(fontSize: 11.5, color: AppTheme.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PeriodicAnswerDetailScreen extends ConsumerStatefulWidget {
  const _PeriodicAnswerDetailScreen({
    required this.sessionId,
    required this.namaSesi,
    this.sessionSummary = const {},
  });

  final int sessionId;
  final String namaSesi;
  final Map<String, dynamic> sessionSummary;

  @override
  ConsumerState<_PeriodicAnswerDetailScreen> createState() =>
      _PeriodicAnswerDetailScreenState();
}

class _PeriodicAnswerDetailScreenState
    extends ConsumerState<_PeriodicAnswerDetailScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _result = const {};
  List<Map<String, dynamic>> _questions = const [];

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
          .fetchStudentAnswerDetail(widget.sessionId);
      if (!mounted) return;
      if (res['success'] != true) {
        setState(() {
          _loading = false;
          _error = res['message']?.toString() ?? 'Detail hasil belum tersedia.';
        });
        return;
      }
      setState(() {
        _result = safeJsonMap(res['result']);
        _questions = safeJsonMapList(res['questions'] ?? res['data']);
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

  @override
  Widget build(BuildContext context) {
    final mapel = widget.sessionSummary['mata_pelajaran']?.toString() ?? '';
    final skor = (_result['skor'] ?? widget.sessionSummary['skor'] ?? 0).toString();
    final lulus = _result['lulus'] == true ||
        _result['lulus'] == 1 ||
        widget.sessionSummary['lulus'] == true;
    final benar = safeJsonInt(_result['benar'] ?? widget.sessionSummary['benar']);
    final total =
        safeJsonInt(_result['total_soal'] ?? widget.sessionSummary['total_soal']);
    final dijawab =
        safeJsonInt(_result['dijawab'] ?? widget.sessionSummary['dijawab']);

    return Scaffold(
      backgroundColor: AppTheme.surface,
      appBar: AuroraGlassAppBar(
        title: widget.namaSesi,
        subtitle: mapel.isNotEmpty ? mapel : 'Detail hasil ujian',
        gradient: AppTheme.deltaGradient,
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
                    HeroAuroraCard(
                      gradient: AppTheme.deltaGradient,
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
                                        fontSize: 30,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: lulus
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFFEF4444),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  lulus ? 'LULUS' : 'BELUM TUNTAS',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              _pill('Benar $benar/$total'),
                              _pill('Dijawab $dijawab/$total'),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_questions.isEmpty)
                      const ModernCard(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(
                            child: Text(
                              'Rincian butir soal tidak tersedia untuk sesi ini.',
                              style: TextStyle(color: AppTheme.muted),
                            ),
                          ),
                        ),
                      )
                    else
                      ..._questions.asMap().entries.map((entry) {
                        final i = entry.key;
                        final q = entry.value;
                        final isCorrect =
                            q['is_correct'] == true || q['is_correct'] == 1;
                        final jawaban = q['jawaban_siswa']?.toString() ??
                            q['jawaban']?.toString() ??
                            '';
                        final options = safeJsonMapList(q['options']);
                        final pembahasan = q['pembahasan']?.toString() ?? '';

                        List<int> selectedIds = [];
                        if (jawaban.trim().startsWith('[')) {
                          try {
                            final parsed = jsonDecode(jawaban);
                            if (parsed is List) {
                              selectedIds =
                                  parsed.map((e) => safeJsonInt(e)).toList();
                            }
                          } catch (_) {}
                        }

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: ModernCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isCorrect
                                        ? const Color(0xFFD1FAE5)
                                        : const Color(0xFFFEE2E2),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'Soal #${i + 1} • ${isCorrect ? 'Benar' : 'Salah'}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: isCorrect
                                          ? const Color(0xFF065F46)
                                          : const Color(0xFF991B1B),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                QuestionHtmlView(
                                  htmlContent: q['pertanyaan']?.toString() ?? '',
                                  minHeight: 36,
                                ),
                                const SizedBox(height: 8),
                                if (options.isNotEmpty)
                                  ...options.map((o) {
                                    final oid = safeJsonInt(o['id']);
                                    final optCorrect = o['is_correct'] == true ||
                                        o['is_correct'] == 1;
                                    final picked = selectedIds.isNotEmpty
                                        ? selectedIds.contains(oid)
                                        : jawaban == oid.toString();
                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 6),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: optCorrect
                                            ? const Color(0xFFECFDF5)
                                            : picked
                                                ? const Color(0xFFFEF2F2)
                                                : Colors.transparent,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: optCorrect
                                              ? const Color(0xFF10B981)
                                              : picked
                                                  ? const Color(0xFFEF4444)
                                                  : Colors.black12,
                                        ),
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Icon(
                                            optCorrect
                                                ? Icons.check_circle_rounded
                                                : picked
                                                    ? Icons.cancel_rounded
                                                    : Icons
                                                        .radio_button_unchecked_rounded,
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
                                              htmlContent:
                                                  o['teks_opsi']?.toString() ??
                                                      '',
                                              minHeight: 24,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  })
                                else
                                  Text(
                                    'Jawaban Anda: ${jawaban.isEmpty ? '-' : jawaban}',
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                if (pembahasan.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEFF6FF),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: QuestionHtmlView(
                                      htmlContent: pembahasan,
                                      minHeight: 28,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }),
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
}
