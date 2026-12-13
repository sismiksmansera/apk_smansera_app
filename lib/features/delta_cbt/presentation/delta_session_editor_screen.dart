import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../sismik/data/sismik_repository.dart';
import '../../sismik/presentation/guru_bk_widgets.dart';
import '../data/delta_repository.dart';

class DeltaSessionEditorScreen extends ConsumerStatefulWidget {
  const DeltaSessionEditorScreen({super.key, this.sessionId});

  final int? sessionId;

  @override
  ConsumerState<DeltaSessionEditorScreen> createState() =>
      _DeltaSessionEditorScreenState();
}

class _DeltaSessionEditorScreenState
    extends ConsumerState<DeltaSessionEditorScreen> {
  final _namaCtrl = TextEditingController();
  final _durasiCtrl = TextEditingController(text: '60');
  final _paketCtrl = TextEditingController(text: '2');

  String _mode = 'digital';
  int? _activityId;
  String _modeMapel = 'khusus'; // 'khusus' or 'campuran'
  int? _subjectId;
  DateTime _waktuMulai = DateTime.now();
  DateTime _waktuSelesai = DateTime.now().add(const Duration(hours: 2));

  bool _requireToken = true;
  bool _showAnswerDetail = false;
  bool _autoSendSismik = false;
  String _maxLoginAttempts = '3';
  String _maxRetakes = '0';

  List<Map<String, dynamic>> _activities = [];
  List<Map<String, dynamic>> _subjects = [];
  Set<int> _teacherBanksoalSubjectIds = {};
  List<Map<String, dynamic>> _exams = [];
  List<Map<String, dynamic>> _allStudents = [];
  Map<String, List<Map<String, dynamic>>> _studentsByRombel = {};
  List<String> _rombelNames = [];
  List<String> _allRombelNames = [];

  final List<_QgDraft> _questionGroups = [];
  final Set<int> _selectedStudents = {};

  bool _loading = true;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.sessionId != null;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _namaCtrl.dispose();
    _durasiCtrl.dispose();
    _paketCtrl.dispose();
    super.dispose();
  }

  String _fmtIsoLocal(DateTime dt) => DateFormat("yyyy-MM-dd'T'HH:mm").format(dt);
  String _fmtDisplay(DateTime dt) => DateFormat('dd MMM yyyy, HH:mm').format(dt);

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(deltaRepositoryProvider);
      final cd = await repo.fetchSessionCreateData();

      final activities = safeJsonMapList(
        cd['activities'] ??
            (_isEdit ? cd['allTeacherActivities'] : cd['activeActivities']),
      );
      final subjects = safeJsonMapList(cd['subjects']);
      final tBsIds = cd['teacherBanksoalSubjectIds'] is List
          ? (cd['teacherBanksoalSubjectIds'] as List)
              .map(safeJsonInt)
              .where((id) => id > 0)
              .toSet()
          : <int>{};
      final exams = safeJsonMapList(cd['exams']);
      final Map<String, List<Map<String, dynamic>>> sByRombel = {};
      final rawSbr = cd['studentsByRombel'];
      if (rawSbr is Map) {
        rawSbr.forEach((k, v) {
          final key = k.toString();
          sByRombel[key] = safeJsonMapList(v);
        });
      }
      var students = safeJsonMapList(cd['students']);
      if (students.isEmpty && sByRombel.isNotEmpty) {
        students = sByRombel.values.expand((e) => e).toList();
      }
      final rombels = safeJsonStringList(cd['rombelNames']);
      final allRombels = safeJsonStringList(cd['allRombelNames']);

      if (_isEdit) {
        final detail = await repo.fetchSessionDetail(widget.sessionId!);
        final s = detail['session'] is Map
            ? safeJsonMap(detail['session'])
            : detail;
        _namaCtrl.text = (s['nama_sesi'] ?? '').toString();
        _durasiCtrl.text = (s['durasi'] ?? 60).toString();
        _mode = (s['mode'] ?? 'digital').toString();
        if (s['jumlah_paket'] != null) {
          _paketCtrl.text = s['jumlah_paket'].toString();
        }
        if (s['exam_activity_id'] != null) {
          _activityId = safeJsonInt(s['exam_activity_id']);
        }
        if (s['subject_id'] != null) {
          _modeMapel = 'khusus';
          _subjectId = safeJsonInt(s['subject_id']);
        } else {
          _modeMapel = 'campuran';
        }
        final wm = DateTime.tryParse((s['waktu_mulai'] ?? '').toString());
        final ws = DateTime.tryParse((s['waktu_selesai'] ?? '').toString());
        if (wm != null) _waktuMulai = wm.toLocal();
        if (ws != null) _waktuSelesai = ws.toLocal();

        _requireToken = s['require_token'] != false && s['require_token'] != 0;
        _showAnswerDetail =
            s['show_answer_detail'] == true || s['show_answer_detail'] == 1;
        _autoSendSismik =
            s['auto_send_sismik'] == true || s['auto_send_sismik'] == 1;
        _maxLoginAttempts = s['max_login_attempts'] == null
            ? 'unlimited'
            : s['max_login_attempts'].toString();
        _maxRetakes = s['max_retakes'] == null
            ? 'unlimited'
            : s['max_retakes'].toString();

        final rawQgs = safeJsonMapList(
            s['questionGroups'] ?? s['question_groups'] ?? s['qg']);
        if (rawQgs.isNotEmpty) {
          for (final g in rawQgs) {
            final cats = safeJsonMapList(g['categories']);
            _questionGroups.add(_QgDraft(
              name: (g['name'] ?? 'Kelompok Soal').toString(),
              rombels: safeJsonStringList(g['rombels']),
              categories: cats
                  .map((c) => _QgCatDraft(
                        examId: safeJsonInt(
                            c['exam_id'] ?? c['examId'] ?? c['exam']?['id']),
                        mode: (c['display_mode'] ?? c['mode'] ?? 'semua')
                            .toString(),
                        jumlah: c['jumlah_soal'] != null
                            ? safeJsonInt(c['jumlah_soal'])
                            : null,
                      ))
                  .where((c) => c.examId > 0)
                  .toList(),
            ));
          }
        } else {
          final cats = safeJsonMapList(s['categories']);
          final rombelSum = safeJsonMapList(s['rombelSummary']);
          if (cats.isNotEmpty || rombelSum.isNotEmpty) {
            _questionGroups.add(_QgDraft(
              name: 'Kelompok Utama',
              rombels: rombelSum
                  .map((r) => (r['rombel'] ?? '').toString())
                  .where((r) => r.isNotEmpty)
                  .toList(),
              categories: cats
                  .map((c) => _QgCatDraft(
                        examId: safeJsonInt(c['exam_id'] ?? c['exam']?['id']),
                        mode: (c['display_mode'] ?? 'semua').toString(),
                        jumlah: c['jumlah_soal'] != null
                            ? safeJsonInt(c['jumlah_soal'])
                            : null,
                      ))
                  .where((c) => c.examId > 0)
                  .toList(),
            ));
          }
        }
        final selStudents = safeJsonMapList(s['students']);
        for (final st in selStudents) {
          final gid = st['guest_participant_id'] != null
              ? safeJsonInt(st['guest_participant_id'])
              : 0;
          final sid = gid > 0
              ? -gid
              : (st['student_id'] ?? st['id']) is int
                  ? ((st['student_id'] ?? st['id']) as int)
                  : (int.tryParse((st['student_id'] ?? st['id'] ?? '').toString()) ?? 0);
          if (sid != 0) _selectedStudents.add(sid);
        }
      }

      if (mounted) {
        final mySubjs = subjects.where((s) {
          final bsId = s['banksoal_subject_id'] != null
              ? safeJsonInt(s['banksoal_subject_id'])
              : 0;
          return bsId > 0 && tBsIds.contains(bsId);
        }).toList();
        setState(() {
          _activities = activities;
          _subjects = subjects;
          _teacherBanksoalSubjectIds = tBsIds;
          if (!_isEdit &&
              _modeMapel == 'khusus' &&
              _subjectId == null &&
              mySubjs.length == 1) {
            _subjectId = safeJsonInt(mySubjs.first['id']);
          }
          _exams = exams;
          _allStudents = students;
          _studentsByRombel = sByRombel;
          _rombelNames = rombels;
          _allRombelNames = allRombels.isNotEmpty ? allRombels : rombels;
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

  List<Map<String, dynamic>> get _mySubjects => _subjects.where((s) {
        final bsId = s['banksoal_subject_id'] != null
            ? safeJsonInt(s['banksoal_subject_id'])
            : 0;
        return bsId > 0 && _teacherBanksoalSubjectIds.contains(bsId);
      }).toList();

  int? _banksoalSubjectIdFor(int? subjectId) {
    if (subjectId == null) return null;
    for (final s in _subjects) {
      if (safeJsonInt(s['id']) == subjectId) {
        final bsId = s['banksoal_subject_id'] != null
            ? safeJsonInt(s['banksoal_subject_id'])
            : 0;
        return bsId > 0 ? bsId : subjectId;
      }
    }
    return subjectId;
  }

  Map<String, dynamic>? _findExam(int examId) {
    for (final e in _exams) {
      if (safeJsonInt(e['id']) == examId) return e;
    }
    return null;
  }

  String _examTitle(int examId) {
    final e = _findExam(examId);
    if (e == null) return 'Kategori #$examId';
    return (e['kategori'] ?? 'Kategori #$examId').toString();
  }

  String _examSubLabel(int examId) {
    final e = _findExam(examId);
    if (e == null) return '';
    final subj = (e['subject_name'] ??
            safeJsonMap(e['subject'])['nama'] ??
            '')
        .toString();
    final qCount = safeJsonInt(
        e['questionsCount'] ?? e['questions_count'] ?? e['question_count']);
    return '${subj.isNotEmpty ? '$subj • ' : ''}$qCount soal';
  }

  Map<String, List<String>> _groupByJenjang(List<String> list) {
    final map = <String, List<String>>{'X': [], 'XI': [], 'XII': [], 'Lainnya': []};
    for (final r in list) {
      final upper = r.toUpperCase();
      if (upper.startsWith('XII')) {
        map['XII']!.add(r);
      } else if (upper.startsWith('XI')) {
        map['XI']!.add(r);
      } else if (upper.startsWith('X')) {
        map['X']!.add(r);
      } else {
        map['Lainnya']!.add(r);
      }
    }
    map.removeWhere((_, v) => v.isEmpty);
    return map;
  }

  Future<void> _pickDateTime({required bool isStart}) async {
    final base = isStart ? _waktuMulai : _waktuSelesai;
    final date = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime(2023),
      lastDate: DateTime(2035),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (time == null || !mounted) return;
    final combined =
        DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() {
      if (isStart) {
        _waktuMulai = combined;
      } else {
        _waktuSelesai = combined;
      }
    });
  }

  Future<void> _openSubjectPicker({
    required int? currentId,
    required ValueChanged<int> onPicked,
  }) async {
    final searchCtrl = TextEditingController();
    final mySubjs = _mySubjects;
    final hasOther = _subjects.length > mySubjs.length;
    final currentIsOther = currentId != null &&
        mySubjs.isNotEmpty &&
        !mySubjs.any((s) => safeJsonInt(s['id']) == currentId);
    bool showAll = mySubjs.isEmpty || currentIsOther;

    await showBkFormModal<void>(
      context: context,
      title: 'Pilih Mata Pelajaran',
      subtitle: 'Default menampilkan mapel yang Anda ampu di periode aktif',
      child: StatefulBuilder(
        builder: (ctx, setModal) {
          final q = searchCtrl.text.trim().toLowerCase();
          final base = showAll ? _subjects : mySubjs;
          final list = base.where((s) {
            if (q.isEmpty) return true;
            return (s['nama'] ?? '').toString().toLowerCase().contains(q);
          }).toList();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (hasOther && mySubjs.isNotEmpty) ...[
                Row(
                  children: [
                    ChoiceChip(
                      selected: !showAll,
                      label: Text('Mapel Diampu (${mySubjs.length})',
                          style: const TextStyle(fontSize: 12)),
                      onSelected: (_) => setModal(() => showAll = false),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      selected: showAll,
                      label: Text('Semua Mapel (${_subjects.length})',
                          style: const TextStyle(fontSize: 12)),
                      onSelected: (_) => setModal(() => showAll = true),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: searchCtrl,
                onChanged: (_) => setModal(() {}),
                decoration: const InputDecoration(
                  hintText: 'Cari mata pelajaran...',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 10),
              if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'Tidak ada mata pelajaran ditemukan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.muted),
                  ),
                )
              else
                ...list.map((s) {
                  final sid = safeJsonInt(s['id']);
                  final sel = sid == currentId;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: sel
                          ? AppTheme.indigo.withValues(alpha: 0.08)
                          : AppTheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: sel ? AppTheme.indigo : AppTheme.cardBorder,
                      ),
                    ),
                    child: ListTile(
                      dense: true,
                      title: Text(
                        (s['nama'] ?? '-').toString(),
                        style: TextStyle(
                          fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                          fontSize: 13,
                          color: sel ? AppTheme.indigo : AppTheme.ink,
                        ),
                      ),
                      trailing: Icon(
                        sel
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: sel ? AppTheme.indigo : AppTheme.muted,
                        size: 20,
                      ),
                      onTap: () {
                        onPicked(sid);
                        Navigator.of(ctx).pop();
                      },
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openCategoryPicker(
    BuildContext parentCtx,
    void Function(_QgCatDraft picked) onPicked,
    Set<int> alreadyPickedExamIds,
  ) async {
    final searchCtrl = TextEditingController();
    final mySubjs = _mySubjects;
    final lockedSubject = _modeMapel == 'khusus' && _subjectId != null;

    int? activeSubjectId = lockedSubject
        ? _subjectId
        : (mySubjs.isNotEmpty
            ? safeJsonInt(mySubjs.first['id'])
            : (_subjects.isNotEmpty ? safeJsonInt(_subjects.first['id']) : null));
    bool showAllMapelInPicker = mySubjs.isEmpty;

    final Map<int, List<Map<String, dynamic>>> treeCache = {};
    final Map<int, List<Map<String, dynamic>>> examCache = {};
    int? loadingBsId;
    String? loadErr;
    final Set<int> expandedTopicIds = {};
    bool expandUncategorized = false;

    Future<void> ensureLoaded(
        int bsId, void Function(VoidCallback) setModal) async {
      if (examCache.containsKey(bsId) && treeCache.containsKey(bsId)) return;
      loadingBsId = bsId;
      loadErr = null;
      setModal(() {});
      try {
        final repo = ref.read(deltaRepositoryProvider);
        final bsFuture = repo.fetchBankSoal(subjectId: bsId);
        final treeFuture = repo.fetchTopicTree(bsId);
        final bsData = await bsFuture;
        final tree = await treeFuture;
        final exams = safeJsonMapList(bsData['exams']);
        examCache[bsId] = exams;
        treeCache[bsId] = tree;
        // Merge into _exams so title/count lookup always resolves
        final existingIds = _exams.map((e) => safeJsonInt(e['id'])).toSet();
        for (final ex in exams) {
          final eid = safeJsonInt(ex['id']);
          if (eid > 0 && !existingIds.contains(eid)) {
            _exams.add(ex);
            existingIds.add(eid);
          }
        }
      } catch (e) {
        loadErr = e.toString();
      } finally {
        loadingBsId = null;
        setModal(() {});
      }
    }

    bool initialTriggered = false;

    await showBkFormModal<void>(
      context: parentCtx,
      title: 'Pilih Kategori Bank Soal',
      subtitle: lockedSubject
          ? 'Struktur topik & kategori pada mapel terpilih'
          : 'Pilih mapel, lalu buka topik/sub-topik',
      child: StatefulBuilder(
        builder: (ctx, setModal) {
          final bsId = _banksoalSubjectIdFor(activeSubjectId);
          if (!initialTriggered && bsId != null) {
            initialTriggered = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              ensureLoaded(bsId, setModal);
            });
          }

          final q = searchCtrl.text.trim().toLowerCase();
          final tree = bsId != null ? (treeCache[bsId] ?? const []) : const <Map<String, dynamic>>[];
          final subjectExams = bsId != null
              ? (examCache[bsId] ?? const <Map<String, dynamic>>[])
              : const <Map<String, dynamic>>[];
          final isLoading = bsId != null && loadingBsId == bsId;

          Widget buildExamTile(Map<String, dynamic> e) {
            final eid = safeJsonInt(e['id']);
            final picked = alreadyPickedExamIds.contains(eid);
            final qCnt = safeJsonInt(
                e['questionsCount'] ?? e['questions_count'] ?? e['question_count']);
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: picked ? AppTheme.surface : Colors.white,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: picked
                      ? AppTheme.cardBorder
                      : AppTheme.indigo.withValues(alpha: 0.22),
                ),
              ),
              child: ListTile(
                dense: true,
                enabled: !picked,
                visualDensity: VisualDensity.compact,
                title: Text(
                  (e['kategori'] ?? '-').toString(),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    color: picked ? AppTheme.muted : AppTheme.ink,
                  ),
                ),
                subtitle: Text(
                  picked ? 'Sudah dipilih • $qCnt soal' : '$qCnt soal',
                  style: const TextStyle(fontSize: 11, color: AppTheme.muted),
                ),
                trailing: Icon(
                  picked ? Icons.check_rounded : Icons.add_circle_rounded,
                  color: picked ? AppTheme.emerald : AppTheme.indigo,
                  size: 20,
                ),
                onTap: picked
                    ? null
                    : () {
                        onPicked(_QgCatDraft(examId: eid));
                        Navigator.of(ctx).pop();
                      },
              ),
            );
          }

          List<Map<String, dynamic>> examsForNode(Map<String, dynamic> node) {
            final nid = safeJsonInt(node['id']);
            final nName = (node['nama'] ?? '').toString().trim().toLowerCase();
            return subjectExams.where((e) {
              final tid = e['topic_id'] == null ? null : safeJsonInt(e['topic_id']);
              if (tid != null && tid > 0) return tid == nid;
              final topikStr = (e['topik'] ?? '').toString().trim().toLowerCase();
              return topikStr.isNotEmpty && topikStr == nName;
            }).toList()
              ..sort((a, b) => (a['kategori'] ?? '')
                  .toString()
                  .toLowerCase()
                  .compareTo((b['kategori'] ?? '').toString().toLowerCase()));
          }

          List<Map<String, dynamic>> subTopicsOf(int parentId) {
            return tree.where((n) {
              final pid = n['parent_id'] == null ? null : safeJsonInt(n['parent_id']);
              return pid == parentId;
            }).toList()
              ..sort((a, b) => (a['nama'] ?? '')
                  .toString()
                  .toLowerCase()
                  .compareTo((b['nama'] ?? '').toString().toLowerCase()));
          }

          final rootTopics = tree
              .where((n) => n['parent_id'] == null || safeJsonInt(n['parent_id']) == 0)
              .toList()
            ..sort((a, b) => (a['nama'] ?? '')
                .toString()
                .toLowerCase()
                .compareTo((b['nama'] ?? '').toString().toLowerCase()));

          final treeNames = tree
              .map((t) => (t['nama'] ?? '').toString().trim().toLowerCase())
              .where((s) => s.isNotEmpty)
              .toSet();
          final treeIds = tree.map((t) => safeJsonInt(t['id'])).toSet();
          final uncategorizedExams = subjectExams.where((e) {
            final tid = e['topic_id'] == null ? null : safeJsonInt(e['topic_id']);
            if (tid != null && tid > 0 && treeIds.contains(tid)) return false;
            final topikStr = (e['topik'] ?? '').toString().trim().toLowerCase();
            if (topikStr.isNotEmpty && treeNames.contains(topikStr)) return false;
            return true;
          }).toList()
            ..sort((a, b) => (a['kategori'] ?? '')
                .toString()
                .toLowerCase()
                .compareTo((b['kategori'] ?? '').toString().toLowerCase()));

          Widget buildTopicSection(Map<String, dynamic> node, {int depth = 0}) {
            final nid = safeJsonInt(node['id']);
            final children = subTopicsOf(nid);
            final directExams = examsForNode(node);
            final expanded = expandedTopicIds.contains(nid);

            return Container(
              margin: EdgeInsets.only(bottom: 8, left: depth > 0 ? 10 : 0),
              decoration: BoxDecoration(
                color: depth == 0 ? AppTheme.surface : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: expanded
                      ? AppTheme.indigo.withValues(alpha: 0.35)
                      : AppTheme.cardBorder,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setModal(() {
                      if (expanded) {
                        expandedTopicIds.remove(nid);
                      } else {
                        expandedTopicIds.add(nid);
                      }
                    }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          Icon(
                            expanded
                                ? Icons.folder_open_rounded
                                : Icons.folder_rounded,
                            color: depth == 0
                                ? AppTheme.accentAmber
                                : AppTheme.indigo,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (node['nama'] ?? '-').toString(),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: depth == 0 ? 13 : 12.5,
                                    color: AppTheme.ink,
                                  ),
                                ),
                                Text(
                                  [
                                    if (children.isNotEmpty)
                                      '${children.length} sub-topik',
                                    if (directExams.isNotEmpty)
                                      '${directExams.length} kategori',
                                    if (children.isEmpty && directExams.isEmpty)
                                      'Kosong',
                                  ].join(' • '),
                                  style: const TextStyle(
                                      fontSize: 11, color: AppTheme.muted),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            expanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            color: AppTheme.muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (expanded) ...[
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ...children
                              .map((ch) => buildTopicSection(ch, depth: depth + 1)),
                          ...directExams.map(buildExamTile),
                          if (children.isEmpty && directExams.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                'Belum ada kategori di topik ini.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 11.5, color: AppTheme.muted),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            );
          }

          final mapelList = showAllMapelInPicker ? _subjects : mySubjs;
          final currentMapelName = (_subjects.firstWhere(
                    (s) => safeJsonInt(s['id']) == activeSubjectId,
                    orElse: () => const {},
                  )['nama'] ??
                  'Pilih Mapel')
              .toString();

          final flatFiltered = q.isEmpty
              ? const <Map<String, dynamic>>[]
              : (subjectExams.where((e) {
                  final hay =
                      '${e['kategori'] ?? ''} ${e['topik'] ?? ''}'.toLowerCase();
                  return hay.contains(q);
                }).toList()
                  ..sort((a, b) => (a['kategori'] ?? '')
                      .toString()
                      .toLowerCase()
                      .compareTo((b['kategori'] ?? '').toString().toLowerCase())));

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!lockedSubject) ...[
                Row(
                  children: [
                    Expanded(
                      child: BkDatePickerField(
                        label: 'Mata Pelajaran Bank Soal',
                        compact: true,
                        valueText: currentMapelName,
                        onTap: () async {
                          final p = await showAuroraOptionPickerModal<int>(
                            context: ctx,
                            title: 'Pilih Mapel Bank Soal',
                            options: mapelList
                                .map((s) => AuroraPickerOption<int>(
                                      value: safeJsonInt(s['id']),
                                      label: (s['nama'] ?? '-').toString(),
                                    ))
                                .toList(),
                            currentValue: activeSubjectId,
                          );
                          if (p != null) {
                            activeSubjectId = p;
                            expandedTopicIds.clear();
                            final nextBs = _banksoalSubjectIdFor(p);
                            if (nextBs != null) {
                              await ensureLoaded(nextBs, setModal);
                            } else {
                              setModal(() {});
                            }
                          }
                        },
                      ),
                    ),
                    if (_subjects.length > mySubjs.length && mySubjs.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      TextButton(
                        onPressed: () => setModal(() =>
                            showAllMapelInPicker = !showAllMapelInPicker),
                        child: Text(
                          showAllMapelInPicker ? 'Diampu' : 'Semua',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: searchCtrl,
                onChanged: (_) => setModal(() {}),
                decoration: const InputDecoration(
                  hintText: 'Cari kategori atau topik soal...',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 10),
              if (bsId == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'Pilih mata pelajaran terlebih dahulu.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.muted),
                  ),
                )
              else if (isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (loadErr != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Gagal memuat bank soal: $loadErr',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12),
                  ),
                )
              else if (q.isNotEmpty) ...[
                if (flatFiltered.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      'Tidak ada kategori yang cocok.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.muted),
                    ),
                  )
                else
                  ...flatFiltered.take(40).map(buildExamTile),
              ] else if (rootTopics.isEmpty && uncategorizedExams.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'Belum ada topik atau kategori soal pada mapel ini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.muted),
                  ),
                )
              else ...[
                ...rootTopics.map((t) => buildTopicSection(t)),
                if (uncategorizedExams.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => setModal(() =>
                              expandUncategorized = !expandUncategorized),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            child: Row(
                              children: [
                                const Icon(Icons.folder_special_rounded,
                                    color: AppTheme.muted, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Kategori Lainnya / Tanpa Topik',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                          color: AppTheme.ink,
                                        ),
                                      ),
                                      Text(
                                        '${uncategorizedExams.length} kategori',
                                        style: const TextStyle(
                                            fontSize: 11, color: AppTheme.muted),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  expandUncategorized
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                  color: AppTheme.muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (expandUncategorized) ...[
                          const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children:
                                  uncategorizedExams.map(buildExamTile).toList(),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  int _studentIdOf(Map<String, dynamic> st) {
    final raw = st['id'];
    if (raw is int) return raw;
    return int.tryParse((raw ?? '').toString()) ?? 0;
  }

  String? _detectAgamaFromName(String name) {
    final lower = name.toLowerCase();
    if (!lower.contains('agama') && !RegExp(r'\bpai\b').hasMatch(lower)) {
      return null;
    }
    if (lower.contains('islam') || RegExp(r'\bpai\b').hasMatch(lower)) {
      return 'Islam';
    }
    if (lower.contains('kristen') || lower.contains('protestan')) {
      return 'Kristen';
    }
    if (lower.contains('katolik')) return 'Katolik';
    if (lower.contains('hindu')) return 'Hindu';
    if (lower.contains('buddha') || lower.contains('budha')) return 'Buddha';
    if (lower.contains('konghucu') || lower.contains('khonghucu')) {
      return 'Konghucu';
    }
    return null;
  }

  String? _activeAgamaFilter({List<_QgCatDraft>? cats}) {
    if (cats != null) {
      for (final c in cats) {
        final ex = _findExam(c.examId);
        final a = (ex?['agama'] ?? '').toString().trim();
        if (a.isNotEmpty) return a;
      }
    }
    if (_modeMapel == 'khusus' && _subjectId != null) {
      for (final s in _subjects) {
        if (safeJsonInt(s['id']) == _subjectId) {
          final detected = _detectAgamaFromName((s['nama'] ?? '').toString());
          if (detected != null) return detected;
        }
      }
    }
    return null;
  }

  List<Map<String, dynamic>> _studentsOfRombel(String rombel,
      {String? agamaFilter}) {
    final raw = _studentsByRombel[rombel] ??
        _allStudents
            .where((st) => (st['kelas'] ?? '').toString() == rombel)
            .toList();
    if (agamaFilter == null || agamaFilter.isEmpty) return raw;
    final target = agamaFilter.toLowerCase();
    final hasAnyAgama =
        raw.any((st) => (st['agama'] ?? '').toString().trim().isNotEmpty);
    if (!hasAnyAgama) return raw;
    return raw
        .where((st) =>
            (st['agama'] ?? '').toString().trim().toLowerCase() == target)
        .toList();
  }

  Future<void> _openGroupModal({int? editIndex}) async {
    final existing = editIndex != null ? _questionGroups[editIndex] : null;
    final nameCtrl = TextEditingController(
      text: existing?.name ?? 'Kelompok ${_questionGroups.length + 1}',
    );
    final Set<String> pickedRombels = {...?existing?.rombels};
    final Set<int> pickedStudentIds = {};
    final Set<String> expandedRombels = {};
    final Set<String> expandedJenjang = {};
    for (final r in pickedRombels) {
      final upper = r.toUpperCase();
      if (upper.startsWith('XII')) {
        expandedJenjang.add('XII');
      } else if (upper.startsWith('XI')) {
        expandedJenjang.add('XI');
      } else if (upper.startsWith('X')) {
        expandedJenjang.add('X');
      } else {
        expandedJenjang.add('Lainnya');
      }
    }

    final List<_QgCatDraft> pickedCats = existing != null
        ? existing.categories
            .map((c) => _QgCatDraft(
                  examId: c.examId,
                  mode: c.mode,
                  jumlah: c.jumlah,
                ))
            .toList()
        : [];

    List<int> studentIdsOf(String rombel) => _studentsOfRombel(
          rombel,
          agamaFilter: _activeAgamaFilter(cats: pickedCats),
        ).map(_studentIdOf).where((id) => id != 0).toList();

    for (final r in pickedRombels) {
      final rIds = studentIdsOf(r);
      final existingInR = rIds.where(_selectedStudents.contains).toList();
      if (existingInR.isNotEmpty) {
        pickedStudentIds.addAll(existingInR);
      } else {
        pickedStudentIds.addAll(rIds);
      }
    }

    void selectAllInRombel(String r) {
      pickedRombels.add(r);
      pickedStudentIds.addAll(studentIdsOf(r));
    }

    void clearRombel(String r) {
      pickedRombels.remove(r);
      pickedStudentIds.removeAll(studentIdsOf(r));
    }
    bool showAllRombels = existing != null &&
        existing.rombels.any((r) => !_rombelNames.contains(r));

    // Rombels already assigned to OTHER groups
    final usedByOthers = <String>{};
    for (var i = 0; i < _questionGroups.length; i++) {
      if (i != editIndex) usedByOthers.addAll(_questionGroups[i].rombels);
    }

    await showBkFormModal<void>(
      context: context,
      title: existing != null ? 'Edit Kelompok Soal' : 'Tambah Kelompok Soal',
      subtitle: 'Pilih kategori soal, rombel & siswa peserta',
      child: StatefulBuilder(
        builder: (ctx, setModal) {
          final baseRombels = showAllRombels ? _allRombelNames : _rombelNames;
          final availRombels = baseRombels
              .where((r) => !usedByOthers.contains(r) || pickedRombels.contains(r))
              .toList();
          final byJenjang = _groupByJenjang(availRombels);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Kelompok Soal *',
                  hintText: 'Contoh: Tipe A / Kelas X',
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Kategori Soal (${pickedCats.length})',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _openCategoryPicker(
                      ctx,
                      (newCat) => setModal(() => pickedCats.add(newCat)),
                      pickedCats.map((c) => c.examId).toSet(),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Tambah Kategori'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (pickedCats.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.cardBorder),
                  ),
                  child: const Text(
                    'Belum ada kategori soal dipilih. Ketuk "Tambah Kategori" di atas.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: AppTheme.muted),
                  ),
                )
              else
                ...List.generate(pickedCats.length, (ci) {
                  final cat = pickedCats[ci];
                  final isSebagian = cat.mode == 'sebagian';
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _examTitle(cat.examId),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _examSubLabel(cat.examId),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppTheme.indigo,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.delete_outline_rounded,
                                  size: 18, color: Color(0xFFDC2626)),
                              onPressed: () =>
                                  setModal(() => pickedCats.removeAt(ci)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            ChoiceChip(
                              selected: !isSebagian,
                              label: const Text('Semua Soal',
                                  style: TextStyle(fontSize: 11.5)),
                              onSelected: (_) => setModal(() {
                                cat.mode = 'semua';
                                cat.jumlah = null;
                              }),
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              selected: isSebagian,
                              label: const Text('Sebagian',
                                  style: TextStyle(fontSize: 11.5)),
                              onSelected: (_) => setModal(() {
                                cat.mode = 'sebagian';
                                cat.jumlah ??= 10;
                              }),
                            ),
                            if (isSebagian) ...[
                              const SizedBox(width: 10),
                              SizedBox(
                                width: 84,
                                child: TextFormField(
                                  initialValue: '${cat.jumlah ?? 10}',
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Jumlah',
                                    isDense: true,
                                  ),
                                  onChanged: (v) {
                                    cat.jumlah = int.tryParse(v.trim());
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  );
                }),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Rombel Peserta (${pickedRombels.length})',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                  if (_allRombelNames.length > _rombelNames.length)
                    TextButton(
                      onPressed: () =>
                          setModal(() => showAllRombels = !showAllRombels),
                      child: Text(showAllRombels
                          ? 'Rombel Diampu'
                          : 'Semua (${_allRombelNames.length})'),
                    ),
                ],
              ),
              ...byJenjang.entries.map((entry) {
                final jenjang = entry.key;
                final rList = entry.value;
                final allPicked = rList.every(pickedRombels.contains);
                final pickedCountInJenjang =
                    rList.where(pickedRombels.contains).length;
                final isJenjangExpanded = expandedJenjang.contains(jenjang);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isJenjangExpanded
                          ? AppTheme.indigo.withValues(alpha: 0.35)
                          : AppTheme.cardBorder,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => setModal(() {
                          if (isJenjangExpanded) {
                            expandedJenjang.remove(jenjang);
                          } else {
                            expandedJenjang.add(jenjang);
                          }
                        }),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                pickedCountInJenjang > 0
                                    ? 'Kelas $jenjang ($pickedCountInJenjang/${rList.length})'
                                    : 'Kelas $jenjang (${rList.length})',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                  color: pickedCountInJenjang > 0
                                      ? AppTheme.indigo
                                      : AppTheme.ink,
                                ),
                              ),
                            ),
                            InkWell(
                              onTap: () {
                                setModal(() {
                                  if (allPicked) {
                                    for (final r in rList) {
                                      clearRombel(r);
                                    }
                                  } else {
                                    for (final r in rList) {
                                      selectAllInRombel(r);
                                    }
                                    expandedJenjang.add(jenjang);
                                  }
                                });
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                child: Text(
                                  allPicked ? 'Batal semua' : 'Pilih semua',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.indigo,
                                  ),
                                ),
                              ),
                            ),
                            Icon(
                              isJenjangExpanded
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              color: AppTheme.muted,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                      if (isJenjangExpanded) ...[
                        const SizedBox(height: 8),
                        ...rList.map((r) {
                        final agamaFilter = _activeAgamaFilter(cats: pickedCats);
                        final rStudents =
                            _studentsOfRombel(r, agamaFilter: agamaFilter);
                        final rIds = rStudents
                            .map(_studentIdOf)
                            .where((id) => id != 0)
                            .toList();
                        final pickedInR =
                            rIds.where(pickedStudentIds.contains).length;
                        final sel = pickedRombels.contains(r);
                        final isExpanded = expandedRombels.contains(r);
                        final isAllInR =
                            sel && (rIds.isEmpty || pickedInR == rIds.length);
                        final isPartialInR =
                            sel && rIds.isNotEmpty && pickedInR > 0 && pickedInR < rIds.length;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: sel
                                  ? AppTheme.indigo.withValues(alpha: 0.4)
                                  : AppTheme.cardBorder,
                            ),
                          ),
                          child: Column(
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(11),
                                onTap: () => setModal(() {
                                  if (isExpanded) {
                                    expandedRombels.remove(r);
                                  } else {
                                    expandedRombels.add(r);
                                  }
                                }),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 9),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              r,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 12.5,
                                                color: sel
                                                    ? AppTheme.indigo
                                                    : AppTheme.ink,
                                              ),
                                            ),
                                            Text(
                                              rIds.isEmpty
                                                  ? (sel
                                                      ? 'Rombel terpilih'
                                                      : 'Tidak ada data siswa')
                                                  : '$pickedInR/${rIds.length} siswa dipilih',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: sel
                                                    ? AppTheme.indigo
                                                    : AppTheme.muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (isAllInR || isPartialInR) ...[
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: (isAllInR
                                                    ? AppTheme.emerald
                                                    : AppTheme.accentAmber)
                                                .withValues(alpha: 0.14),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            isAllInR ? 'Semua' : 'Sebagian',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: isAllInR
                                                  ? AppTheme.emerald
                                                  : AppTheme.accentAmber,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      Icon(
                                        isExpanded
                                            ? Icons.keyboard_arrow_up_rounded
                                            : Icons.keyboard_arrow_down_rounded,
                                        color: AppTheme.muted,
                                        size: 20,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (isExpanded && rStudents.isNotEmpty) ...[
                                const Divider(height: 1),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Daftar Siswa $r',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.muted,
                                        ),
                                      ),
                                      InkWell(
                                        onTap: () => setModal(() {
                                          if (pickedInR == rIds.length) {
                                            clearRombel(r);
                                          } else {
                                            selectAllInRombel(r);
                                          }
                                        }),
                                        child: Text(
                                          pickedInR == rIds.length
                                              ? 'Batal semua'
                                              : 'Pilih semua',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.indigo,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                ...rStudents.map((st) {
                                  final sid = _studentIdOf(st);
                                  final stChecked =
                                      pickedStudentIds.contains(sid);
                                  return CheckboxListTile(
                                    dense: true,
                                    visualDensity: VisualDensity.compact,
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 10),
                                    value: stChecked,
                                    title: Text(
                                      (st['nama'] ?? '-').toString(),
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    subtitle: (st['nisn'] ?? '')
                                            .toString()
                                            .isNotEmpty
                                        ? Text(
                                            (st['nisn'] ?? '').toString(),
                                            style: const TextStyle(
                                                fontSize: 10.5,
                                                color: AppTheme.muted),
                                          )
                                        : null,
                                    onChanged: (v) {
                                      setModal(() {
                                        if (v == true) {
                                          pickedStudentIds.add(sid);
                                          pickedRombels.add(r);
                                        } else {
                                          pickedStudentIds.remove(sid);
                                          final anyLeft = rIds.any(
                                              pickedStudentIds.contains);
                                          if (!anyLeft) {
                                            pickedRombels.remove(r);
                                          }
                                        }
                                      });
                                    },
                                  );
                                }),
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
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: const Icon(Icons.check_rounded),
                onPressed: () {
                  if (nameCtrl.text.trim().isEmpty ||
                      pickedRombels.isEmpty ||
                      pickedCats.isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                        content: Text(
                            'Isi nama kelompok, pilih minimal 1 kategori soal & 1 rombel.'),
                      ),
                    );
                    return;
                  }
                  setState(() {
                    if (existing != null) {
                      for (final oldR in existing.rombels) {
                        _selectedStudents.removeAll(studentIdsOf(oldR));
                      }
                    }
                    for (final r in pickedRombels) {
                      final rIds = studentIdsOf(r).toSet();
                      _selectedStudents.removeAll(rIds);
                      _selectedStudents
                          .addAll(pickedStudentIds.where(rIds.contains));
                    }
                    final draft = _QgDraft(
                      name: nameCtrl.text.trim(),
                      rombels: pickedRombels.toList()..sort(),
                      categories: pickedCats,
                    );
                    if (editIndex != null) {
                      _questionGroups[editIndex] = draft;
                    } else {
                      _questionGroups.add(draft);
                    }
                  });
                  Navigator.of(ctx).pop();
                },
                label: const Text('Simpan Kelompok Soal'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _save() async {
    if (_namaCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama sesi wajib diisi.')),
      );
      return;
    }
    if (_modeMapel == 'khusus' && _subjectId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih mata pelajaran terlebih dahulu.')),
      );
      return;
    }
    if (_questionGroups.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Tambahkan minimal satu kelompok soal & rombel.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final qgPayload = _questionGroups
          .map((g) => {
                'name': g.name,
                'rombels': g.rombels,
                'categories': g.categories.map((c) => c.examId.toString()).toList(),
                'display_mode': g.categories.map((c) => c.mode).toList(),
                'jumlah_soal': g.categories
                    .map((c) => c.mode == 'sebagian' ? c.jumlah : null)
                    .toList(),
              })
          .toList();

      final payload = <String, dynamic>{
        'nama_sesi': _namaCtrl.text.trim(),
        'durasi': int.tryParse(_durasiCtrl.text.trim()) ?? 60,
        'waktu_mulai': _fmtIsoLocal(_waktuMulai),
        'waktu_selesai': _fmtIsoLocal(_waktuSelesai),
        'exam_activity_id': _activityId,
        'subject_id': _modeMapel == 'khusus' ? _subjectId : null,
        'show_answer_detail': _showAnswerDetail,
        'require_token': _requireToken,
        'max_login_attempts': _maxLoginAttempts == 'unlimited'
            ? null
            : int.tryParse(_maxLoginAttempts),
        'max_retakes':
            _maxRetakes == 'unlimited' ? null : int.tryParse(_maxRetakes),
        'auto_send_sismik': _autoSendSismik,
        'mode': _mode,
        if (_mode == 'paper_paket')
          'jumlah_paket': int.tryParse(_paketCtrl.text.trim()) ?? 2,
        'qg': qgPayload,
        'selected_students': _selectedStudents.toList(),
      };

      final repo = ref.read(deltaRepositoryProvider);
      if (_isEdit) {
        await repo.updateSession(widget.sessionId!, payload);
      } else {
        await repo.createSession(payload);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final activityLabel = _activityId == null
        ? 'Tanpa Kegiatan'
        : (_activities.firstWhere(
                (a) => safeJsonInt(a['id']) == _activityId,
                orElse: () => const {})['nama_kegiatan'] ??
            'Pilih Kegiatan')
            .toString();

    final subjectLabel = _subjectId == null
        ? 'Pilih Mata Pelajaran'
        : (_subjects.firstWhere(
                (s) => safeJsonInt(s['id']) == _subjectId,
                orElse: () => const {})['nama'] ??
            'Pilih Mata Pelajaran')
            .toString();

    final assignedRombels = _questionGroups.expand((g) => g.rombels).toSet();
    final eligibleStudents = _allStudents
        .where((st) => assignedRombels.contains((st['kelas'] ?? '').toString()))
        .toList();

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: _isEdit ? 'Edit Sesi Ujian' : 'Buat Sesi Ujian Baru',
        subtitle: 'Pengaturan lengkap mode, jadwal, kelompok soal & peserta',
        gradient: AppTheme.deltaGradient,
      ),
      body: ResponsiveBodyFrame(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? EmptyModernState(
                    icon: Icons.error_outline_rounded,
                    title: 'Gagal memuat data sesi',
                    subtitle: _error!,
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
                    children: [
                      // 1. Mode Sesi (Visual Cards)
                      const ModernSectionHeader(
                        title: '1. Mode Pelaksanaan Ujian',
                        subtitle: 'Pilih metode pengerjaan siswa',
                        accentColor: AppTheme.indigo,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _ModeCard(
                            icon: Icons.devices_rounded,
                            title: 'Digital CBT',
                            selected: _mode == 'digital',
                            onTap: () => setState(() => _mode = 'digital'),
                          ),
                          const SizedBox(width: 8),
                          _ModeCard(
                            icon: Icons.qr_code_scanner_rounded,
                            title: 'Kertas LJK',
                            selected: _mode == 'paper',
                            onTap: () => setState(() => _mode = 'paper'),
                          ),
                          const SizedBox(width: 8),
                          _ModeCard(
                            icon: Icons.layers_rounded,
                            title: 'Paket Soal',
                            selected: _mode == 'paper_paket',
                            onTap: () => setState(() => _mode = 'paper_paket'),
                          ),
                        ],
                      ),
                      if (_mode == 'paper_paket') ...[
                        const SizedBox(height: 10),
                        ModernCard(
                          child: TextField(
                            controller: _paketCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Jumlah Variasi Paket Soal',
                              hintText: 'Contoh: 2',
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),

                      // 2. Identitas & Jadwal
                      const ModernSectionHeader(
                        title: '2. Identitas & Jadwal Sesi',
                        subtitle: 'Nama sesi, kegiatan, mapel & rentang waktu',
                        accentColor: AppTheme.indigo,
                      ),
                      const SizedBox(height: 8),
                      ModernCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _namaCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Nama Sesi Ujian *',
                                hintText: 'Contoh: ASAS Ganjil Matematika XII',
                              ),
                            ),
                            const SizedBox(height: 10),
                            BkDatePickerField(
                              label: 'Kegiatan Ujian',
                              compact: true,
                              valueText: activityLabel,
                              onTap: () async {
                                final p = await showAuroraOptionPickerModal<int>(
                                  context: context,
                                  title: 'Pilih Kegiatan Ujian',
                                  options: [
                                    const AuroraPickerOption<int>(
                                        value: -1, label: 'Tanpa Kegiatan'),
                                    ..._activities.map((a) =>
                                        AuroraPickerOption<int>(
                                          value: safeJsonInt(a['id']),
                                          label: (a['nama_kegiatan'] ?? '-')
                                              .toString(),
                                        )),
                                  ],
                                  currentValue: _activityId ?? -1,
                                );
                                if (p != null) {
                                  setState(
                                      () => _activityId = p == -1 ? null : p);
                                }
                              },
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: ChoiceChip(
                                    selected: _modeMapel == 'khusus',
                                    label: const Text('1 Mapel Khusus'),
                                    onSelected: (_) =>
                                        setState(() => _modeMapel = 'khusus'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ChoiceChip(
                                    selected: _modeMapel == 'campuran',
                                    label: const Text('Campuran Mapel'),
                                    onSelected: (_) => setState(
                                        () => _modeMapel = 'campuran'),
                                  ),
                                ),
                              ],
                            ),
                            if (_modeMapel == 'khusus') ...[
                              const SizedBox(height: 10),
                              BkDatePickerField(
                                label: 'Mata Pelajaran Khusus',
                                compact: true,
                                valueText: subjectLabel,
                                onTap: () => _openSubjectPicker(
                                  currentId: _subjectId,
                                  onPicked: (p) =>
                                      setState(() => _subjectId = p),
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            TextField(
                              controller: _durasiCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                  labelText: 'Durasi Ujian (menit) *'),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: BkDatePickerField(
                                    label: 'Waktu Mulai',
                                    compact: true,
                                    valueText: _fmtDisplay(_waktuMulai),
                                    onTap: () => _pickDateTime(isStart: true),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: BkDatePickerField(
                                    label: 'Waktu Selesai',
                                    compact: true,
                                    valueText: _fmtDisplay(_waktuSelesai),
                                    onTap: () => _pickDateTime(isStart: false),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 3. Kelompok Soal & Rombel
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: ModernSectionHeader(
                              title:
                                  '3. Kelompok Soal (${_questionGroups.length})',
                              subtitle: 'Kategori soal (Semua/Sebagian) & rombel',
                              accentColor: AppTheme.indigo,
                            ),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: () => _openGroupModal(),
                            icon: const Icon(Icons.add_rounded, size: 17),
                            label: const Text('Tambah'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (_questionGroups.isEmpty)
                        ModernCard(
                          child: const Text(
                            'Belum ada kelompok soal. Ketuk "Tambah" untuk memilih kategori bank soal dan rombel peserta.',
                            style:
                                TextStyle(fontSize: 12.5, color: AppTheme.muted),
                          ),
                        )
                      else
                        ...List.generate(_questionGroups.length, (i) {
                          final g = _questionGroups[i];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppTheme.cardBorder),
                              boxShadow: AppTheme.softShadow(AppTheme.indigo),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.layers_rounded,
                                        color: AppTheme.indigo, size: 18),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        g.name,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14),
                                      ),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.edit_outlined,
                                          size: 18),
                                      onPressed: () =>
                                          _openGroupModal(editIndex: i),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 18,
                                          color: Color(0xFFDC2626)),
                                      onPressed: () => setState(() {
                                        for (final r in g.rombels) {
                                          for (final st in _studentsOfRombel(r)) {
                                            _selectedStudents
                                                .remove(_studentIdOf(st));
                                          }
                                        }
                                        _questionGroups.removeAt(i);
                                      }),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ...g.categories.map((c) {
                                  final badge = c.mode == 'sebagian'
                                      ? 'Sebagian (${c.jumlah ?? 0} soal)'
                                      : 'Semua soal';
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.library_books_rounded,
                                            size: 13, color: AppTheme.indigo),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            _examTitle(c.examId),
                                            style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: (c.mode == 'sebagian'
                                                    ? AppTheme.accentAmber
                                                    : AppTheme.emerald)
                                                .withValues(alpha: 0.12),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            badge,
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: c.mode == 'sebagian'
                                                  ? AppTheme.accentAmber
                                                  : AppTheme.emerald,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 5,
                                  runSpacing: 5,
                                  children: g.rombels.map((r) {
                                    final rStudents = _studentsOfRombel(
                                      r,
                                      agamaFilter:
                                          _activeAgamaFilter(cats: g.categories),
                                    );
                                    final pickedCount = rStudents
                                        .where((st) => _selectedStudents
                                            .contains(_studentIdOf(st)))
                                        .length;
                                    final label = rStudents.isEmpty
                                        ? r
                                        : (_selectedStudents.isEmpty ||
                                                pickedCount == rStudents.length)
                                            ? '$r (${rStudents.length})'
                                            : '$r ($pickedCount/${rStudents.length})';
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppTheme.secondary
                                            .withValues(alpha: 0.10),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        label,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.secondary,
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                          );
                        }),

                      if (eligibleStudents.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        ModernCard(
                          onTap: () async {
                            await showBkFormModal<void>(
                              context: context,
                              title: 'Pilih Peserta Khusus',
                              subtitle:
                                  'Kosongkan jika semua siswa rombel terpilih ikut ujian',
                              child: StatefulBuilder(
                                builder: (ctx, setModal) => Column(
                                  children: [
                                    if (_selectedStudents.isNotEmpty)
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton(
                                          onPressed: () {
                                            setModal(
                                                () => _selectedStudents.clear());
                                            setState(() {});
                                          },
                                          child: const Text('Reset Semua'),
                                        ),
                                      ),
                                    ...eligibleStudents.take(150).map((st) {
                                      final sid = safeJsonInt(st['id']);
                                      return CheckboxListTile(
                                        dense: true,
                                        value: _selectedStudents.contains(sid),
                                        title: Text(
                                            (st['nama'] ?? '-').toString(),
                                            style:
                                                const TextStyle(fontSize: 12.5)),
                                        subtitle: Text(
                                            '${st['kelas'] ?? '-'} • ${st['nisn'] ?? '-'}',
                                            style:
                                                const TextStyle(fontSize: 11)),
                                        onChanged: (v) {
                                          setModal(() {
                                            if (v == true) {
                                              _selectedStudents.add(sid);
                                            } else {
                                              _selectedStudents.remove(sid);
                                            }
                                          });
                                          setState(() {});
                                        },
                                      );
                                    }),
                                  ],
                                ),
                              ),
                            );
                          },
                          child: Row(
                            children: [
                              const Icon(Icons.people_alt_rounded,
                                  color: AppTheme.emerald),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Peserta Ujian',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5),
                                    ),
                                    Text(
                                      _selectedStudents.isEmpty
                                          ? 'Semua ${eligibleStudents.length} siswa di rombel terpilih'
                                          : '${_selectedStudents.length} peserta khusus dipilih',
                                      style: const TextStyle(
                                          fontSize: 12, color: AppTheme.muted),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded,
                                  color: AppTheme.muted),
                            ],
                          ),
                        ),
                      ],

                      if (_mode == 'digital') ...[
                        const SizedBox(height: 16),
                        const ModernSectionHeader(
                          title: '4. Pengaturan Ujian Digital',
                          subtitle: 'Token, pembahasan, batas login & ulang',
                          accentColor: AppTheme.indigo,
                        ),
                        const SizedBox(height: 8),
                        ModernCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Wajib Token Ujian',
                                    style: TextStyle(fontSize: 13)),
                                value: _requireToken,
                                onChanged: (v) =>
                                    setState(() => _requireToken = v),
                              ),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text(
                                    'Tampilkan Detail Jawaban & Pembahasan',
                                    style: TextStyle(fontSize: 13)),
                                value: _showAnswerDetail,
                                onChanged: (v) =>
                                    setState(() => _showAnswerDetail = v),
                              ),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text(
                                    'Kirim Nilai Otomatis ke SISMIK',
                                    style: TextStyle(fontSize: 13)),
                                value: _autoSendSismik,
                                onChanged: (v) =>
                                    setState(() => _autoSendSismik = v),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child: BkDatePickerField(
                                      label: 'Maks. Kunci/Login',
                                      compact: true,
                                      valueText:
                                          _maxLoginAttempts == 'unlimited'
                                              ? 'Tanpa Batas'
                                              : '${_maxLoginAttempts}x',
                                      onTap: () async {
                                        final p =
                                            await showAuroraOptionPickerModal<
                                                String>(
                                          context: context,
                                          title: 'Maks. Percobaan Login',
                                          options: const [
                                            AuroraPickerOption(
                                                value: 'unlimited',
                                                label: 'Tanpa Batas'),
                                            AuroraPickerOption(
                                                value: '1', label: '1x'),
                                            AuroraPickerOption(
                                                value: '2', label: '2x'),
                                            AuroraPickerOption(
                                                value: '3', label: '3x'),
                                            AuroraPickerOption(
                                                value: '5', label: '5x'),
                                          ],
                                          currentValue: _maxLoginAttempts,
                                        );
                                        if (p != null) {
                                          setState(
                                              () => _maxLoginAttempts = p);
                                        }
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: BkDatePickerField(
                                      label: 'Maks. Ujian Ulang',
                                      compact: true,
                                      valueText: _maxRetakes == 'unlimited'
                                          ? 'Tanpa Batas'
                                          : '${_maxRetakes}x',
                                      onTap: () async {
                                        final p =
                                            await showAuroraOptionPickerModal<
                                                String>(
                                          context: context,
                                          title: 'Maks. Ujian Ulang',
                                          options: const [
                                            AuroraPickerOption(
                                                value: '0',
                                                label: '0x (Tidak Ada)'),
                                            AuroraPickerOption(
                                                value: '1', label: '1x'),
                                            AuroraPickerOption(
                                                value: '2', label: '2x'),
                                            AuroraPickerOption(
                                                value: '3', label: '3x'),
                                            AuroraPickerOption(
                                                value: 'unlimited',
                                                label: 'Tanpa Batas'),
                                          ],
                                          currentValue: _maxRetakes,
                                        );
                                        if (p != null) {
                                          setState(() => _maxRetakes = p);
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: const Icon(Icons.save_rounded),
                        label: Text(_saving
                            ? 'Menyimpan...'
                            : (_isEdit
                                ? 'Simpan Perubahan Sesi'
                                : 'Buat Sesi Ujian')),
                      ),
                    ],
                  ),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: selected
                ? AppTheme.indigo.withValues(alpha: 0.10)
                : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppTheme.indigo : AppTheme.cardBorder,
              width: selected ? 1.6 : 1,
            ),
            boxShadow: selected ? AppTheme.softShadow(AppTheme.indigo) : null,
          ),
          child: Column(
            children: [
              Icon(icon,
                  size: 22,
                  color: selected ? AppTheme.indigo : AppTheme.muted),
              const SizedBox(height: 6),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: selected ? AppTheme.indigo : AppTheme.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QgDraft {
  _QgDraft({
    required this.name,
    required this.rombels,
    required this.categories,
  });

  final String name;
  final List<String> rombels;
  final List<_QgCatDraft> categories;
}

class _QgCatDraft {
  _QgCatDraft({
    required this.examId,
    this.mode = 'semua',
    this.jumlah,
  });

  final int examId;
  String mode;
  int? jumlah;
}
