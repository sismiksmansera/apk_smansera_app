import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../../sismik/data/sismik_repository.dart';
import '../../sismik/presentation/guru_bk_widgets.dart';
import '../data/delta_repository.dart';
import 'student_latihan_exam_screen.dart';
import 'widgets/question_html_view.dart';

class _TopicNode {
  _TopicNode({
    required this.id,
    required this.nama,
    required this.children,
    required this.sessions,
    required this.modules,
    required this.total,
  });

  final int id;
  final String nama;
  final List<_TopicNode> children;
  final List<Map<String, dynamic>> sessions;
  final List<Map<String, dynamic>> modules;
  final int total;
}

class _SubjectNode {
  _SubjectNode({
    required this.key,
    required this.nama,
    required this.topics,
    required this.sessions,
    required this.modules,
  });

  final String key;
  final String nama;
  final List<_TopicNode> topics;
  final List<Map<String, dynamic>> sessions;
  final List<Map<String, dynamic>> modules;

  int get total =>
      sessions.length +
      modules.length +
      topics.fold<int>(0, (sum, t) => sum + t.total);
}

/// Halaman Latihan Harian ("Modul dan Latihan") untuk Siswa —
/// menampilkan pohon Mata Pelajaran -> Topik -> Sub Topik -> Modul & Sesi Latihan
/// persis seperti LatihanTreePeserta di Delta web.
class StudentLatihanHarianScreen extends ConsumerStatefulWidget {
  const StudentLatihanHarianScreen({
    super.key,
    this.title = 'Latihan Harian',
    this.subtitle = 'Modul pembelajaran & sesi latihan mandiri per topik',
    this.apiPath = '/auth/guest/latihan/harian',
  });

  final String title;
  final String subtitle;
  final String apiPath;

  @override
  ConsumerState<StudentLatihanHarianScreen> createState() =>
      _StudentLatihanHarianScreenState();
}

