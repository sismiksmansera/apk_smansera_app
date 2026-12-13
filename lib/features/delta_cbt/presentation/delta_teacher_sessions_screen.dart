import 'package:flutter/material.dart';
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
  String _activityFilter = ''; // '' = all, 'none' = without activity, or id
  String _subjectFilter = '';
  String _rombelFilter = '';
  String _dateFilter = ''; // yyyy-MM-dd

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
    final list = set.toList()..sort();
    return list;
  }

  List<String> get _availableRombels {
    final set = <String>{};
    for (final s in _sessions) {
      for (final r in _extractRombels(s)) {
        final name = (r['rombel'] ?? '').toString().trim();
        if (name.isNotEmpty) set.add(name);
      }
    }
    final list = set.toList()..sort();
    return list;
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
    return DateFormat('dd MMM yyyy, HH:mm').format(dt.toLocal());
  }

  Future<void> _showCategoriesModal(
      String sessionName, Map<String, dynamic> session) async {
    final cats = safeJsonMapList(session['categories']);
    await showBkFormModal<void>(
      context: context,
      title: 'Daftar Kategori Soal',
      subtitle: sessionName,
      child: Column(
        children: cats.isEmpty
            ? const [Text('Belum ada kategori soal.')]
            : cats.map((c) {
                final exam = safeJsonMap(c['exam']);
                final subj = safeJsonMap(exam['subject']);
                return ListTile(
                  dense: true,
                  leading:
                      const Icon(Icons.library_books_rounded, color: AppTheme.indigo),
                  title: Text((exam['kategori'] ?? '-').toString(),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text((subj['nama'] ?? '-').toString()),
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
                      title: Text((st['nama'] ?? '-').toString(),
                          style: const TextStyle(fontSize: 13)),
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
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                        (sh['shared_with_name'] ?? nip).toString(),
                        style: const TextStyle(fontSize: 13)),
                    subtitle: Text('NIP $nip',
                        style: const TextStyle(fontSize: 11)),
                    trailing: IconButton(
                      icon: const Icon(Icons.close_rounded,
                          color: Color(0xFFDC2626), size: 18),
                      onPressed: () async {
                        await repo.removeSessionShare(sessionId, nip);
                        final next = await repo.fetchSessionShares(sessionId);
                        setModal(() => shares = next);
                      },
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
                  subtitle: Text('NIP $nip', style: const TextStyle(fontSize: 11)),
                  trailing: TextButton(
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
    final hasFilter = _activityFilter.isNotEmpty ||
        _subjectFilter.isNotEmpty ||
        _rombelFilter.isNotEmpty ||
        _dateFilter.isNotEmpty ||
        _searchCtrl.text.trim().isNotEmpty;

    final activityLabel = _activityFilter.isEmpty
        ? 'Semua'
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
        subtitle: 'Pengaturan, jadwal, kelompok soal & rombel',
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
        icon: const Icon(Icons.add_rounded),
        label: const Text('Buat Sesi'),
      ),
      body: ResponsiveBodyFrame(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                children: [
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Cari nama sesi, token, atau mapel...',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: BkDatePickerField(
                          label: 'Kegiatan',
                          compact: true,
                          valueText: activityLabel,
                          onTap: () async {
                            final p =
                                await showAuroraOptionPickerModal<String>(
                              context: context,
                              title: 'Filter Kegiatan Ujian',
                              options: [
                                const AuroraPickerOption(
                                    value: '', label: 'Semua Kegiatan'),
                                const AuroraPickerOption(
                                    value: 'none', label: 'Tanpa Kegiatan'),
                                ..._activities.map((a) => AuroraPickerOption(
                                      value: '${a['id']}',
                                      label: (a['nama_kegiatan'] ?? '-')
                                          .toString(),
                                    )),
                              ],
                              currentValue: _activityFilter,
                            );
                            if (p != null) setState(() => _activityFilter = p);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: BkDatePickerField(
                          label: 'Mapel',
                          compact: true,
                          valueText: _subjectFilter.isEmpty
                              ? 'Semua'
                              : _subjectFilter,
                          onTap: () async {
                            final p =
                                await showAuroraOptionPickerModal<String>(
                              context: context,
                              title: 'Filter Mata Pelajaran',
                              options: [
                                const AuroraPickerOption(
                                    value: '', label: 'Semua Mapel'),
                                ..._availableSubjects.map((s) =>
                                    AuroraPickerOption(value: s, label: s)),
                              ],
                              currentValue: _subjectFilter,
                            );
                            if (p != null) setState(() => _subjectFilter = p);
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
                          valueText:
                              _rombelFilter.isEmpty ? 'Semua' : _rombelFilter,
                          onTap: () async {
                            final p =
                                await showAuroraOptionPickerModal<String>(
                              context: context,
                              title: 'Filter Rombel',
                              options: [
                                const AuroraPickerOption(
                                    value: '', label: 'Semua Rombel'),
                                ..._availableRombels.map((r) =>
                                    AuroraPickerOption(value: r, label: r)),
                              ],
                              currentValue: _rombelFilter,
                            );
                            if (p != null) setState(() => _rombelFilter = p);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: BkDatePickerField(
                          label: 'Tanggal',
                          compact: true,
                          valueText: _dateFilter.isEmpty
                              ? 'Semua'
                              : formatBkDate(_dateFilter),
                          onTap: () async {
                            final dt = await showDatePicker(
                              context: context,
                              initialDate: DateTime.tryParse(_dateFilter) ??
                                  DateTime.now(),
                              firstDate: DateTime(2023),
                              lastDate: DateTime(2035),
                            );
                            if (dt != null) {
                              setState(() => _dateFilter =
                                  DateFormat('yyyy-MM-dd').format(dt));
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  if (hasFilter) ...[
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => setState(() {
                          _activityFilter = '';
                          _subjectFilter = '';
                          _rombelFilter = '';
                          _dateFilter = '';
                          _searchCtrl.clear();
                        }),
                        icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
                        label: const Text('Reset Filter'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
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
                      : sessions.isEmpty
                          ? const EmptyModernState(
                              icon: Icons.event_busy_rounded,
                              title: 'Belum ada sesi ujian',
                              subtitle:
                                  'Ubah filter atau ketuk + Buat Sesi untuk membuat sesi baru.',
                            )
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.separated(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 6, 16, 88),
                                itemCount: sessions.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (_, i) {
                                  final s = sessions[i];
                                  final id = safeJsonInt(s['id']);
                                  final nama = (s['nama_sesi'] ?? '-').toString();
                                  final status =
                                      (s['status'] ?? 'active').toString();
                                  final mode = (s['mode'] ?? 'digital').toString();
                                  final token = (s['token'] ?? '').toString();
                                  final durasi = safeJsonInt(s['durasi']);
                                  final isShared = s['is_shared'] == true;
                                  final subjects = _extractSubjects(s);
                                  final rombels = _extractRombels(s);

                                  final statusColor = status == 'active'
                                      ? AppTheme.emerald
                                      : (status == 'scheduled'
                                          ? AppTheme.primary
                                          : AppTheme.muted);

                                  return ModernCard(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            _Badge(status.toUpperCase(),
                                                statusColor),
                                            const SizedBox(width: 6),
                                            _Badge(mode, AppTheme.indigo),
                                            if (token.isNotEmpty) ...[
                                              const SizedBox(width: 6),
                                              _Badge('Token: $token',
                                                  AppTheme.primaryDark),
                                            ],
                                            if (isShared) ...[
                                              const SizedBox(width: 6),
                                              _Badge('Dibagikan',
                                                  AppTheme.secondary),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          nama,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14.5,
                                            color: AppTheme.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${_formatDateTime(s['waktu_mulai'])} — ${_formatDateTime(s['waktu_selesai'])} • $durasi mnt',
                                          style: const TextStyle(
                                              fontSize: 11.5,
                                              color: AppTheme.muted),
                                        ),
                                        if (subjects.isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 4,
                                            children: subjects
                                                .map((sub) => ActionChip(
                                                      label: Text(sub,
                                                          style:
                                                              const TextStyle(
                                                                  fontSize:
                                                                      11)),
                                                      onPressed: () =>
                                                          _showCategoriesModal(
                                                              nama, s),
                                                    ))
                                                .toList(),
                                          ),
                                        ],
                                        if (rombels.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 4,
                                            children: rombels.map((r) {
                                              final rb =
                                                  (r['rombel'] ?? '-').toString();
                                              final cnt =
                                                  safeJsonInt(r['count']);
                                              return ActionChip(
                                                label: Text('$rb ($cnt)',
                                                    style: const TextStyle(
                                                        fontSize: 11)),
                                                onPressed: () =>
                                                    _showRombelStudentsModal(
                                                        nama, rb),
                                              );
                                            }).toList(),
                                          ),
                                        ],
                                        const Divider(height: 16),
                                        Wrap(
                                          spacing: 4,
                                          runSpacing: 4,
                                          children: [
                                            TextButton.icon(
                                              onPressed: () =>
                                                  Navigator.of(context)
                                                      .push(MaterialPageRoute(
                                                        builder: (_) =>
                                                            DeltaSessionEditorScreen(
                                                                sessionId: id),
                                                      ))
                                                      .then((saved) {
                                                if (saved == true) _load();
                                              }),
                                              icon: const Icon(
                                                  Icons.edit_rounded,
                                                  size: 16),
                                              label: const Text('Edit'),
                                            ),
                                            TextButton.icon(
                                              onPressed: () async {
                                                if (status == 'active') {
                                                  final ok =
                                                      await showDialog<bool>(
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
                                                              Navigator.of(ctx)
                                                                  .pop(false),
                                                          child: const Text(
                                                              'Batal'),
                                                        ),
                                                        FilledButton(
                                                          onPressed: () =>
                                                              Navigator.of(ctx)
                                                                  .pop(true),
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
                                                    .toggleSessionStatus(id);
                                                _load();
                                              },
                                              icon: Icon(
                                                status == 'active'
                                                    ? Icons.stop_circle_outlined
                                                    : Icons.play_circle_outline,
                                                size: 16,
                                              ),
                                              label: Text(status == 'active'
                                                  ? 'Akhiri'
                                                  : 'Aktifkan'),
                                            ),
                                            TextButton.icon(
                                              onPressed: () async {
                                                await ref
                                                    .read(
                                                        deltaRepositoryProvider)
                                                    .copySession(id);
                                                _load();
                                              },
                                              icon: const Icon(
                                                  Icons.copy_rounded,
                                                  size: 16),
                                              label: const Text('Duplikat'),
                                            ),
                                            TextButton.icon(
                                              onPressed: () =>
                                                  _openShareModal(id, nama),
                                              icon: const Icon(
                                                  Icons.share_rounded,
                                                  size: 16),
                                              label: const Text('Bagikan'),
                                            ),
                                            if (!isShared)
                                              TextButton.icon(
                                                onPressed: () async {
                                                  final ok =
                                                      await showDialog<bool>(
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
                                                              Navigator.of(ctx)
                                                                  .pop(false),
                                                          child: const Text(
                                                              'Batal'),
                                                        ),
                                                        FilledButton(
                                                          onPressed: () =>
                                                              Navigator.of(ctx)
                                                                  .pop(true),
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
                                                icon: const Icon(
                                                  Icons.delete_outline_rounded,
                                                  size: 16,
                                                  color: Color(0xFFDC2626),
                                                ),
                                                label: const Text(
                                                  'Hapus',
                                                  style: TextStyle(
                                                      color: Color(0xFFDC2626)),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.label, this.color);
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
