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
  int? _selectedActivityId;

  String? _harianTp;
  String? _harianSem;
  String? _harianMapel;
  final Set<String> _expandedHarianPeriods = {};
  final Set<String> _expandedHarianSubjects = {};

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
        if (_selectedActivityId != null &&
            !list.any(
                (a) => safeJsonInt(a['activity_id']) == _selectedActivityId)) {
          _selectedActivityId = null;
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

  String _fmtScore(dynamic raw) {
    if (raw == null) return '0';
    final d = raw is num ? raw.toDouble() : double.tryParse(raw.toString()) ?? 0;
    if (d == d.roundToDouble()) return d.toInt().toString();
    return d.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  @override
  Widget build(BuildContext context) {
    final visibleActivities = _selectedActivityId == null
        ? _activities
        : _activities
            .where((a) => safeJsonInt(a['activity_id']) == _selectedActivityId)
            .toList();

    return Scaffold(
      backgroundColor: AppTheme.surface,
      appBar: AuroraGlassAppBar(
        title: 'Hasil Asesmen Periodik',
        subtitle: 'Rekap nilai & detail ujian siswa',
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
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Icon(
                            Icons.cloud_off_rounded,
                            color: Color(0xFFDC2626),
                            size: 28,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: _load,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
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
                      if (_activities.length > 1) ...[
                        const SizedBox(height: 12),
                        _buildActivityFilterRow(),
                      ],
                      const SizedBox(height: 14),
                      if (visibleActivities.isEmpty)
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
                        ...visibleActivities.map(_buildActivityCard),
                    ],
                  ),
                ),
    );
  }

  Widget _buildSummaryCard() {
    final totalKegiatan = safeJsonInt(_ringkasan['total_kegiatan']);
    final totalSesi = safeJsonInt(_ringkasan['total_sesi']);
    final totalLulus = safeJsonInt(_ringkasan['total_lulus']);
    final rataRata = _fmtScore(_ringkasan['rata_rata']);
    final ratio = totalSesi > 0 ? (totalLulus / totalSesi).clamp(0.0, 1.0) : 0.0;
    final pct = (ratio * 100).round();

    return HeroAuroraCard(
      gradient: AppTheme.deltaGradient,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.analytics_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Capaian Asesmen Periodik',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Akumulasi seluruh kegiatan ujian',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  '$pct% Tuntas',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _kpiBox(Icons.event_note_rounded, 'Kegiatan', '$totalKegiatan'),
              const SizedBox(width: 8),
              _kpiBox(Icons.quiz_rounded, 'Sesi', '$totalSesi'),
              const SizedBox(width: 8),
              _kpiBox(Icons.verified_rounded, 'Tuntas', '$totalLulus'),
              const SizedBox(width: 8),
              _kpiBox(Icons.insights_rounded, 'Rata-Rata', rataRata),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: Colors.white.withValues(alpha: 0.18),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF34D399)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kpiBox(IconData icon, String label, String value) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: Column(
            children: [
              Icon(icon, size: 14, color: Colors.white70),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 1),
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

  Widget _buildActivityFilterRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _filterChip(
            label: 'Semua (${_activities.length})',
            selected: _selectedActivityId == null,
            onTap: () => setState(() => _selectedActivityId = null),
          ),
          ..._activities.map((a) {
            final id = safeJsonInt(a['activity_id']);
            return Padding(
              padding: const EdgeInsets.only(left: 8),
              child: _filterChip(
                label: _activityDisplayName(a),
                selected: _selectedActivityId == id,
                onTap: () {
                  setState(() {
                    _selectedActivityId = id;
                    _expandedActivities.add(id);
                  });
                },
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _filterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppTheme.primary : AppTheme.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppTheme.ink,
          ),
        ),
      ),
    );
  }

  String _activityDisplayName(Map<String, dynamic> act) {
    final id = safeJsonInt(act['activity_id']);
    final raw = act['nama_kegiatan']?.toString() ?? 'Kegiatan Ujian';
    if (id == 0 || raw == 'Asesmen Capaian Pembelajaran') {
      return 'Asesmen Harian / Proses';
    }
    return raw;
  }

  bool _isHarianActivity(Map<String, dynamic> act) {
    return safeJsonInt(act['activity_id']) == 0 ||
        _activityDisplayName(act) == 'Asesmen Harian / Proses';
  }

  String _sessionTp(Map<String, dynamic> s) {
    final raw = s['tahun_pelajaran']?.toString().trim() ?? '';
    if (raw.isNotEmpty && raw != '-') return raw;
    final dt = DateTime.tryParse(s['waktu_selesai']?.toString() ?? '')?.toLocal();
    if (dt == null) return 'Lainnya';
    return dt.month >= 7 ? '${dt.year}/${dt.year + 1}' : '${dt.year - 1}/${dt.year}';
  }

  String _sessionSem(Map<String, dynamic> s) {
    final raw = s['semester']?.toString().trim() ?? '';
    if (raw.isNotEmpty && raw != '-') return raw;
    final dt = DateTime.tryParse(s['waktu_selesai']?.toString() ?? '')?.toLocal();
    if (dt == null) return 'Lainnya';
    return dt.month >= 7 ? 'Ganjil' : 'Genap';
  }

  Widget _buildActivityCard(Map<String, dynamic> act) {
    final actId = safeJsonInt(act['activity_id']);
    final expanded = _expandedActivities.contains(actId);
    final sessions = safeJsonMapList(act['sessions']);
    final jenis = act['jenis_ujian']?.toString() ?? '-';
    final semester = act['semester']?.toString() ?? '-';
    final tp = act['tahun_pelajaran']?.toString() ?? '-';
    final tglMulai = act['tanggal_pelaksanaan'];
    final tglSelesai = act['tanggal_selesai'];

    double sumSkor = 0;
    int lulusCount = 0;
    for (final s in sessions) {
      final v = s['skor'];
      sumSkor += v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
      if (s['lulus'] == true) lulusCount += 1;
    }
    final avgAct = sessions.isNotEmpty
        ? _fmtScore(sumSkor / sessions.length)
        : '0';

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: ModernCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(12),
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: AppTheme.deltaGradient,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.assignment_turned_in_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _activityDisplayName(act),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          [
                            if (jenis != '-') jenis,
                            if (tp != '-' || semester != '-')
                              'TP $tp • $semester',
                          ].join(' • '),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (tglMulai != null) ...[
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(Icons.calendar_today_rounded,
                                  size: 11, color: AppTheme.muted),
                              const SizedBox(width: 4),
                              Text(
                                '${_fmtDate(tglMulai)}${tglSelesai != null ? ' – ${_fmtDate(tglSelesai)}' : ''}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.muted,
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _badge(
                              '${sessions.length} Sesi',
                              const Color(0xFFE0E7FF),
                              const Color(0xFF3730A3),
                            ),
                            _badge(
                              'Tuntas $lulusCount/${sessions.length}',
                              const Color(0xFFD1FAE5),
                              const Color(0xFF065F46),
                            ),
                            _badge(
                              'Rata-rata $avgAct',
                              const Color(0xFFFEF3C7),
                              const Color(0xFF92400E),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      expanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: AppTheme.ink,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
            if (expanded) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1, color: AppTheme.cardBorder),
              ),
              if (_isHarianActivity(act))
                _buildHarianGroupedContent(sessions)
              else
                ...sessions.map(_buildSessionRow),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHarianGroupedContent(List<Map<String, dynamic>> sessions) {
    final tpList = sessions.map(_sessionTp).toSet().toList()..sort((a, b) => b.compareTo(a));
    final semList = sessions.map(_sessionSem).toSet().toList()..sort();
    final mapelList = sessions
        .map((s) => s['mata_pelajaran']?.toString() ?? '-')
        .toSet()
        .toList()
      ..sort();

    final activeTp =
        (_harianTp != null && tpList.contains(_harianTp)) ? _harianTp : null;
    final activeSem =
        (_harianSem != null && semList.contains(_harianSem)) ? _harianSem : null;
    final activeMapel = (_harianMapel != null && mapelList.contains(_harianMapel))
        ? _harianMapel
        : null;

    final filtered = sessions.where((s) {
      if (activeTp != null && _sessionTp(s) != activeTp) return false;
      if (activeSem != null && _sessionSem(s) != activeSem) return false;
      if (activeMapel != null &&
          (s['mata_pelajaran']?.toString() ?? '-') != activeMapel) {
        return false;
      }
      return true;
    }).toList();

    // Kelompokkan: Tahun Pelajaran & Semester -> Mata Pelajaran
    final byPeriod = <String, List<Map<String, dynamic>>>{};
    for (final s in filtered) {
      final periodKey = 'TP ${_sessionTp(s)} • ${_sessionSem(s)}';
      byPeriod.putIfAbsent(periodKey, () => []).add(s);
    }

    if (_expandedHarianPeriods.isEmpty && byPeriod.isNotEmpty) {
      _expandedHarianPeriods.add(byPeriod.keys.first);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Filter Tahun Pelajaran, Semester, Mata Pelajaran
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.cardBorder),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _compactDropdown(
                      label: 'Tahun Pelajaran',
                      value: activeTp,
                      items: tpList,
                      onChanged: (v) => setState(() => _harianTp = v),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _compactDropdown(
                      label: 'Semester',
                      value: activeSem,
                      items: semList,
                      onChanged: (v) => setState(() => _harianSem = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _compactDropdown(
                label: 'Mata Pelajaran',
                value: activeMapel,
                items: mapelList,
                onChanged: (v) => setState(() => _harianMapel = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(
              child: Text(
                'Tidak ada asesmen yang sesuai filter.',
                style: TextStyle(color: AppTheme.muted, fontSize: 12.5),
              ),
            ),
          )
        else
          ...byPeriod.entries.map((periodEntry) {
            final periodKey = periodEntry.key;
            final periodSessions = periodEntry.value;
            final periodExpanded = _expandedHarianPeriods.contains(periodKey);

            // Kelompokkan per Mata Pelajaran di dalam periode ini
            final bySubject = <String, List<Map<String, dynamic>>>{};
            for (final s in periodSessions) {
              final m = s['mata_pelajaran']?.toString() ?? '-';
              bySubject.putIfAbsent(m, () => []).add(s);
            }
            final sortedSubjects = bySubject.keys.toList()..sort();

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.cardBorder),
              ),
              child: Column(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      setState(() {
                        if (periodExpanded) {
                          _expandedHarianPeriods.remove(periodKey);
                        } else {
                          _expandedHarianPeriods.add(periodKey);
                        }
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_month_rounded,
                              size: 16, color: AppTheme.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              periodKey,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: AppTheme.ink,
                              ),
                            ),
                          ),
                          _badge(
                            '${periodSessions.length} Sesi',
                            const Color(0xFFE0E7FF),
                            const Color(0xFF3730A3),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            periodExpanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: AppTheme.muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (periodExpanded)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                      child: Column(
                        children: sortedSubjects.map((subj) {
                          final subjSessions = bySubject[subj]!;
                          final subjKey = '$periodKey|$subj';
                          final subjExpanded =
                              _expandedHarianSubjects.contains(subjKey);

                          double sum = 0;
                          int tuntas = 0;
                          for (final s in subjSessions) {
                            final v = s['skor'];
                            sum += v is num
                                ? v.toDouble()
                                : double.tryParse('$v') ?? 0;
                            if (s['lulus'] == true) tuntas += 1;
                          }
                          final avg =
                              _fmtScore(sum / subjSessions.length);

                          return Container(
                            margin: const EdgeInsets.only(top: 8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.cardBorder),
                            ),
                            child: Column(
                              children: [
                                InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () {
                                    setState(() {
                                      if (subjExpanded) {
                                        _expandedHarianSubjects
                                            .remove(subjKey);
                                      } else {
                                        _expandedHarianSubjects.add(subjKey);
                                      }
                                    });
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 10),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                subj,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 13,
                                                  color: AppTheme.primary,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                '${subjSessions.length} asesmen • Tuntas $tuntas/${subjSessions.length} • Rata-rata $avg',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: AppTheme.muted,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(
                                          subjExpanded
                                              ? Icons.keyboard_arrow_up_rounded
                                              : Icons
                                                  .keyboard_arrow_down_rounded,
                                          size: 18,
                                          color: AppTheme.muted,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (subjExpanded)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        10, 0, 10, 4),
                                    child: Column(
                                      children: subjSessions
                                          .map(_buildSessionRow)
                                          .toList(),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _compactDropdown({
    required String label,
    required String? value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String?>(
      key: ValueKey('harian_dd_${label}_${value ?? "all"}'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 11.5, color: AppTheme.muted),
        isDense: true,
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppTheme.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppTheme.cardBorder),
        ),
      ),
      style: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: AppTheme.ink,
      ),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Semua', overflow: TextOverflow.ellipsis),
        ),
        ...items.map(
          (item) => DropdownMenuItem<String?>(
            value: item,
            child: Text(item, overflow: TextOverflow.ellipsis),
          ),
        ),
      ],
      onChanged: onChanged,
    );
  }

  Widget _badge(String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: fg,
          ),
        ),
      );

  Widget _buildSessionRow(Map<String, dynamic> s) {
    final sessionId = safeJsonInt(s['session_id']);
    final showResult = s['show_result'] == true;
    final lulus = s['lulus'] == true;
    final skorText = _fmtScore(s['skor']);
    final mode = s['mode']?.toString() ?? 'online';
    final totalSoal = safeJsonInt(s['total_soal']);
    final benar = safeJsonInt(s['benar']);
    final dijawab = safeJsonInt(s['dijawab']);
    final accuracy = totalSoal > 0 ? (benar / totalSoal).clamp(0.0, 1.0) : 0.0;

    final accentColor = !showResult
        ? AppTheme.muted
        : lulus
            ? const Color(0xFF059669)
            : const Color(0xFFDC2626);
    final scoreBg = !showResult
        ? const Color(0xFFF1F5F9)
        : lulus
            ? const Color(0xFFECFDF5)
            : const Color(0xFFFEF2F2);
    final scoreBorder = !showResult
        ? AppTheme.cardBorder
        : lulus
            ? const Color(0xFFA7F3D0)
            : const Color(0xFFFECACA);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: sessionId > 0
              ? () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => _PeriodicAnswerDetailScreen(
                        sessionId: sessionId,
                        namaSesi:
                            s['nama_sesi']?.toString() ?? 'Detail Hasil Ujian',
                        sessionSummary: s,
                      ),
                    ),
                  );
                }
              : null,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.cardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(width: 4.5, color: accentColor),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                        s['nama_sesi']?.toString() ??
                                            'Sesi Ujian',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5,
                                          color: AppTheme.ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  constraints:
                                      const BoxConstraints(minWidth: 64),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: scoreBg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: scoreBorder),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        showResult ? skorText : '-',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 15,
                                          color: accentColor,
                                          height: 1.1,
                                        ),
                                      ),
                                      const SizedBox(height: 1),
                                      Text(
                                        !showResult
                                            ? 'TERTUTUP'
                                            : lulus
                                                ? 'TUNTAS'
                                                : 'BELUM TUNTAS',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 9,
                                          letterSpacing: 0.4,
                                          color: accentColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: AppTheme.muted,
                                ),
                              ],
                            ),
                            if (totalSoal > 0) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Icon(
                                    mode == 'paper'
                                        ? Icons.description_outlined
                                        : Icons.laptop_chromebook_rounded,
                                    size: 12.5,
                                    color: AppTheme.muted,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    mode == 'paper' ? 'LJK' : 'CBT',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  const Icon(Icons.check_circle_outline_rounded,
                                      size: 12.5, color: Color(0xFF059669)),
                                  const SizedBox(width: 3),
                                  Text(
                                    'Benar $benar/$totalSoal',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    'Dijawab $dijawab/$totalSoal',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: accuracy,
                                  minHeight: 4,
                                  backgroundColor: const Color(0xFFF1F5F9),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      accentColor),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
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
  String _filter = 'all'; // all | correct | wrong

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
          _error =
              res['message']?.toString() ?? 'Detail hasil belum tersedia.';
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

  String _fmtScore(dynamic raw) {
    if (raw == null) return '0';
    final d = raw is num ? raw.toDouble() : double.tryParse(raw.toString()) ?? 0;
    if (d == d.roundToDouble()) return d.toInt().toString();
    return d.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  @override
  Widget build(BuildContext context) {
    final mapel = widget.sessionSummary['mata_pelajaran']?.toString() ?? '';
    final skor =
        _fmtScore(_result['skor'] ?? widget.sessionSummary['skor'] ?? 0);
    final lulus = _result['lulus'] == true ||
        _result['lulus'] == 1 ||
        widget.sessionSummary['lulus'] == true;
    final benar =
        safeJsonInt(_result['benar'] ?? widget.sessionSummary['benar']);
    final total =
        safeJsonInt(_result['total_soal'] ?? widget.sessionSummary['total_soal']);
    final dijawab =
        safeJsonInt(_result['dijawab'] ?? widget.sessionSummary['dijawab']);

    final indexedQuestions = _questions.asMap().entries.where((entry) {
      if (_filter == 'all') return true;
      final ok =
          entry.value['is_correct'] == true || entry.value['is_correct'] == 1;
      return _filter == 'correct' ? ok : !ok;
    }).toList();

    final wrongCount = _questions
        .where((q) => q['is_correct'] != true && q['is_correct'] != 1)
        .length;
    final rightCount = _questions.length - wrongCount;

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
                                        fontSize: 32,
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
                                  lulus ? 'TUNTAS' : 'BELUM TUNTAS',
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
                    if (_questions.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _detailFilterPill(
                              'Semua (${_questions.length})',
                              'all',
                            ),
                            const SizedBox(width: 8),
                            _detailFilterPill(
                              'Benar ($rightCount)',
                              'correct',
                            ),
                            const SizedBox(width: 8),
                            _detailFilterPill(
                              'Salah ($wrongCount)',
                              'wrong',
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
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
                      ...indexedQuestions.map((entry) {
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
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: isCorrect
                                            ? const Color(0xFFD1FAE5)
                                            : const Color(0xFFFEE2E2),
                                        borderRadius:
                                            BorderRadius.circular(999),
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
                                  ],
                                ),
                                const SizedBox(height: 10),
                                QuestionHtmlView(
                                  htmlContent: q['pertanyaan']?.toString() ?? '',
                                  minHeight: 36,
                                ),
                                const SizedBox(height: 10),
                                if (options.isNotEmpty)
                                  ...options.asMap().entries.map((optEntry) {
                                    final idx = optEntry.key;
                                    final o = optEntry.value;
                                    final letter = String.fromCharCode(65 + idx);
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
                                                : const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: optCorrect
                                              ? const Color(0xFF10B981)
                                              : picked
                                                  ? const Color(0xFFEF4444)
                                                  : AppTheme.cardBorder,
                                        ),
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: 24,
                                            height: 24,
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: optCorrect
                                                  ? const Color(0xFF10B981)
                                                  : picked
                                                      ? const Color(0xFFEF4444)
                                                      : Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(
                                                color: optCorrect
                                                    ? const Color(0xFF10B981)
                                                    : picked
                                                        ? const Color(
                                                            0xFFEF4444)
                                                        : Colors.black26,
                                              ),
                                            ),
                                            child: Text(
                                              letter,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: (optCorrect || picked)
                                                    ? Colors.white
                                                    : AppTheme.ink,
                                              ),
                                            ),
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
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      'Jawaban Anda: ${jawaban.isEmpty ? '-' : jawaban}',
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
                                      border: Border.all(
                                        color: const Color(0xFFBFDBFE),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Row(
                                          children: [
                                            Icon(
                                              Icons.lightbulb_outline_rounded,
                                              size: 15,
                                              color: Color(0xFF2563EB),
                                            ),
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
                                          minHeight: 28,
                                        ),
                                      ],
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

  Widget _detailFilterPill(String label, String value) {
    final selected = _filter == value;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: () => setState(() => _filter = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppTheme.primary : AppTheme.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppTheme.ink,
          ),
        ),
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