class _StudentLatihanHarianScreenState
    extends ConsumerState<StudentLatihanHarianScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;
  String _query = '';
  String _filterJenjang = 'all';
  final Set<String> _openSubj = <String>{};
  final Set<int> _openTopics = <int>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref
        .read(deltaRepositoryProvider)
        .fetchLatihanTree(apiPath: widget.apiPath);
  }

  List<_SubjectNode> _buildTree({
    required List<Map<String, dynamic>> sessions,
    required List<Map<String, dynamic>> rawTopics,
    required List<Map<String, dynamic>> rawModules,
  }) {
    const noSubject = '__no_subject__';
    const subjectFallback = 'Mata Pelajaran Lainnya';

    final filteredSessions = _filterJenjang == 'all'
        ? sessions
        : sessions
            .where((s) => s['jenjang']?.toString() == _filterJenjang)
            .toList();
    final filteredModules =
        _filterJenjang == 'all' ? rawModules : const <Map<String, dynamic>>[];

    final byParent = <int?, List<Map<String, dynamic>>>{};
    for (final t in rawTopics) {
      final p = t['parent_id'] == null ? null : safeJsonInt(t['parent_id']);
      byParent.putIfAbsent(p, () => []).add(t);
    }

    final sessByTopic = <int, List<Map<String, dynamic>>>{};
    final sessNoTopic = <String, List<Map<String, dynamic>>>{};
    final subjIdByKey = <String, int?>{};

    for (final s in filteredSessions) {
      final k = s['subject_name']?.toString().trim().isNotEmpty == true
          ? s['subject_name'].toString().trim()
          : noSubject;
      if (s['subject_id'] != null) {
        subjIdByKey[k] = safeJsonInt(s['subject_id']);
      }
      final tid = s['topic_id'] == null ? null : safeJsonInt(s['topic_id']);
      if (tid != null && tid > 0) {
        sessByTopic.putIfAbsent(tid, () => []).add(s);
      } else {
        sessNoTopic.putIfAbsent(k, () => []).add(s);
      }
    }

    final modByTopic = <int, List<Map<String, dynamic>>>{};
    final modNoTopic = <String, List<Map<String, dynamic>>>{};
    for (final m in filteredModules) {
      final k = m['subject_name']?.toString().trim().isNotEmpty == true
          ? m['subject_name'].toString().trim()
          : noSubject;
      if (m['subject_id'] != null) {
        subjIdByKey.putIfAbsent(k, () => safeJsonInt(m['subject_id']));
      }
      final tid = m['topic_id'] == null ? null : safeJsonInt(m['topic_id']);
      if (tid != null && tid > 0) {
        modByTopic.putIfAbsent(tid, () => []).add(m);
      } else {
        modNoTopic.putIfAbsent(k, () => []).add(m);
      }
    }

    int cmpMod(Map<String, dynamic> a, Map<String, dynamic> b) {
      final u = safeJsonInt(a['urutan']) - safeJsonInt(b['urutan']);
      if (u != 0) return u;
      return (a['judul']?.toString() ?? '')
          .compareTo(b['judul']?.toString() ?? '');
    }

    int cmpSess(Map<String, dynamic> a, Map<String, dynamic> b) {
      final u = safeJsonInt(a['urutan_sesi']) - safeJsonInt(b['urutan_sesi']);
      if (u != 0) return u;
      return (a['nama_sesi']?.toString() ?? '')
          .compareTo(b['nama_sesi']?.toString() ?? '');
    }

    List<_TopicNode> buildTopics(int? parentId, int? subjectId) {
      final kids = (byParent[parentId] ?? const [])
          .where((t) {
            if (parentId != null) return true;
            final tSubj =
                t['subject_id'] == null ? null : safeJsonInt(t['subject_id']);
            return tSubj == subjectId;
          })
          .toList()
        ..sort((a, b) {
          final u = safeJsonInt(a['urutan']) - safeJsonInt(b['urutan']);
          if (u != 0) return u;
          return (a['nama']?.toString() ?? '')
              .compareTo(b['nama']?.toString() ?? '');
        });

      final out = <_TopicNode>[];
      for (final t in kids) {
        final tid = safeJsonInt(t['id']);
        final children = buildTopics(tid, subjectId);
        final own = List<Map<String, dynamic>>.from(sessByTopic[tid] ?? const [])
          ..sort(cmpSess);
        final mods = List<Map<String, dynamic>>.from(modByTopic[tid] ?? const [])
          ..sort(cmpMod);
        final total = own.length +
            mods.length +
            children.fold<int>(0, (n, c) => n + c.total);
        if (total == 0) continue;
        out.add(_TopicNode(
          id: tid,
          nama: t['nama']?.toString() ?? 'Topik',
          children: children,
          sessions: own,
          modules: mods,
          total: total,
        ));
      }
      return out;
    }

    final keys = <String>{
      ...sessNoTopic.keys,
      ...modNoTopic.keys,
      ...subjIdByKey.keys,
    };

    for (final t in rawTopics) {
      final sName = t['subject_name']?.toString().trim();
      final k = (sName != null && sName.isNotEmpty) ? sName : noSubject;
      keys.add(k);
      if (t['subject_id'] != null) {
        subjIdByKey.putIfAbsent(k, () => safeJsonInt(t['subject_id']));
      }
    }

    final nodes = <_SubjectNode>[];
    for (final k in keys) {
      final sid = subjIdByKey[k];
      final topics = sid != null ? buildTopics(null, sid) : <_TopicNode>[];
      final directSess =
          List<Map<String, dynamic>>.from(sessNoTopic[k] ?? const [])
            ..sort(cmpSess);
      final directMods =
          List<Map<String, dynamic>>.from(modNoTopic[k] ?? const [])
            ..sort(cmpMod);
      final node = _SubjectNode(
        key: k,
        nama: k == noSubject ? subjectFallback : k,
        topics: topics,
        sessions: directSess,
        modules: directMods,
      );
      if (node.total > 0) nodes.add(node);
    }

    nodes.sort((a, b) {
      if (a.key == noSubject) return 1;
      if (b.key == noSubject) return -1;
      return a.nama.compareTo(b.nama);
    });

    if (_query.trim().isEmpty) return nodes;

    final q = _query.trim().toLowerCase();
    _TopicNode? filterTopic(_TopicNode t) {
      if (t.nama.toLowerCase().contains(q)) return t;
      final kids = t.children.map(filterTopic).whereType<_TopicNode>().toList();
      final sess = t.sessions
          .where((s) =>
              (s['nama_sesi']?.toString().toLowerCase().contains(q) ?? false))
          .toList();
      final mods = t.modules
          .where((m) =>
              (m['judul']?.toString().toLowerCase().contains(q) ?? false))
          .toList();
      final total =
          sess.length + mods.length + kids.fold<int>(0, (n, c) => n + c.total);
      if (total == 0) return null;
      return _TopicNode(
        id: t.id,
        nama: t.nama,
        children: kids,
        sessions: sess,
        modules: mods,
        total: total,
      );
    }

    final filteredNodes = <_SubjectNode>[];
    for (final n in nodes) {
      if (n.nama.toLowerCase().contains(q)) {
        filteredNodes.add(n);
        continue;
      }
      final fTopics = n.topics.map(filterTopic).whereType<_TopicNode>().toList();
      final fSess = n.sessions
          .where((s) =>
              (s['nama_sesi']?.toString().toLowerCase().contains(q) ?? false))
          .toList();
      final fMods = n.modules
          .where((m) =>
              (m['judul']?.toString().toLowerCase().contains(q) ?? false))
          .toList();
      final sub = _SubjectNode(
        key: n.key,
        nama: n.nama,
        topics: fTopics,
        sessions: fSess,
        modules: fMods,
      );
      if (sub.total > 0) filteredNodes.add(sub);
    }
    return filteredNodes;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: widget.title,
        subtitle: widget.subtitle,
        gradient: AppTheme.deltaGradient,
      ),
      body: RefreshIndicator(
        onRefresh: () async => setState(_load),
        child: FutureBuilder<CachedResult<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError && !snapshot.hasData) {
              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  ModernCard(
                    child: Column(
                      children: [
                        const Icon(Icons.error_outline_rounded,
                            color: Color(0xFFDC2626), size: 36),
                        const SizedBox(height: 8),
                        Text(
                          'Gagal memuat latihan harian:\n${snapshot.error}',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => setState(_load),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }

            final res = snapshot.data!;
            final data = res.data;
            final sessions = safeJsonMapList(data['sessions']);
            final topics = safeJsonMapList(data['topics']);
            final modules = safeJsonMapList(data['modules']);

            final jenjangSet = sessions
                .map((s) => s['jenjang']?.toString().trim() ?? '')
                .where((j) => j.isNotEmpty)
                .toSet()
                .toList()
              ..sort();

            final subjects = _buildTree(
              sessions: sessions,
              rawTopics: topics,
              rawModules: modules,
            );

            return ListView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
              children: [
                OfflineSnapshotBanner(
                  fromCache: res.fromCache,
                  cachedAt: res.cachedAt,
                ),
                // Search bar
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.cardBorder),
                    boxShadow: AppTheme.softShadow(),
                  ),
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: const InputDecoration(
                      icon: Icon(Icons.search_rounded, color: AppTheme.muted),
                      hintText: 'Cari mapel, topik, modul, atau sesi latihan...',
                      border: InputBorder.none,
                      hintStyle: TextStyle(fontSize: 12.5, color: AppTheme.muted),
                    ),
                  ),
                ),
                if (jenjangSet.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 34,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _FilterChipPill(
                          label: 'Semua Jenjang',
                          selected: _filterJenjang == 'all',
                          onTap: () => setState(() => _filterJenjang = 'all'),
                        ),
                        for (final j in jenjangSet) ...[
                          const SizedBox(width: 7),
                          _FilterChipPill(
                            label: j,
                            selected: _filterJenjang == j,
                            onTap: () => setState(() => _filterJenjang = j),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (subjects.isEmpty)
                  ModernCard(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Column(
                        children: [
                          Icon(Icons.menu_book_outlined,
                              size: 40,
                              color: AppTheme.muted.withValues(alpha: 0.6)),
                          const SizedBox(height: 8),
                          const Text(
                            'Belum ada modul atau sesi latihan tersedia.',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  for (final subj in subjects) ...[
                    _SubjectAccordionCard(
                      subject: subj,
                      isOpen: _openSubj.contains(subj.key) ||
                          _query.trim().isNotEmpty,
                      onToggle: () => setState(() {
                        if (_openSubj.contains(subj.key)) {
                          _openSubj.remove(subj.key);
                        } else {
                          _openSubj.add(subj.key);
                        }
                      }),
                      openTopics: _openTopics,
                      forceExpandTopics: _query.trim().isNotEmpty,
                      onToggleTopic: (tid) => setState(() {
                        if (_openTopics.contains(tid)) {
                          _openTopics.remove(tid);
                        } else {
                          _openTopics.add(tid);
                        }
                      }),
                      onOpenSession: (s) {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => StudentLatihanExamScreen(
                              sessionId: safeJsonInt(s['id']),
                              initialTitle:
                                  s['nama_sesi']?.toString() ?? 'Latihan',
                              apiPath: widget.apiPath,
                            ),
                          ),
                        );
                      },
                      onOpenModule: (m) {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => _StudentLatihanModulScreen(
                              moduleId: safeJsonInt(m['id']),
                              title: m['judul']?.toString() ?? 'Modul',
                              apiPath: widget.apiPath,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF059669) : Colors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: selected ? const Color(0xFF059669) : AppTheme.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppTheme.ink,
          ),
        ),
      ),
    );
  }
}

class _SubjectAccordionCard extends StatelessWidget {
  const _SubjectAccordionCard({
    required this.subject,
    required this.isOpen,
    required this.onToggle,
    required this.openTopics,
    required this.forceExpandTopics,
    required this.onToggleTopic,
    required this.onOpenSession,
    required this.onOpenModule,
  });

  final _SubjectNode subject;
  final bool isOpen;
  final VoidCallback onToggle;
  final Set<int> openTopics;
  final bool forceExpandTopics;
  final ValueChanged<int> onToggleTopic;
  final ValueChanged<Map<String, dynamic>> onOpenSession;
  final ValueChanged<Map<String, dynamic>> onOpenModule;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: AppTheme.softShadow(),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: AppTheme.emerald.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.folder_special_rounded,
                      color: AppTheme.emerald,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subject.nama,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${subject.total} materi & sesi latihan',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    isOpen
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: AppTheme.muted,
                  ),
                ],
              ),
            ),
          ),
          if (isOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                children: [
                  const Divider(height: 1),
                  const SizedBox(height: 8),
                  for (final t in subject.topics)
                    _TopicTreeBranch(
                      topic: t,
                      depth: 0,
                      openTopics: openTopics,
                      forceExpand: forceExpandTopics,
                      onToggleTopic: onToggleTopic,
                      onOpenSession: onOpenSession,
                      onOpenModule: onOpenModule,
                    ),
                  for (final m in subject.modules)
                    _ModulTile(modul: m, onTap: () => onOpenModule(m)),
                  for (final s in subject.sessions)
                    _SessionTile(session: s, onTap: () => onOpenSession(s)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TopicTreeBranch extends StatelessWidget {
  const _TopicTreeBranch({
    required this.topic,
    required this.depth,
    required this.openTopics,
    required this.forceExpand,
    required this.onToggleTopic,
    required this.onOpenSession,
    required this.onOpenModule,
  });

  final _TopicNode topic;
  final int depth;
  final Set<int> openTopics;
  final bool forceExpand;
  final ValueChanged<int> onToggleTopic;
  final ValueChanged<Map<String, dynamic>> onOpenSession;
  final ValueChanged<Map<String, dynamic>> onOpenModule;

  @override
  Widget build(BuildContext context) {
    final expanded = forceExpand || openTopics.contains(topic.id);
    return Container(
      margin: EdgeInsets.only(left: depth > 0 ? 12 : 0, bottom: 8),
      decoration: BoxDecoration(
        color: depth.isEven ? const Color(0xFFF8FAFC) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => onToggleTopic(topic.id),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              child: Row(
                children: [
                  Icon(
                    expanded
                        ? Icons.folder_open_rounded
                        : Icons.folder_rounded,
                    size: 18,
                    color: AppTheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      topic.nama,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      '${topic.total}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                    color: AppTheme.muted,
                  ),
                ],
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
              child: Column(
                children: [
                  for (final child in topic.children)
                    _TopicTreeBranch(
                      topic: child,
                      depth: depth + 1,
                      openTopics: openTopics,
                      forceExpand: forceExpand,
                      onToggleTopic: onToggleTopic,
                      onOpenSession: onOpenSession,
                      onOpenModule: onOpenModule,
                    ),
                  for (final m in topic.modules)
                    _ModulTile(modul: m, onTap: () => onOpenModule(m)),
                  for (final s in topic.sessions)
                    _SessionTile(session: s, onTap: () => onOpenSession(s)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ModulTile extends StatelessWidget {
  const _ModulTile({required this.modul, required this.onTap});

  final Map<String, dynamic> modul;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: AppTheme.accentAmber.withValues(alpha: 0.3)),
      ),
      child: ListTile(
        dense: true,
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: AppTheme.accentAmber.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(9),
          ),
          child: const Icon(
            Icons.auto_stories_rounded,
            size: 16,
            color: AppTheme.accentAmber,
          ),
        ),
        title: Text(
          modul['judul']?.toString() ?? 'Modul',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
            color: AppTheme.ink,
          ),
        ),
        subtitle: modul['deskripsi']?.toString().isNotEmpty == true
            ? Text(
                modul['deskripsi'].toString(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: AppTheme.muted),
              )
            : const Text(
                'Modul Pembelajaran',
                style: TextStyle(fontSize: 11, color: AppTheme.muted),
              ),
        trailing: const Icon(Icons.chevron_right_rounded, size: 18),
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session, required this.onTap});

  final Map<String, dynamic> session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final durasi = safeJsonInt(session['durasi'], 30);
    final jmlKat = safeJsonInt(session['jumlah_kategori'], 0);
    final jenjang = session['jenjang']?.toString() ?? '';

    return Container(
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: AppTheme.emerald.withValues(alpha: 0.28)),
      ),
      child: ListTile(
        dense: true,
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: AppTheme.emerald.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(9),
          ),
          child: const Icon(
            Icons.play_circle_fill_rounded,
            size: 18,
            color: AppTheme.emerald,
          ),
        ),
        title: Text(
          session['nama_sesi']?.toString() ?? 'Sesi Latihan',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
            color: AppTheme.ink,
          ),
        ),
        subtitle: Text(
          '$durasi menit • $jmlKat paket soal${jenjang.isNotEmpty ? ' • $jenjang' : ''}',
          style: const TextStyle(fontSize: 11, color: AppTheme.muted),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: AppTheme.emerald,
            borderRadius: BorderRadius.circular(99),
          ),
          child: const Text(
            'Latihan',
            style: TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _StudentLatihanModulScreen extends ConsumerStatefulWidget {
  const _StudentLatihanModulScreen({
    required this.moduleId,
    required this.title,
    required this.apiPath,
  });

  final int moduleId;
  final String title;
  final String apiPath;

  @override
  ConsumerState<_StudentLatihanModulScreen> createState() =>
      _StudentLatihanModulScreenState();
}

class _StudentLatihanModulScreenState
    extends ConsumerState<_StudentLatihanModulScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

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
      final d = await ref.read(deltaRepositoryProvider).fetchLatihanModul(
            widget.moduleId,
            apiPath: widget.apiPath,
          );
      if (mounted) {
        setState(() {
          _data = d;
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

  @override
  Widget build(BuildContext context) {
    final blocks = safeJsonMapList(_data?['blocks']);
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: _data?['judul']?.toString() ?? widget.title,
        subtitle: _data?['subject_name']?.toString() ?? 'Modul Pembelajaran',
        gradient: AppTheme.deltaGradient,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
                  children: [
                    if (_data?['deskripsi']?.toString().isNotEmpty == true) ...[
                      ModernCard(
                        child: Text(
                          _data!['deskripsi'].toString(),
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    for (final b in blocks) ...[
                      ModernCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (b['judul']?.toString().isNotEmpty == true) ...[
                              Text(
                                b['judul'].toString(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: AppTheme.ink,
                                ),
                              ),
                              const SizedBox(height: 6),
                            ],
                            if (b['konten']?.toString().isNotEmpty == true)
                              QuestionHtmlView(
                                htmlContent: b['konten'].toString(),
                              )
                            else if (b['teks']?.toString().isNotEmpty == true)
                              QuestionHtmlView(
                                htmlContent: b['teks'].toString(),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
    );
  }
}
