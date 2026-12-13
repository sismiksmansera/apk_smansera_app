import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../sismik/data/sismik_repository.dart';
import '../../sismik/presentation/guru_bk_widgets.dart';
import '../data/delta_repository.dart';
import 'delta_session_editor_screen.dart';

class DeltaTeacherSessionsScreen extends ConsumerStatefulWidget {
  const DeltaTeacherSessionsScreen({super.key});

  @override
  ConsumerState<DeltaTeacherSessionsScreen> createState() =>
      _DeltaTeacherSessionsScreenState();
}

class _DeltaTeacherSessionsScreenState
    extends ConsumerState<DeltaTeacherSessionsScreen> {
  final _searchCtrl = TextEditingController();
  String _activityFilter = '';
  String _subjectFilter = '';
  String _rombelFilter = '';
  String _dateFilter = '';

  List<Map<String, dynamic>> _sessions = [];
  List<Map<String, dynamic>> _activities = [];
  bool _loading = true;
  String? _error;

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
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(deltaRepositoryProvider);
      final results = await Future.wait([
        repo.fetchTeacherSessions(),
        repo.fetchTeacherActivities(),
      ]);
      if (mounted) {
        setState(() {
          _sessions = results[0];
          _activities = results[1];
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

  List<String> _extractSubjects(Map<String, dynamic> s) {
    final cats = safeJsonMapList(s['categories']);
    final out = <String>{};
    for (final c in cats) {
      final exam = safeJsonMap(c['exam']);
      final subj = safeJsonMap(exam['subject']);
      final name = (subj['nama'] ?? exam['kategori'] ?? '').toString().trim();
      if (name.isNotEmpty) out.add(name);
    }
    return out.toList();
  }

  List<Map<String, dynamic>> _extractRombels(Map<String, dynamic> s) {
    return safeJsonMapList(s['rombelSummary']);
  }

  List<String> get _availableSubjects {
    final set = <String>{};
    for (final s in _sessions) {
      set.addAll(_extractSubjects(s));
    }
    return set.toList()..sort();
  }

  List<String> get _availableRombels {
    final set = <String>{};
    for (final s in _sessions) {
      for (final r in _extractRombels(s)) {
        final name = (r['rombel'] ?? '').toString().trim();
        if (name.isNotEmpty) set.add(name);
      }
    }
    return set.toList()..sort();
  }

  List<Map<String, dynamic>> get _filteredSessions {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _sessions.where((s) {
      if (_activityFilter == 'none' && s['exam_activity_id'] != null) {
        return false;
      }
      if (_activityFilter.isNotEmpty &&
          _activityFilter != 'none' &&
          '${s['exam_activity_id'] ?? ''}' != _activityFilter) {
        return false;
      }
      if (_subjectFilter.isNotEmpty &&
          !_extractSubjects(s).contains(_subjectFilter)) {
        return false;
      }
      if (_rombelFilter.isNotEmpty) {
        final hasR = _extractRombels(s)
            .any((r) => (r['rombel'] ?? '').toString() == _rombelFilter);
        if (!hasR) return false;
      }
      if (_dateFilter.isNotEmpty) {
        final wm = (s['waktu_mulai'] ?? '').toString();
        final dt = DateTime.tryParse(wm);
        final dStr = dt != null
            ? DateFormat('yyyy-MM-dd').format(dt.toLocal())
            : (wm.length >= 10 ? wm.substring(0, 10) : '');
        if (dStr != _dateFilter) return false;
      }
      if (q.isEmpty) return true;
      final hay =
          '${s['nama_sesi'] ?? ''} ${s['token'] ?? ''} ${_extractSubjects(s).join(' ')}'
              .toLowerCase();
      return hay.contains(q);
    }).toList();
  }

  String _formatDateTime(dynamic raw) {
    final str = (raw ?? '').toString().trim();
    if (str.isEmpty) return '-';
    final dt = DateTime.tryParse(str);
    if (dt == null) return str;
    return DateFormat('dd MMM yyyy • HH:mm').format(dt.toLocal());
  }

  String _modeLabel(String mode) {
    switch (mode) {
      case 'paper':
        return 'Kertas LJK';
      case 'paper_paket':
        return 'Paket Soal';
      default:
        return 'Digital CBT';
    }
  }

  Future<void> _showCategoriesModal(
      String sessionName, Map<String, dynamic> session) async {
    final cats = safeJsonMapList(session['categories']);
    await showBkFormModal<void>(
      context: context,
      title: 'Kategori Bank Soal',
      subtitle: sessionName,
      child: Column(
        children: cats.isEmpty
            ? const [Text('Belum ada kategori soal.')]
            : cats.map((c) {
                final exam = safeJsonMap(c['exam']);
                final subj = safeJsonMap(exam['subject']);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.cardBorder),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppTheme.indigo.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.library_books_rounded,
                            color: AppTheme.indigo, size: 18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (exam['kategori'] ?? '-').toString(),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                            Text(
                              (subj['nama'] ?? '-').toString(),
                              style: const TextStyle(
                                  fontSize: 11.5, color: AppTheme.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
      ),
    );
  }

  Future<void> _showRombelStudentsModal(
      String sessionName, String rombel) async {
    final repo = ref.read(deltaRepositoryProvider);
    final cd = await repo.fetchSessionCreateData();
    if (!mounted) return;
    final all = safeJsonMapList(cd['students']);
    final students = all
        .where((st) => (st['kelas'] ?? '').toString() == rombel)
        .toList()
      ..sort((a, b) => (a['nama'] ?? '')
          .toString()
          .compareTo((b['nama'] ?? '').toString()));

    await showBkFormModal<void>(
      context: context,
      title: 'Peserta Rombel $rombel',
      subtitle: '$sessionName • ${students.length} siswa',
      child: Column(
        children: students.isEmpty
            ? const [Text('Tidak ada siswa ditemukan di rombel ini.')]
            : students
                .map((st) => ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 15,
                        backgroundColor:
                            AppTheme.secondary.withValues(alpha: 0.14),
                        child: const Icon(Icons.person_rounded,
                            size: 16, color: AppTheme.secondary),
                      ),
                      title: Text((st['nama'] ?? '-').toString(),
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600)),
                      subtitle: Text('NISN ${st['nisn'] ?? '-'}',
                          style: const TextStyle(fontSize: 11.5)),
                    ))
                .toList(),
      ),
    );
  }

  Future<void> _openShareModal(int sessionId, String sessionName) async {
    final repo = ref.read(deltaRepositoryProvider);
    final teachers = await repo.fetchAllTeachers();
    var shares = await repo.fetchSessionShares(sessionId);
    if (!mounted) return;

    final searchCtrl = TextEditingController();
    await showBkFormModal<void>(
      context: context,
      title: 'Bagikan Sesi Ujian',
      subtitle: sessionName,
      child: StatefulBuilder(
        builder: (ctx, setModal) {
          final q = searchCtrl.text.trim().toLowerCase();
          final sharedNips =
              shares.map((s) => (s['shared_with_nip'] ?? '').toString()).toSet();
          final candidates = teachers.where((t) {
            final nip = (t['nip'] ?? '').toString();
            if (sharedNips.contains(nip)) return false;
            if (q.isEmpty) return true;
            return '${t['nama'] ?? ''} $nip'.toLowerCase().contains(q);
          }).toList();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Guru yang Memiliki Akses',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              const SizedBox(height: 6),
              if (shares.isEmpty)
                const Text('Belum dibagikan ke guru lain.',
                    style: TextStyle(fontSize: 12, color: AppTheme.muted))
              else
                ...shares.map((sh) {
                  final nip = (sh['shared_with_nip'] ?? '').toString();
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  (sh['shared_with_name'] ?? nip).toString(),
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700)),
                              Text('NIP $nip',
                                  style: const TextStyle(
                                      fontSize: 11, color: AppTheme.muted)),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded,
                              color: Color(0xFFDC2626), size: 18),
                          onPressed: () async {
                            await repo.removeSessionShare(sessionId, nip);
                            final next =
                                await repo.fetchSessionShares(sessionId);
                            setModal(() => shares = next);
                          },
                        ),
                      ],
                    ),
                  );
                }),
              const Divider(height: 18),
              TextField(
                controller: searchCtrl,
                onChanged: (_) => setModal(() {}),
                decoration: const InputDecoration(
                  hintText: 'Cari nama / NIP guru untuk dibagikan...',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 6),
              ...candidates.take(15).map((t) {
                final nip = (t['nip'] ?? '').toString();
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text((t['nama'] ?? '-').toString(),
                      style: const TextStyle(fontSize: 12.5)),
                  subtitle:
                      Text('NIP $nip', style: const TextStyle(fontSize: 11)),
                  trailing: FilledButton.tonal(
                    onPressed: () async {
                      await repo.addSessionShare(sessionId, nip);
                      final next = await repo.fetchSessionShares(sessionId);
                      setModal(() => shares = next);
                    },
                    child: const Text('Bagikan'),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sessions = _filteredSessions;
    final activeCount =
        _sessions.where((s) => (s['status'] ?? '') == 'active').length;
    final endedCount =
        _sessions.where((s) => (s['status'] ?? '') == 'ended').length;

    final hasFilter = _activityFilter.isNotEmpty ||
        _subjectFilter.isNotEmpty ||
        _rombelFilter.isNotEmpty ||
        _dateFilter.isNotEmpty ||
        _searchCtrl.text.trim().isNotEmpty;

    final activityLabel = _activityFilter.isEmpty
        ? 'Semua Kegiatan'
        : (_activityFilter == 'none'
            ? 'Tanpa Kegiatan'
            : (_activities.firstWhere(
                    (a) => '${a['id']}' == _activityFilter,
                    orElse: () => const {})['nama_kegiatan'] ??
                'Kegiatan')
                .toString());

    return Scaffold(
      appBar: const AuroraGlassAppBar(
        title: 'Sesi Ujian DELTA',
        subtitle: 'Pengaturan jadwal, kelompok soal & peserta',
        gradient: AppTheme.deltaGradient,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(
              builder: (_) => const DeltaSessionEditorScreen(),
            ))
            .then((saved) {
          if (saved == true) _load();
        }),
        backgroundColor: AppTheme.indigo,
        foregroundColor: Colors.white,
        elevation: 4,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Buat Sesi Baru'),
      ),
      body: ResponsiveBodyFrame(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? EmptyModernState(
                    icon: Icons.error_outline_rounded,
                    title: 'Gagal memuat sesi ujian',
                    subtitle: _error!,
                    action: FilledButton(
                      onPressed: _load,
                      child: const Text('Coba Lagi'),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
                      children: [
                        // Hero Summary Banner matching DeltaHub / GuruBkHome
                        HeroAuroraCard(
                          gradient: AppTheme.deltaGradient,
                          shadowColor: AppTheme.indigo,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(13),
                                      border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.28),
                                      ),
                                    ),
                                    child: const Icon(Icons.tune_rounded,
                                        color: Colors.white, size: 22),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Manajemen Sesi Ujian',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          'Atur jadwal, kelompok soal, token & akses guru',
                                          style: TextStyle(
                                            color: Colors.white
                                                .withValues(alpha: 0.85),
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  _HeroStatPill(
                                    label: 'Total Sesi',
                                    value: '${_sessions.length}',
                                    icon: Icons.layers_rounded,
                                  ),
                                  const SizedBox(width: 8),
                                  _HeroStatPill(
                                    label: 'Aktif',
                                    value: '$activeCount',
                                    icon: Icons.play_circle_fill_rounded,
                                  ),
                                  const SizedBox(width: 8),
                                  _HeroStatPill(
                                    label: 'Selesai',
                                    value: '$endedCount',
                                    icon: Icons.task_alt_rounded,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Dimensional Filter Card
                        ModernCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.filter_list_rounded,
                                      size: 18, color: AppTheme.indigo),
                                  const SizedBox(width: 6),
                                  const Text(
                                    'Filter & Pencarian',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                  const Spacer(),
                                  if (hasFilter)
                                    InkWell(
                                      onTap: () => setState(() {
                                        _activityFilter = '';
                                        _subjectFilter = '';
                                        _rombelFilter = '';
                                        _dateFilter = '';
                                        _searchCtrl.clear();
                                      }),
                                      child: const Text(
                                        'Reset',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFFDC2626),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _searchCtrl,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  hintText:
                                      'Cari nama sesi, token, atau mapel...',
                                  prefixIcon: Icon(Icons.search_rounded),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: BkDatePickerField(
                                      label: 'Kegiatan',
                                      compact: true,
                                      valueText: activityLabel,
                                      onTap: () async {
                                        final p =
                                            await showAuroraOptionPickerModal<
                                                String>(
                                          context: context,
                                          title: 'Filter Kegiatan Ujian',
                                          options: [
                                            const AuroraPickerOption(
                                                value: '',
                                                label: 'Semua Kegiatan'),
                                            const AuroraPickerOption(
                                                value: 'none',
                                                label: 'Tanpa Kegiatan'),
                                            ..._activities.map((a) =>
                                                AuroraPickerOption(
                                                  value: '${a['id']}',
                                                  label:
                                                      (a['nama_kegiatan'] ??
                                                              '-')
                                                          .toString(),
                                                )),
                                          ],
                                          currentValue: _activityFilter,
                                        );
                                        if (p != null) {
                                          setState(() => _activityFilter = p);
                                        }
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: BkDatePickerField(
                                      label: 'Mapel',
                                      compact: true,
                                      valueText: _subjectFilter.isEmpty
                                          ? 'Semua Mapel'
                                          : _subjectFilter,
                                      onTap: () async {
                                        final p =
                                            await showAuroraOptionPickerModal<
                                                String>(
                                          context: context,
                                          title: 'Filter Mata Pelajaran',
                                          options: [
                                            const AuroraPickerOption(
                                                value: '',
                                                label: 'Semua Mapel'),
                                            ..._availableSubjects.map((s) =>
                                                AuroraPickerOption(
                                                    value: s, label: s)),
                                          ],
                                          currentValue: _subjectFilter,
                                        );
                                        if (p != null) {
                                          setState(() => _subjectFilter = p);
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: BkDatePickerField(
                                      label: 'Rombel',
                                      compact: true,
                                      valueText: _rombelFilter.isEmpty
                                          ? 'Semua Rombel'
                                          : _rombelFilter,
                                      onTap: () async {
                                        final p =
                                            await showAuroraOptionPickerModal<
                                                String>(
                                          context: context,
                                          title: 'Filter Rombel',
                                          options: [
                                            const AuroraPickerOption(
                                                value: '',
                                                label: 'Semua Rombel'),
                                            ..._availableRombels.map((r) =>
                                                AuroraPickerOption(
                                                    value: r, label: r)),
                                          ],
                                          currentValue: _rombelFilter,
                                        );
                                        if (p != null) {
                                          setState(() => _rombelFilter = p);
                                        }
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: BkDatePickerField(
                                      label: 'Tanggal',
                                      compact: true,
                                      valueText: _dateFilter.isEmpty
                                          ? 'Semua Tanggal'
                                          : formatBkDate(_dateFilter),
                                      onTap: () async {
                                        final dt = await showDatePicker(
                                          context: context,
                                          initialDate:
                                              DateTime.tryParse(_dateFilter) ??
                                                  DateTime.now(),
                                          firstDate: DateTime(2023),
                                          lastDate: DateTime(2035),
                                        );
                                        if (dt != null) {
                                          setState(() => _dateFilter =
                                              DateFormat('yyyy-MM-dd')
                                                  .format(dt));
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        ModernSectionHeader(
                          title: 'Daftar Sesi Ujian (${sessions.length})',
                          subtitle:
                              'Ketuk mapel atau rombel pada kartu untuk melihat detail',
                          accentColor: AppTheme.indigo,
                        ),
                        const SizedBox(height: 10),

                        if (sessions.isEmpty)
                          const EmptyModernState(
                            icon: Icons.event_busy_rounded,
                            title: 'Belum ada sesi ujian',
                            subtitle:
                                'Ubah filter atau ketuk + Buat Sesi Baru.',
                          )
                        else
                          ...sessions.map((s) {
                            final id = safeJsonInt(s['id']);
                            final nama = (s['nama_sesi'] ?? '-').toString();
                            final status = (s['status'] ?? 'active').toString();
                            final mode = (s['mode'] ?? 'digital').toString();
                            final token = (s['token'] ?? '').toString();
                            final durasi = safeJsonInt(s['durasi']);
                            final isShared = s['is_shared'] == true;
                            final subjects = _extractSubjects(s);
                            final rombels = _extractRombels(s);
                            final activityName = (safeJsonMap(
                                        s['activity'])['nama_kegiatan'] ??
                                    s['nama_kegiatan'] ??
                                    '')
                                .toString();

                            final statusColor = status == 'active'
                                ? AppTheme.emerald
                                : (status == 'scheduled'
                                    ? AppTheme.primary
                                    : AppTheme.muted);
                            final statusLabel = status == 'active'
                                ? 'AKTIF'
                                : (status == 'scheduled'
                                    ? 'TERJADWAL'
                                    : 'SELESAI');

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: AppTheme.cardBorder),
                                boxShadow: AppTheme.softShadow(statusColor),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Container(width: 5, color: statusColor),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 6,
                                              children: [
                                                _StatusPill(
                                                    statusLabel, statusColor),
                                                _InfoBadge(
                                                  _modeLabel(mode),
                                                  Icons.devices_rounded,
                                                  AppTheme.indigo,
                                                ),
                                                if (token.isNotEmpty)
                                                  InkWell(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            999),
                                                    onTap: () {
                                                      Clipboard.setData(
                                                          ClipboardData(
                                                              text: token));
                                                      ScaffoldMessenger.of(
                                                              context)
                                                          .showSnackBar(
                                                        SnackBar(
                                                          content: Text(
                                                              'Token $token disalin'),
                                                        ),
                                                      );
                                                    },
                                                    child: _InfoBadge(
                                                      'Token: $token',
                                                      Icons.key_rounded,
                                                      AppTheme.primaryDark,
                                                    ),
                                                  ),
                                                if (isShared)
                                                  const _InfoBadge(
                                                    'Dibagikan',
                                                    Icons.people_rounded,
                                                    AppTheme.secondary,
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 10),
                                            Text(
                                              nama,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 15,
                                                color: AppTheme.ink,
                                              ),
                                            ),
                                            if (activityName.isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                activityName,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppTheme.indigo,
                                                ),
                                              ),
                                            ],
                                            const SizedBox(height: 10),
                                            Container(
                                              padding: const EdgeInsets.all(10),
                                              decoration: BoxDecoration(
                                                color: AppTheme.surface,
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: Row(
                                                children: [
                                                  const Icon(
                                                    Icons.schedule_rounded,
                                                    size: 16,
                                                    color: AppTheme.primary,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Text(
                                                      '${_formatDateTime(s['waktu_mulai'])} — ${_formatDateTime(s['waktu_selesai'])}',
                                                      style: const TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: AppTheme.ink,
                                                      ),
                                                    ),
                                                  ),
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 8,
                                                        vertical: 3),
                                                    decoration: BoxDecoration(
                                                      color: Colors.white,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8),
                                                      border: Border.all(
                                                          color: AppTheme
                                                              .cardBorder),
                                                    ),
                                                    child: Text(
                                                      '$durasi mnt',
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color:
                                                            AppTheme.primaryDark,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (subjects.isNotEmpty) ...[
                                              const SizedBox(height: 10),
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 6,
                                                children: subjects
                                                    .map((sub) => InkWell(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(10),
                                                          onTap: () =>
                                                              _showCategoriesModal(
                                                                  nama, s),
                                                          child: Container(
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                                    horizontal:
                                                                        9,
                                                                    vertical:
                                                                        5),
                                                            decoration:
                                                                BoxDecoration(
                                                              color: AppTheme
                                                                  .indigo
                                                                  .withValues(
                                                                      alpha:
                                                                          0.09),
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          10),
                                                            ),
                                                            child: Row(
                                                              mainAxisSize:
                                                                  MainAxisSize
                                                                      .min,
                                                              children: [
                                                                const Icon(
                                                                  Icons
                                                                      .menu_book_rounded,
                                                                  size: 13,
                                                                  color: AppTheme
                                                                      .indigo,
                                                                ),
                                                                const SizedBox(
                                                                    width: 5),
                                                                Text(
                                                                  sub,
                                                                  style: const TextStyle(
                                                                      fontSize:
                                                                          11.5,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w700,
                                                                      color: AppTheme
                                                                          .indigo),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ))
                                                    .toList(),
                                              ),
                                            ],
                                            if (rombels.isNotEmpty) ...[
                                              const SizedBox(height: 8),
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 6,
                                                children: rombels.map((r) {
                                                  final rb =
                                                      (r['rombel'] ?? '-')
                                                          .toString();
                                                  final cnt =
                                                      safeJsonInt(r['count']);
                                                  return InkWell(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            10),
                                                    onTap: () =>
                                                        _showRombelStudentsModal(
                                                            nama, rb),
                                                    child: Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 9,
                                                          vertical: 4),
                                                      decoration: BoxDecoration(
                                                        color: AppTheme
                                                            .secondary
                                                            .withValues(
                                                                alpha: 0.10),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(10),
                                                      ),
                                                      child: Text(
                                                        '$rb ($cnt)',
                                                        style: const TextStyle(
                                                          fontSize: 11.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: AppTheme
                                                              .secondary,
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                                }).toList(),
                                              ),
                                            ],
                                            const SizedBox(height: 12),
                                            const Divider(height: 1),
                                            const SizedBox(height: 10),
                                            Wrap(
                                              spacing: 8,
                                              runSpacing: 8,
                                              children: [
                                                _ActionPill(
                                                  icon: Icons.edit_rounded,
                                                  label: 'Edit',
                                                  color: AppTheme.indigo,
                                                  onTap: () => Navigator.of(
                                                          context)
                                                      .push(MaterialPageRoute(
                                                        builder: (_) =>
                                                            DeltaSessionEditorScreen(
                                                                sessionId: id),
                                                      ))
                                                      .then((saved) {
                                                    if (saved == true) _load();
                                                  }),
                                                ),
                                                _ActionPill(
                                                  icon: status == 'active'
                                                      ? Icons
                                                          .stop_circle_outlined
                                                      : Icons
                                                          .play_circle_outline_rounded,
                                                  label: status == 'active'
                                                      ? 'Akhiri'
                                                      : 'Aktifkan',
                                                  color: status == 'active'
                                                      ? AppTheme.accentAmber
                                                      : AppTheme.emerald,
                                                  onTap: () async {
                                                    if (status == 'active') {
                                                      final ok =
                                                          await showDialog<
                                                              bool>(
                                                        context: context,
                                                        builder: (ctx) =>
                                                            AlertDialog(
                                                          title: const Text(
                                                              'Akhiri Sesi?'),
                                                          content: Text(
                                                              'Yakin akhiri sesi "$nama"?'),
                                                          actions: [
                                                            TextButton(
                                                              onPressed: () =>
                                                                  Navigator.of(
                                                                          ctx)
                                                                      .pop(
                                                                          false),
                                                              child: const Text(
                                                                  'Batal'),
                                                            ),
                                                            FilledButton(
                                                              onPressed: () =>
                                                                  Navigator.of(
                                                                          ctx)
                                                                      .pop(
                                                                          true),
                                                              child: const Text(
                                                                  'Akhiri'),
                                                            ),
                                                          ],
                                                        ),
                                                      );
                                                      if (ok != true) return;
                                                    }
                                                    await ref
                                                        .read(
                                                            deltaRepositoryProvider)
                                                        .toggleSessionStatus(
                                                            id);
                                                    _load();
                                                  },
                                                ),
                                                _ActionPill(
                                                  icon: Icons.copy_rounded,
                                                  label: 'Duplikat',
                                                  color: AppTheme.primary,
                                                  onTap: () async {
                                                    await ref
                                                        .read(
                                                            deltaRepositoryProvider)
                                                        .copySession(id);
                                                    _load();
                                                  },
                                                ),
                                                _ActionPill(
                                                  icon: Icons.share_rounded,
                                                  label: 'Bagikan',
                                                  color: AppTheme.secondary,
                                                  onTap: () =>
                                                      _openShareModal(id, nama),
                                                ),
                                                if (!isShared)
                                                  _ActionPill(
                                                    icon: Icons
                                                        .delete_outline_rounded,
                                                    label: 'Hapus',
                                                    color:
                                                        const Color(0xFFDC2626),
                                                    onTap: () async {
                                                      final ok =
                                                          await showDialog<
                                                              bool>(
                                                        context: context,
                                                        builder: (ctx) =>
                                                            AlertDialog(
                                                          title: const Text(
                                                              'Hapus Sesi?'),
                                                          content: Text(
                                                              'Yakin hapus sesi "$nama"?'),
                                                          actions: [
                                                            TextButton(
                                                              onPressed: () =>
                                                                  Navigator.of(
                                                                          ctx)
                                                                      .pop(
                                                                          false),
                                                              child: const Text(
                                                                  'Batal'),
                                                            ),
                                                            FilledButton(
                                                              onPressed: () =>
                                                                  Navigator.of(
                                                                          ctx)
                                                                      .pop(
                                                                          true),
                                                              child: const Text(
                                                                  'Hapus'),
                                                            ),
                                                          ],
                                                        ),
                                                      );
                                                      if (ok != true) return;
                                                      await ref
                                                          .read(
                                                              deltaRepositoryProvider)
                                                          .deleteSession(id);
                                                      _load();
                                                    },
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
      ),
    );
  }
}

class _HeroStatPill extends StatelessWidget {
  const _HeroStatPill({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill(this.label, this.color);
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.22)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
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
}
