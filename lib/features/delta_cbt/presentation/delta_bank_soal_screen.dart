import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../sismik/data/sismik_repository.dart';
import '../../sismik/presentation/guru_bk_widgets.dart';
import '../data/delta_repository.dart';
import 'delta_bank_soal_tools_modals.dart';
import 'delta_question_editor_screen.dart';
import 'widgets/question_html_view.dart';

// ==================== EXPLORER BANK SOAL (MAPEL -> TOPIK -> SUB TOPIK -> KATEGORI) ====================

class DeltaBankSoalScreen extends ConsumerStatefulWidget {
  const DeltaBankSoalScreen({super.key});

  @override
  ConsumerState<DeltaBankSoalScreen> createState() =>
      _DeltaBankSoalScreenState();
}

class _DeltaBankSoalScreenState extends ConsumerState<DeltaBankSoalScreen> {
  final _searchCtrl = TextEditingController();
  int? _selectedSubjectId;
  bool _showSubjectPicker = false;
  final List<Map<String, dynamic>> _topicStack = [];
  String _creatorFilter = 'all';

  List<Map<String, dynamic>> _exams = [];
  List<Map<String, dynamic>> _subjects = [];
  List<Map<String, dynamic>> _topicTree = [];
  List<int> _teacherSubjectIds = [];
  Map<String, dynamic> _usage = const {};
  String _teacherNip = '';
  bool _loading = true;
  bool _loadingTree = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(deltaRepositoryProvider);
      final res = await repo.fetchBankSoal();
      Map<String, dynamic> usageMap = const {};
      try {
        usageMap = await repo.fetchBankSoalUsage();
      } catch (_) {}

      final defaults = safeJsonMap(res['defaults']);
      final subjects = safeJsonMapList(res['subjects']);
      final exams = safeJsonMapList(res['exams'] ?? res['data']);
      final teacherSubjIds = (defaults['teacherSubjectIds'] as List? ?? const [])
          .map((e) => safeJsonInt(e))
          .where((id) => id > 0)
          .toList();

      int? initialSubj = _selectedSubjectId;
      if (initialSubj == null) {
        if (teacherSubjIds.isNotEmpty) {
          initialSubj = teacherSubjIds.first;
        } else if (subjects.isNotEmpty) {
          initialSubj = safeJsonInt(subjects.first['id']);
        }
      }

      if (mounted) {
        setState(() {
          _exams = exams;
          _subjects = subjects;
          _teacherSubjectIds = teacherSubjIds;
          _usage = usageMap;
          _teacherNip = (defaults['teacherNip'] ?? '').toString();
          _selectedSubjectId = initialSubj;
          _loading = false;
        });
      }
      if (initialSubj != null) {
        await _loadTopicTree(initialSubj);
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

  Future<void> _loadTopicTree(int subjectId) async {
    setState(() => _loadingTree = true);
    try {
      final tree =
          await ref.read(deltaRepositoryProvider).fetchTopicTree(subjectId);
      if (mounted) {
        setState(() {
          _topicTree = tree;
          _loadingTree = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _topicTree = [];
          _loadingTree = false;
        });
      }
    }
  }

  Future<void> _selectSubject(int subjectId) async {
    setState(() {
      _selectedSubjectId = subjectId;
      _showSubjectPicker = false;
      _topicStack.clear();
      _searchCtrl.clear();
    });
    await _loadTopicTree(subjectId);
  }

  List<Map<String, dynamic>> get _subjectExams {
    return _exams.where((e) {
      if (_selectedSubjectId != null &&
          safeJsonInt(e['subject_id']) != _selectedSubjectId) {
        return false;
      }
      if (_creatorFilter == 'mine' && _teacherNip.isNotEmpty) {
        if ((e['created_by_nip'] ?? '').toString() != _teacherNip) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  List<Map<String, dynamic>> get _currentSubTopics {
    final parentId =
        _topicStack.isEmpty ? null : safeJsonInt(_topicStack.last['id']);
    final list = _topicTree.where((node) {
      final pid =
          node['parent_id'] == null ? null : safeJsonInt(node['parent_id']);
      return pid == parentId;
    }).toList();
    list.sort((a, b) => (a['nama'] ?? '')
        .toString()
        .toLowerCase()
        .compareTo((b['nama'] ?? '').toString().toLowerCase()));
    return list;
  }

  List<Map<String, dynamic>> get _currentExams {
    final q = _searchCtrl.text.trim().toLowerCase();
    final all = _subjectExams;
    final List<Map<String, dynamic>> list;
    if (q.isNotEmpty) {
      list = all.where((e) {
        final hay =
            '${e['kategori'] ?? ''} ${e['topik'] ?? ''} ${e['created_by_name'] ?? ''}'
                .toLowerCase();
        return hay.contains(q);
      }).toList();
    } else if (_topicStack.isEmpty) {
      final treeNames = _topicTree
          .map((t) => (t['nama'] ?? '').toString().toLowerCase())
          .toSet();
      list = all.where((e) {
        final tid = e['topic_id'] == null ? null : safeJsonInt(e['topic_id']);
        if (tid != null && tid > 0) return false;
        final topikStr = (e['topik'] ?? '').toString().trim().toLowerCase();
        if (topikStr.isNotEmpty && treeNames.contains(topikStr)) return false;
        return true;
      }).toList();
    } else {
      final currentNode = _topicStack.last;
      final currentId = safeJsonInt(currentNode['id']);
      final currentName = (currentNode['nama'] ?? '').toString().toLowerCase();
      list = all.where((e) {
        final tid = e['topic_id'] == null ? null : safeJsonInt(e['topic_id']);
        if (tid != null && tid > 0) return tid == currentId;
        final topikStr = (e['topik'] ?? '').toString().trim().toLowerCase();
        return topikStr == currentName;
      }).toList();
    }
    list.sort((a, b) => (a['kategori'] ?? '')
        .toString()
        .toLowerCase()
        .compareTo((b['kategori'] ?? '').toString().toLowerCase()));
    return list;
  }

  Future<void> _openCategoryModal({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final katCtrl = TextEditingController(
        text: (existing?['kategori'] ?? '').toString());
    final topikCtrl = TextEditingController(
        text: (existing?['topik'] ??
                (_topicStack.isNotEmpty
                    ? (_topicStack.last['nama'] ?? '').toString()
                    : ''))
            .toString());
    final deskCtrl = TextEditingController(
        text: (existing?['deskripsi'] ?? '').toString());
    int? pickedSubjId = existing != null
        ? safeJsonInt(existing['subject_id'])
        : _selectedSubjectId;
    final currentTopicId = _topicStack.isEmpty
        ? null
        : safeJsonInt(_topicStack.last['id']);
    bool saving = false;

    final saved = await showBkFormModal<bool>(
      context: context,
      title: isEdit ? 'Edit Kategori Bank Soal' : 'Buat Kategori Bank Soal',
      child: StatefulBuilder(
        builder: (ctx, setModal) {
          final subjName = _subjects
              .firstWhere((s) => safeJsonInt(s['id']) == pickedSubjId,
                  orElse: () => const {})['nama']
              ?.toString();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_subjects.isNotEmpty) ...[
                BkDatePickerField(
                  label: 'Mata Pelajaran',
                  compact: true,
                  valueText: subjName ?? 'Pilih Mapel',
                  onTap: () async {
                    final p = await showAuroraOptionPickerModal<int>(
                      context: ctx,
                      title: 'Pilih Mata Pelajaran',
                      options: _subjects
                          .map((s) => AuroraPickerOption<int>(
                                value: safeJsonInt(s['id']),
                                label: (s['nama'] ?? '-').toString(),
                              ))
                          .toList(),
                      currentValue: pickedSubjId,
                    );
                    if (p != null) setModal(() => pickedSubjId = p);
                  },
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: katCtrl,
                decoration: const InputDecoration(
                    labelText: 'Nama Kategori Bank Soal *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: topikCtrl,
                decoration:
                    const InputDecoration(labelText: 'Topik / Folder (opsional)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: deskCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Deskripsi'),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (katCtrl.text.trim().isEmpty ||
                            pickedSubjId == null) {
                          return;
                        }
                        setModal(() => saving = true);
                        try {
                          final repo = ref.read(deltaRepositoryProvider);
                          final payload = {
                            'kategori': katCtrl.text.trim(),
                            'subject_id': pickedSubjId,
                            if (!isEdit && currentTopicId != null)
                              'topic_id': currentTopicId,
                            if (topikCtrl.text.trim().isNotEmpty)
                              'topik': topikCtrl.text.trim(),
                            'deskripsi': deskCtrl.text.trim(),
                          };
                          if (isEdit) {
                            await repo.updateBankSoal(
                                safeJsonInt(existing['id']), payload);
                          } else {
                            await repo.createBankSoal(payload);
                          }
                          if (ctx.mounted) Navigator.of(ctx).pop(true);
                        } catch (e) {
                          if (ctx.mounted) {
                            setModal(() => saving = false);
                            ScaffoldMessenger.of(ctx)
                                .showSnackBar(SnackBar(content: Text('$e')));
                          }
                        }
                      },
                child: Text(isEdit ? 'Simpan Perubahan' : 'Buat Kategori'),
              ),
            ],
          );
        },
      ),
    );
    if (saved == true) _loadInitial();
  }

  Widget _buildSubjectSelector() {
    final mySubjects = _subjects
        .where((s) => _teacherSubjectIds.contains(safeJsonInt(s['id'])))
        .toList();
    final otherSubjects = _subjects
        .where((s) => !_teacherSubjectIds.contains(safeJsonInt(s['id'])))
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 84),
      children: [
        if (mySubjects.isNotEmpty) ...[
          const Text(
            'Mata Pelajaran Anda',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 8),
          ...mySubjects.map((s) => _subjectTile(s, isMine: true)),
          const SizedBox(height: 16),
        ],
        const Text(
          'Mata Pelajaran Guru Lainnya',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14,
            color: AppTheme.ink,
          ),
        ),
        const SizedBox(height: 8),
        ...otherSubjects.map((s) => _subjectTile(s, isMine: false)),
      ],
    );
  }

  Widget _subjectTile(Map<String, dynamic> s, {required bool isMine}) {
    final sid = safeJsonInt(s['id']);
    final count = _exams
        .where((e) => safeJsonInt(e['subject_id']) == sid)
        .length;
    final selected = sid == _selectedSubjectId;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ModernCard(
        onTap: () => _selectSubject(sid),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor:
                  (isMine ? AppTheme.indigo : AppTheme.primary).withValues(alpha: 0.14),
              child: Icon(
                Icons.menu_book_rounded,
                color: isMine ? AppTheme.indigo : AppTheme.primary,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (s['nama'] ?? '-').toString(),
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                  Text(
                    '$count kategori bank soal${isMine ? ' • Mapel Anda' : ''}',
                    style:
                        const TextStyle(fontSize: 11.5, color: AppTheme.muted),
                  ),
                ],
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle_rounded, color: AppTheme.emerald),
            const Icon(Icons.chevron_right_rounded, color: AppTheme.muted),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final subjObj = _subjects.firstWhere(
      (s) => safeJsonInt(s['id']) == _selectedSubjectId,
      orElse: () => const {},
    );
    final subjName = (subjObj['nama'] ?? 'Pilih Mata Pelajaran').toString();
    final subTopics = _currentSubTopics;
    final exams = _currentExams;

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Bank Soal DELTA',
        subtitle: _showSubjectPicker
            ? 'Pilih Mata Pelajaran'
            : subjName,
        gradient: AppTheme.deltaGradient,
        actions: [
          if (!_showSubjectPicker)
            TextButton.icon(
              onPressed: () => setState(() => _showSubjectPicker = true),
              icon: const Icon(Icons.swap_horiz_rounded,
                  color: Colors.white, size: 18),
              label: const Text('Ganti Mapel',
                  style: TextStyle(color: Colors.white, fontSize: 12)),
            ),
        ],
      ),
      floatingActionButton: _showSubjectPicker
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openCategoryModal(),
              backgroundColor: AppTheme.indigo,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Kategori Baru'),
            ),
      body: ResponsiveBodyFrame(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? EmptyModernState(
                    icon: Icons.error_outline_rounded,
                    title: 'Gagal memuat Bank Soal',
                    subtitle: _error!,
                    action: FilledButton(
                      onPressed: _loadInitial,
                      child: const Text('Coba Lagi'),
                    ),
                  )
                : _showSubjectPicker
                    ? _buildSubjectSelector()
                    : Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      ActionChip(
                                        avatar: const Icon(
                                            Icons.home_work_rounded,
                                            size: 16),
                                        label: Text(subjName,
                                            style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700)),
                                        onPressed: () => setState(
                                            () => _topicStack.clear()),
                                      ),
                                      ...List.generate(_topicStack.length, (i) {
                                        final t = _topicStack[i];
                                        return Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Padding(
                                              padding: EdgeInsets.symmetric(
                                                  horizontal: 4),
                                              child: Icon(
                                                  Icons.chevron_right_rounded,
                                                  size: 16,
                                                  color: AppTheme.muted),
                                            ),
                                            ActionChip(
                                              label: Text(
                                                  (t['nama'] ?? '-').toString(),
                                                  style: const TextStyle(
                                                      fontSize: 12)),
                                              onPressed: () => setState(() {
                                                _topicStack.removeRange(
                                                    i + 1, _topicStack.length);
                                              }),
                                            ),
                                          ],
                                        );
                                      }),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _searchCtrl,
                                        onChanged: (_) => setState(() {}),
                                        decoration: const InputDecoration(
                                          hintText:
                                              'Cari kategori soal di mapel ini...',
                                          prefixIcon:
                                              Icon(Icons.search_rounded),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    SizedBox(
                                      width: 118,
                                      child: BkDatePickerField(
                                        label: 'Pembuat',
                                        compact: true,
                                        valueText: _creatorFilter == 'mine'
                                            ? 'Saya'
                                            : 'Semua',
                                        onTap: () async {
                                          final p =
                                              await showAuroraOptionPickerModal<
                                                  String>(
                                            context: context,
                                            title: 'Filter Pembuat',
                                            options: const [
                                              AuroraPickerOption(
                                                  value: 'all',
                                                  label: 'Semua Guru'),
                                              AuroraPickerOption(
                                                  value: 'mine',
                                                  label: 'Milik Saya'),
                                            ],
                                            currentValue: _creatorFilter,
                                          );
                                          if (p != null) {
                                            setState(() => _creatorFilter = p);
                                          }
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: _loadingTree
                                ? const Center(
                                    child: CircularProgressIndicator())
                                : RefreshIndicator(
                                    onRefresh: _loadInitial,
                                    child: (subTopics.isEmpty && exams.isEmpty)
                                        ? const EmptyModernState(
                                            icon: Icons.folder_open_rounded,
                                            title: 'Belum ada topik atau kategori',
                                            subtitle:
                                                'Pilih mapel lain atau buat kategori baru.',
                                          )
                                        : ListView(
                                            padding: const EdgeInsets.fromLTRB(
                                                16, 4, 16, 88),
                                            children: [
                                              if (_topicStack.isNotEmpty)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          bottom: 8),
                                                  child: TextButton.icon(
                                                    onPressed: () => setState(
                                                        () => _topicStack
                                                            .removeLast()),
                                                    icon: const Icon(
                                                        Icons.arrow_back_rounded,
                                                        size: 18),
                                                    label: const Text(
                                                        'Kembali ke Folder Sebelumnya'),
                                                  ),
                                                ),
                                              if (_searchCtrl.text
                                                  .trim()
                                                  .isEmpty)
                                                ...subTopics.map((node) {
                                                  final nid = safeJsonInt(
                                                      node['id']);
                                                  final childFolders =
                                                      _topicTree
                                                          .where((c) =>
                                                              safeJsonInt(c[
                                                                  'parent_id']) ==
                                                              nid)
                                                          .length;
                                                  final jmlBank = safeJsonInt(
                                                      node['jumlah_bank_soal']);
                                                  return Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                            bottom: 8),
                                                    child: ModernCard(
                                                      onTap: () => setState(() =>
                                                          _topicStack
                                                              .add(node)),
                                                      child: Row(
                                                        children: [
                                                          Container(
                                                            width: 40,
                                                            height: 40,
                                                            decoration:
                                                                BoxDecoration(
                                                              color: AppTheme
                                                                  .accentAmber
                                                                  .withValues(
                                                                      alpha:
                                                                          0.14),
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          12),
                                                            ),
                                                            child: const Icon(
                                                              Icons
                                                                  .folder_rounded,
                                                              color: AppTheme
                                                                  .accentAmber,
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                              width: 12),
                                                          Expanded(
                                                            child: Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                Text(
                                                                  (node['nama'] ??
                                                                          '-')
                                                                      .toString(),
                                                                  style: const TextStyle(
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w800,
                                                                      fontSize:
                                                                          14),
                                                                ),
                                                                Text(
                                                                  [
                                                                    if (childFolders >
                                                                        0)
                                                                      '$childFolders sub-topik',
                                                                    '$jmlBank kategori soal',
                                                                  ].join(' • '),
                                                                  style: const TextStyle(
                                                                      fontSize:
                                                                          11.5,
                                                                      color: AppTheme
                                                                          .muted),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                          const Icon(
                                                              Icons
                                                                  .chevron_right_rounded,
                                                              color: AppTheme
                                                                  .muted),
                                                        ],
                                                      ),
                                                    ),
                                                  );
                                                }),
                                              ...exams.map((e) {
                                                final id = safeJsonInt(e['id']);
                                                final qCount = safeJsonInt(
                                                    e['questionsCount'] ??
                                                        e['question_count'] ??
                                                        e['questions_count']);
                                                final creator =
                                                    (e['created_by_name'] ??
                                                            '-')
                                                        .toString();
                                                final usageList = safeJsonMapList(
                                                    _usage['$id']);
                                                final isMine = _teacherNip
                                                        .isNotEmpty &&
                                                    (e['created_by_nip'] ?? '')
                                                            .toString() ==
                                                        _teacherNip;

                                                return Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          bottom: 10),
                                                  child: ModernCard(
                                                    onTap: () =>
                                                        Navigator.of(context)
                                                            .push(
                                                              MaterialPageRoute(
                                                                builder: (_) =>
                                                                    DeltaBankSoalDetailScreen(
                                                                  examId: id,
                                                                  examSummary:
                                                                      e,
                                                                  usageItems:
                                                                      usageList,
                                                                ),
                                                              ),
                                                            )
                                                            .then((_) =>
                                                                _loadInitial()),
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Row(
                                                          children: [
                                                            Container(
                                                              padding:
                                                                  const EdgeInsets
                                                                      .symmetric(
                                                                      horizontal:
                                                                          8,
                                                                      vertical:
                                                                          3),
                                                              decoration:
                                                                  BoxDecoration(
                                                                color: AppTheme
                                                                    .indigo
                                                                    .withValues(
                                                                        alpha:
                                                                            0.12),
                                                                borderRadius:
                                                                    BorderRadius
                                                                        .circular(
                                                                            999),
                                                              ),
                                                              child: Text(
                                                                '$qCount soal',
                                                                style:
                                                                    const TextStyle(
                                                                  fontSize: 11,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                  color: AppTheme
                                                                      .indigo,
                                                                ),
                                                              ),
                                                            ),
                                                            if (usageList
                                                                .isNotEmpty) ...[
                                                              const SizedBox(
                                                                  width: 6),
                                                              Container(
                                                                padding:
                                                                    const EdgeInsets
                                                                        .symmetric(
                                                                        horizontal:
                                                                            8,
                                                                        vertical:
                                                                            3),
                                                                decoration:
                                                                    BoxDecoration(
                                                                  color: AppTheme
                                                                      .accentAmber
                                                                      .withValues(
                                                                          alpha:
                                                                              0.14),
                                                                  borderRadius:
                                                                      BorderRadius
                                                                          .circular(
                                                                              999),
                                                                ),
                                                                child: Text(
                                                                  'Dipakai ${usageList.length}×',
                                                                  style: const TextStyle(
                                                                      fontSize:
                                                                          10.5,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w700,
                                                                      color: AppTheme
                                                                          .accentAmber),
                                                                ),
                                                              ),
                                                            ],
                                                            const Spacer(),
                                                            if (isMine) ...[
                                                              IconButton(
                                                                icon: const Icon(
                                                                    Icons
                                                                        .edit_outlined,
                                                                    size: 18),
                                                                onPressed: () =>
                                                                    _openCategoryModal(
                                                                        existing:
                                                                            e),
                                                              ),
                                                              IconButton(
                                                                icon: const Icon(
                                                                    Icons
                                                                        .delete_outline_rounded,
                                                                    size: 18,
                                                                    color: Color(
                                                                        0xFFDC2626)),
                                                                onPressed:
                                                                    () async {
                                                                  try {
                                                                    await ref
                                                                        .read(
                                                                            deltaRepositoryProvider)
                                                                        .deleteBankSoal(
                                                                            id);
                                                                    _loadInitial();
                                                                  } catch (err) {
                                                                    if (context
                                                                        .mounted) {
                                                                      ScaffoldMessenger.of(
                                                                              context)
                                                                          .showSnackBar(SnackBar(
                                                                              content: Text('$err')));
                                                                    }
                                                                  }
                                                                },
                                                              ),
                                                            ],
                                                          ],
                                                        ),
                                                        const SizedBox(
                                                            height: 4),
                                                        Text(
                                                          (e['kategori'] ?? '-')
                                                              .toString(),
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 14,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                            color: AppTheme.ink,
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                            height: 4),
                                                        Text(
                                                          'Pembuat: $creator',
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 11.5,
                                                            color:
                                                                AppTheme.muted,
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
                        ],
                      ),
      ),
    );
  }
}

// ==================== DETAIL KATEGORI (DAFTAR SOAL) ====================

class DeltaBankSoalDetailScreen extends ConsumerStatefulWidget {
  const DeltaBankSoalDetailScreen({
    super.key,
    required this.examId,
    required this.examSummary,
    this.usageItems = const [],
  });

  final int examId;
  final Map<String, dynamic> examSummary;
  final List<Map<String, dynamic>> usageItems;

  @override
  ConsumerState<DeltaBankSoalDetailScreen> createState() =>
      _DeltaBankSoalDetailScreenState();
}

class _DeltaBankSoalDetailScreenState
    extends ConsumerState<DeltaBankSoalDetailScreen> {
  final _searchCtrl = TextEditingController();
  String _tipeFilter = '';
  String _levelFilter = '';
  String _statusFilter = '';
  bool _multiSelect = false;
  final Set<int> _selectedIds = {};

  Map<String, dynamic> _exam = const {};
  List<Map<String, dynamic>> _questions = [];
  Map<String, dynamic> _analisisMap = const {};
  bool _canEdit = true;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _exam = widget.examSummary;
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
      final res = await repo.fetchExamQuestions(widget.examId);
      Map<String, dynamic> analisis = const {};
      try {
        analisis = await repo.fetchAnalisisButirKategori(widget.examId);
      } catch (_) {}

      if (mounted) {
        setState(() {
          if (res['exam'] is Map) _exam = safeJsonMap(res['exam']);
          _questions = safeJsonMapList(res['questions']);
          _canEdit = res['can_edit'] != false;
          _analisisMap = analisis;
          _selectedIds.clear();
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

  List<Map<String, dynamic>> get _filteredQuestions {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _questions.where((item) {
      if (_tipeFilter.isNotEmpty &&
          (item['tipe'] ?? '').toString() != _tipeFilter) {
        return false;
      }
      if (_levelFilter.isNotEmpty) {
        final lvl = safeJsonInt(item['level']);
        if ('C$lvl' != _levelFilter) return false;
      }
      if (_statusFilter.isNotEmpty &&
          (item['status_soal'] ?? 'active').toString() != _statusFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      final plain =
          '${item['pertanyaan'] ?? ''} ${item['pembahasan'] ?? ''} ${item['tag_kelompok'] ?? ''} ${item['elemen'] ?? ''}'
              .replaceAll(RegExp(r'<[^>]*>'), ' ')
              .toLowerCase();
      return plain.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final list = _filteredQuestions;
    final examTitle = (_exam['kategori'] ?? 'Bank Soal').toString();
    final subjectId = safeJsonInt(_exam['subject_id']);

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: examTitle,
        subtitle: '${_questions.length} butir soal',
        gradient: AppTheme.deltaGradient,
        actions: [
          if (_canEdit && _multiSelect && _selectedIds.isNotEmpty)
            IconButton(
              tooltip: 'Hapus Terpilih',
              icon: const Icon(Icons.delete_sweep_rounded),
              onPressed: () async {
                await ref
                    .read(deltaRepositoryProvider)
                    .bulkDeleteQuestions(widget.examId, _selectedIds.toList());
                setState(() => _multiSelect = false);
                _load();
              },
            ),
          if (_canEdit)
            IconButton(
              tooltip: _multiSelect ? 'Batal Pilih' : 'Pilih Banyak',
              icon: Icon(
                  _multiSelect ? Icons.close_rounded : Icons.checklist_rounded),
              onPressed: () => setState(() {
                _multiSelect = !_multiSelect;
                _selectedIds.clear();
              }),
            ),
        ],
      ),
      floatingActionButton: _canEdit
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (_) => DeltaQuestionEditorScreen(
                        examId: widget.examId,
                        subjectId: subjectId,
                      ),
                    ),
                  )
                  .then((saved) {
                    if (saved == true) _load();
                  }),
              backgroundColor: AppTheme.indigo,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Buat Soal'),
            )
          : null,
      body: ResponsiveBodyFrame(
        child: Column(
          children: [
            if (_canEdit)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.upload_file_rounded, size: 17),
                      label: const Text('Import Soal'),
                      onPressed: () => showDeltaImportSoalModal(
                        context: context,
                        ref: ref,
                        examId: widget.examId,
                        examTitle: examTitle,
                        onSuccess: _load,
                      ),
                    ),
                    const SizedBox(width: 6),
                    ActionChip(
                      avatar: const Icon(Icons.copy_all_rounded, size: 17),
                      label: const Text('Salin Soal'),
                      onPressed: () => showDeltaCopyQuestionsModal(
                        context: context,
                        ref: ref,
                        examId: widget.examId,
                        onSuccess: _load,
                      ),
                    ),
                    const SizedBox(width: 6),
                    ActionChip(
                      avatar: const Icon(Icons.tune_rounded, size: 17),
                      label: const Text('Metadata Massal'),
                      onPressed: () => showDeltaMetadataBulkModal(
                        context: context,
                        ref: ref,
                        examId: widget.examId,
                        onSuccess: _load,
                      ),
                    ),
                    const SizedBox(width: 6),
                    ActionChip(
                      avatar: const Icon(Icons.auto_awesome_rounded, size: 17),
                      label: const Text('AI Soal'),
                      onPressed: () => showDeltaAiGenerateModal(
                        context: context,
                        ref: ref,
                        examId: widget.examId,
                        onSuccess: _load,
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
              child: Column(
                children: [
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Cari pertanyaan, pembahasan, tag...',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: BkDatePickerField(
                          label: 'Tipe',
                          compact: true,
                          valueText: _tipeFilter.isEmpty ? 'Semua' : _tipeFilter,
                          onTap: () async {
                            final p = await showAuroraOptionPickerModal<String>(
                              context: context,
                              title: 'Filter Tipe Soal',
                              options: const [
                                AuroraPickerOption(value: '', label: 'Semua'),
                                AuroraPickerOption(
                                    value: 'multiple_choice', label: 'PG'),
                                AuroraPickerOption(
                                    value: 'multiple_answer',
                                    label: 'Jawaban Ganda'),
                                AuroraPickerOption(
                                    value: 'true_false', label: 'Benar/Salah'),
                                AuroraPickerOption(
                                    value: 'matching', label: 'Menjodohkan'),
                                AuroraPickerOption(
                                    value: 'short_answer',
                                    label: 'Isian Singkat'),
                                AuroraPickerOption(value: 'essay', label: 'Essay'),
                              ],
                              currentValue: _tipeFilter,
                            );
                            if (p != null) setState(() => _tipeFilter = p);
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: BkDatePickerField(
                          label: 'Level',
                          compact: true,
                          valueText:
                              _levelFilter.isEmpty ? 'Semua' : _levelFilter,
                          onTap: () async {
                            final p = await showAuroraOptionPickerModal<String>(
                              context: context,
                              title: 'Filter Level',
                              options: const [
                                AuroraPickerOption(value: '', label: 'Semua'),
                                AuroraPickerOption(value: 'C1', label: 'C1'),
                                AuroraPickerOption(value: 'C2', label: 'C2'),
                                AuroraPickerOption(value: 'C3', label: 'C3'),
                                AuroraPickerOption(value: 'C4', label: 'C4'),
                                AuroraPickerOption(value: 'C5', label: 'C5'),
                                AuroraPickerOption(value: 'C6', label: 'C6'),
                              ],
                              currentValue: _levelFilter,
                            );
                            if (p != null) setState(() => _levelFilter = p);
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: BkDatePickerField(
                          label: 'Status',
                          compact: true,
                          valueText:
                              _statusFilter.isEmpty ? 'Semua' : _statusFilter,
                          onTap: () async {
                            final p = await showAuroraOptionPickerModal<String>(
                              context: context,
                              title: 'Filter Status',
                              options: const [
                                AuroraPickerOption(value: '', label: 'Semua'),
                                AuroraPickerOption(
                                    value: 'active', label: 'Active'),
                                AuroraPickerOption(
                                    value: 'draft', label: 'Draft'),
                                AuroraPickerOption(
                                    value: 'revisi', label: 'Revisi'),
                                AuroraPickerOption(
                                    value: 'arsip', label: 'Arsip'),
                              ],
                              currentValue: _statusFilter,
                            );
                            if (p != null) setState(() => _statusFilter = p);
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? EmptyModernState(
                          icon: Icons.error_outline_rounded,
                          title: 'Gagal memuat soal',
                          subtitle: _error!,
                        )
                      : list.isEmpty
                          ? const EmptyModernState(
                              icon: Icons.quiz_outlined,
                              title: 'Belum ada butir soal',
                              subtitle:
                                  'Tambahkan soal baru atau import dari Word/GIFT.',
                            )
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.separated(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 6, 16, 88),
                                itemCount: list.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (_, i) {
                                  final q = list[i];
                                  final qid = safeJsonInt(q['id']);
                                  final lvl = safeJsonInt(q['level']);
                                  final status =
                                      (q['status_soal'] ?? 'active').toString();
                                  final hasPembahasan =
                                      (q['pembahasan'] ?? '')
                                          .toString()
                                          .trim()
                                          .isNotEmpty;
                                  final plain = (q['pertanyaan'] ?? '')
                                      .toString()
                                      .replaceAll(RegExp(r'<[^>]*>'), ' ')
                                      .replaceAll(RegExp(r'\s+'), ' ')
                                      .trim();
                                  final ab = safeJsonMap(_analisisMap['$qid']);
                                  final tk = (ab['tingkat_kesukaran_label'] ??
                                          ab['kesukaran'] ??
                                          '')
                                      .toString();

                                  return ModernCard(
                                    onTap: _multiSelect
                                        ? () => setState(() {
                                              if (_selectedIds.contains(qid)) {
                                                _selectedIds.remove(qid);
                                              } else {
                                                _selectedIds.add(qid);
                                              }
                                            })
                                        : () => Navigator.of(context)
                                            .push(
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    DeltaQuestionDetailScreen(
                                                  question: q,
                                                  examId: widget.examId,
                                                  subjectId: subjectId,
                                                  canEdit: _canEdit &&
                                                      q['can_edit'] != false,
                                                  usageItems: widget.usageItems,
                                                  questionsList: list,
                                                  initialIndex: i,
                                                ),
                                              ),
                                            )
                                            .then((changed) {
                                              if (changed == true) _load();
                                            }),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            if (_multiSelect)
                                              Checkbox(
                                                value:
                                                    _selectedIds.contains(qid),
                                                onChanged: (v) => setState(() {
                                                  if (v == true) {
                                                    _selectedIds.add(qid);
                                                  } else {
                                                    _selectedIds.remove(qid);
                                                  }
                                                }),
                                              ),
                                            CircleAvatar(
                                              radius: 13,
                                              backgroundColor: AppTheme.indigo,
                                              child: Text(
                                                '${i + 1}',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            _MiniTag(
                                              (q['tipe'] ?? '-').toString(),
                                              AppTheme.indigo,
                                            ),
                                            if (lvl >= 1 && lvl <= 6) ...[
                                              const SizedBox(width: 4),
                                              _MiniTag('C$lvl', AppTheme.primary),
                                            ],
                                            const SizedBox(width: 4),
                                            _MiniTag(
                                              status,
                                              status == 'active'
                                                  ? AppTheme.emerald
                                                  : AppTheme.accentAmber,
                                            ),
                                            const Spacer(),
                                            if (hasPembahasan)
                                              const Icon(
                                                Icons.lightbulb_rounded,
                                                size: 16,
                                                color: AppTheme.accentAmber,
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          plain.isEmpty ? 'Soal #$qid' : plain,
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontSize: 13,
                                              color: AppTheme.ink),
                                        ),
                                        if (tk.isNotEmpty ||
                                            (q['tag_kelompok'] ?? '')
                                                .toString()
                                                .isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          Text(
                                            [
                                              if ((q['tag_kelompok'] ?? '')
                                                  .toString()
                                                  .isNotEmpty)
                                                'Tag: ${q['tag_kelompok']}',
                                              if (tk.isNotEmpty) 'Kesukaran: $tk',
                                            ].join(' • '),
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: AppTheme.muted,
                                            ),
                                          ),
                                        ],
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

class _MiniTag extends StatelessWidget {
  const _MiniTag(this.label, this.color);
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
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

// ==================== PREVIEW SOAL + EDIT / PERINGATAN UJIAN / KOREKSI ====================

class DeltaQuestionDetailScreen extends ConsumerStatefulWidget {
  const DeltaQuestionDetailScreen({
    super.key,
    required this.question,
    required this.examId,
    required this.subjectId,
    required this.canEdit,
    this.usageItems = const [],
    this.questionsList = const [],
    this.initialIndex = 0,
  });

  final Map<String, dynamic> question;
  final int examId;
  final int subjectId;
  final bool canEdit;
  final List<Map<String, dynamic>> usageItems;
  final List<Map<String, dynamic>> questionsList;
  final int initialIndex;

  @override
  ConsumerState<DeltaQuestionDetailScreen> createState() =>
      _DeltaQuestionDetailScreenState();
}

class _DeltaQuestionDetailScreenState
    extends ConsumerState<DeltaQuestionDetailScreen> {
  final _scrollCtrl = ScrollController();
  late Map<String, dynamic> _q;
  late int _currentIndex;
  Map<String, dynamic> _analisis = const {};
  List<Map<String, dynamic>> _koreksiList = [];
  bool _generating = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _q = widget.question;
    _loadExtras();
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _goToPage(int index) {
    if (index < 0 || index >= widget.questionsList.length) return;
    setState(() {
      _currentIndex = index;
      _q = widget.questionsList[index];
      _analisis = const {};
      _koreksiList = [];
    });
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.jumpTo(0);
    }
    _loadExtras();
  }

  bool get _effectiveCanEdit {
    if (!widget.canEdit) return false;
    return _q['can_edit'] != false;
  }

  Future<void> _loadExtras() async {
    final qid = safeJsonInt(_q['id']);
    final repo = ref.read(deltaRepositoryProvider);
    try {
      final fresh = await repo.fetchQuestionDetail(qid);
      final an = await repo.fetchQuestionAnalisis(qid);
      final kor = await repo.fetchQuestionKoreksi(qid);
      if (mounted) {
        setState(() {
          if (fresh.isNotEmpty) _q = fresh;
          _analisis = an;
          _koreksiList = kor;
        });
      }
    } catch (_) {}
  }

  bool get _hasBeenUsedInExam {
    if (widget.usageItems.isNotEmpty) return true;
    final n = safeJsonInt(_analisis['total_responden'] ?? _analisis['n']);
    return n > 0;
  }

  Future<void> _handleEditPressed() async {
    if (_hasBeenUsedInExam) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppTheme.accentAmber),
              SizedBox(width: 8),
              Expanded(child: Text('Peringatan Edit Soal')),
            ],
          ),
          content: const Text(
            'Soal ini sudah pernah digunakan dalam sesi ujian/asesmen. Mengedit soal dapat memengaruhi data hasil atau rekap ujian. Apakah Anda yakin akan melakukan edit?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Ya, Lanjutkan Edit'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DeltaQuestionEditorScreen(
          examId: widget.examId,
          subjectId: widget.subjectId,
          existingQuestion: _q,
        ),
      ),
    );
    if (saved == true) {
      _dirty = true;
      await _loadExtras();
    }
  }

  Future<void> _openKoreksiModal() async {
    final catatanCtrl = TextEditingController();
    bool saving = false;
    await showBkFormModal<void>(
      context: context,
      title: 'Kirim Catatan Koreksi',
      subtitle:
          'Catatan akan dikirim kepada pembuat soal (${_q['created_by_name'] ?? '-'})',
      child: StatefulBuilder(
        builder: (ctx, setModal) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: catatanCtrl,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Catatan Koreksi *',
                hintText:
                    'Contoh: Kunci jawaban kurang tepat, seharusnya B karena...',
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: saving
                  ? null
                  : () async {
                      if (catatanCtrl.text.trim().isEmpty) return;
                      setModal(() => saving = true);
                      try {
                        final list = await ref
                            .read(deltaRepositoryProvider)
                            .submitQuestionKoreksi(
                              safeJsonInt(_q['id']),
                              catatan: catatanCtrl.text.trim(),
                              examId: widget.examId,
                            );
                        if (mounted) setState(() => _koreksiList = list);
                        if (ctx.mounted) {
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content:
                                  Text('Catatan koreksi berhasil dikirim.'),
                            ),
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          setModal(() => saving = false);
                          ScaffoldMessenger.of(ctx)
                              .showSnackBar(SnackBar(content: Text('$e')));
                        }
                      }
                    },
              icon: const Icon(Icons.send_rounded),
              label: Text(saving ? 'Mengirim...' : 'Kirim Koreksi'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _generatePembahasan() async {
    setState(() => _generating = true);
    try {
      final repo = ref.read(deltaRepositoryProvider);
      final res = await repo.generatePembahasan(safeJsonInt(_q['id']));
      final pb = (res['pembahasan'] ?? '').toString();
      if (pb.isNotEmpty) {
        await repo.updateQuestion(safeJsonInt(_q['id']), {'pembahasan': pb});
        _dirty = true;
        await _loadExtras();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal generate: $e')));
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  String _preserveNewlines(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final hasBlock = RegExp(
      r'<\s*(p|div|table|ul|ol|li|br|h[1-6]|blockquote|pre)\b',
      caseSensitive: false,
    ).hasMatch(trimmed);
    if (!hasBlock && trimmed.contains('\n')) {
      return trimmed.replaceAll('\r\n', '\n').replaceAll('\n', '<br>');
    }
    return trimmed;
  }

  String _buildCombinedQuestionHtml(
    List<Map<String, dynamic>> options,
    String pembahasan,
  ) {
    final buf = StringBuffer();
    buf.write('<div style="margin-bottom:14px;">');
    buf.write('<div style="font-weight:800;font-size:14px;color:#0f172a;margin-bottom:8px;">Pertanyaan</div>');
    final gambar = (_q['gambar'] ?? '').toString().trim();
    final pertanyaan = (_q['pertanyaan'] ?? '-').toString();
    if (gambar.isNotEmpty && !pertanyaan.contains(gambar)) {
      buf.write('<p><img src="$gambar" alt="gambar soal" /></p>');
    }
    buf.write('<div>${_preserveNewlines(pertanyaan)}</div>');
    buf.write('</div>');

    if (options.isNotEmpty) {
      buf.write('<div style="border-top:1px solid #e2e8f0;padding-top:12px;margin-bottom:14px;">');
      buf.write('<div style="font-weight:800;font-size:14px;color:#0f172a;margin-bottom:8px;">Opsi &amp; Kunci Jawaban</div>');
      for (var i = 0; i < options.length; i++) {
        final o = options[i];
        final correct = o['is_correct'] == true || o['is_correct'] == 1;
        final huruf = String.fromCharCode(65 + (i % 26));
        final teks = _preserveNewlines((o['teks_opsi'] ?? '').toString());
        final pasangan = (o['teks_pasangan'] ?? '').toString().trim();
        final bg = correct ? '#ecfdf5' : '#f8fafc';
        final border = correct ? '#059669' : '#e2e8f0';
        final badgeBg = correct ? '#059669' : '#64748b';
        buf.write(
          '<div style="display:flex;align-items:flex-start;gap:10px;padding:9px 10px;margin-bottom:7px;border-radius:10px;background:$bg;border:1px solid $border;">'
          '<span style="min-width:24px;height:24px;border-radius:999px;background:$badgeBg;color:#fff;font-size:11px;font-weight:800;display:inline-flex;align-items:center;justify-content:center;">$huruf</span>'
          '<div style="flex:1;min-width:0;">$teks'
          '${pasangan.isNotEmpty ? '<div style="font-size:12px;color:#4338ca;font-weight:600;margin-top:4px;">Pasangan: $pasangan</div>' : ''}'
          '</div>'
          '${correct ? '<span style="color:#059669;font-weight:800;font-size:15px;">✓</span>' : ''}'
          '</div>',
        );
      }
      buf.write('</div>');
    }

    buf.write('<div style="border-top:1px solid #e2e8f0;padding-top:12px;">');
    buf.write('<div style="font-weight:800;font-size:14px;color:#0f172a;margin-bottom:8px;">Pembahasan</div>');
    if (pembahasan.trim().isEmpty) {
      buf.write('<div style="color:#64748b;">Belum ada pembahasan.</div>');
    } else {
      buf.write('<div>${_preserveNewlines(pembahasan)}</div>');
    }
    buf.write('</div>');
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final qid = safeJsonInt(_q['id']);
    final options = safeJsonMapList(_q['options']);
    final pembahasan = (_q['pembahasan'] ?? '').toString();
    final lvl = safeJsonInt(_q['level']);
    final repr = _q['representasi'];
    final reprText = repr is List
        ? repr.map((e) => e.toString()).join(', ')
        : (repr ?? '-').toString();
    final canEditThis = _effectiveCanEdit;
    final hasPagination = widget.questionsList.length > 1;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_dirty);
      },
      child: Scaffold(
        appBar: AuroraGlassAppBar(
          title: 'Preview Soal #$qid',
          subtitle: '${_q['tipe'] ?? '-'} • Bobot ${_q['bobot'] ?? 1}',
          gradient: AppTheme.deltaGradient,
          actions: [
            if (canEditThis) ...[
              IconButton(
                tooltip: 'Edit Soal',
                icon: const Icon(Icons.edit_rounded),
                onPressed: _handleEditPressed,
              ),
              IconButton(
                tooltip: 'Duplikat Soal',
                icon: const Icon(Icons.copy_rounded),
                onPressed: () async {
                  await ref
                      .read(deltaRepositoryProvider)
                      .duplicateQuestion(qid);
                  _dirty = true;
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Soal berhasil diduplikat.')),
                    );
                  }
                },
              ),
              IconButton(
                tooltip: 'Hapus Soal',
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () async {
                  await ref
                      .read(deltaRepositoryProvider)
                      .deleteQuestion(qid, examId: widget.examId);
                  if (context.mounted) Navigator.of(context).pop(true);
                },
              ),
            ] else
              TextButton.icon(
                onPressed: _openKoreksiModal,
                icon: const Icon(Icons.rate_review_rounded,
                    color: Colors.white, size: 18),
                label: const Text('Koreksi',
                    style: TextStyle(color: Colors.white, fontSize: 12)),
              ),
          ],
        ),
        bottomNavigationBar: !hasPagination
            ? null
            : SafeArea(
                top: false,
                child: Container(
                  height: 62,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: AppTheme.cardBorder)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _currentIndex > 0
                            ? () => _goToPage(_currentIndex - 1)
                            : null,
                        icon: const Icon(Icons.chevron_left_rounded, size: 18),
                        label: const Text('Sebelumnya'),
                      ),
                      Expanded(
                        child: Center(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () async {
                              final picked =
                                  await showAuroraOptionPickerModal<int>(
                                context: context,
                                title: 'Lompat ke Soal',
                                options: List.generate(
                                  widget.questionsList.length,
                                  (idx) => AuroraPickerOption<int>(
                                    value: idx,
                                    label:
                                        'Soal ${idx + 1} (#${safeJsonInt(widget.questionsList[idx]['id'])})',
                                  ),
                                ),
                                currentValue: _currentIndex,
                              );
                              if (picked != null) _goToPage(picked);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppTheme.indigo.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${_currentIndex + 1} / ${widget.questionsList.length}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                  color: AppTheme.indigo,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed:
                            _currentIndex < widget.questionsList.length - 1
                                ? () => _goToPage(_currentIndex + 1)
                                : null,
                        icon: const Text('Berikutnya'),
                        label:
                            const Icon(Icons.chevron_right_rounded, size: 18),
                      ),
                    ],
                  ),
                ),
              ),
        body: ResponsiveBodyFrame(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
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
              key: ValueKey<int>(_currentIndex),
              controller: _scrollCtrl,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              if (_hasBeenUsedInExam)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.accentAmber.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: AppTheme.accentAmber.withValues(alpha: 0.45)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline_rounded,
                            color: AppTheme.accentAmber, size: 20),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Soal ini sudah pernah digunakan pada sesi ujian/asesmen.',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ModernCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    IgnorePointer(
                      child: QuestionHtmlView(
                        htmlContent:
                            _buildCombinedQuestionHtml(options, pembahasan),
                        minHeight: 160,
                      ),
                    ),
                    if (canEditThis) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: _generating ? null : _generatePembahasan,
                          icon: const Icon(Icons.auto_awesome_rounded,
                              size: 16),
                          label: Text(_generating
                              ? 'Membuat Pembahasan...'
                              : 'Generate Pembahasan AI'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ModernCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Metadata Soal & Analisis Butir',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    const SizedBox(height: 10),
                    _MetaRow('Level Kognitif',
                        lvl >= 1 && lvl <= 6 ? 'C$lvl' : '-'),
                    _MetaRow('Fase', (_q['fase'] ?? '-').toString()),
                    _MetaRow('Elemen', (_q['elemen'] ?? '-').toString()),
                    _MetaRow(
                        'Stimulus', (_q['stimulus_type'] ?? '-').toString()),
                    _MetaRow('Representasi', reprText),
                    _MetaRow('Konteks', (_q['konteks'] ?? '-').toString()),
                    _MetaRow(
                        'Tag Kelompok', (_q['tag_kelompok'] ?? '-').toString()),
                    _MetaRow('Status Soal',
                        (_q['status_soal'] ?? 'active').toString()),
                    _MetaRow('Pembuat',
                        (_q['created_by_name'] ?? '-').toString()),
                    if ((_q['updated_by_name'] ?? '').toString().isNotEmpty)
                      _MetaRow('Penyunting', _q['updated_by_name'].toString()),
                    if (_analisis.isNotEmpty) ...[
                      const Divider(height: 16),
                      _MetaRow(
                          'Tingkat Kesukaran',
                          (_analisis['tingkat_kesukaran_label'] ??
                                  _analisis['kesukaran'] ??
                                  '-')
                              .toString()),
                      _MetaRow(
                          'Daya Pembeda',
                          (_analisis['daya_pembeda_label'] ??
                                  _analisis['daya_pembeda'] ??
                                  '-')
                              .toString()),
                      _MetaRow(
                          'Jumlah Dijawab',
                          (_analisis['total_responden'] ??
                                  _analisis['n'] ??
                                  '-')
                              .toString()),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ModernCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Catatan Koreksi (${_koreksiList.length})',
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                        if (!canEditThis)
                          FilledButton.tonalIcon(
                            onPressed: _openKoreksiModal,
                            icon: const Icon(Icons.rate_review_rounded,
                                size: 16),
                            label: const Text('Beri Koreksi'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_koreksiList.isEmpty)
                      const Text(
                        'Belum ada catatan koreksi untuk soal ini.',
                        style: TextStyle(fontSize: 12.5, color: AppTheme.muted),
                      )
                    else
                      ..._koreksiList.map((k) {
                        final resolved = k['status'] == 'resolved';
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.cardBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      (k['pengkoreksi_nama'] ?? 'Guru')
                                          .toString(),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5),
                                    ),
                                  ),
                                  _MiniTag(
                                    resolved ? 'Selesai' : 'Terbuka',
                                    resolved
                                        ? AppTheme.emerald
                                        : AppTheme.accentAmber,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text((k['catatan'] ?? '-').toString(),
                                  style: const TextStyle(fontSize: 12.5)),
                              if (canEditThis && !resolved)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: () async {
                                      await ref
                                          .read(deltaRepositoryProvider)
                                          .resolveQuestionKoreksi(
                                              safeJsonInt(k['id']));
                                      _loadExtras();
                                    },
                                    child: const Text('Tandai Selesai'),
                                  ),
                                ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (canEditThis)
                FilledButton.icon(
                  onPressed: _handleEditPressed,
                  icon: const Icon(Icons.edit_rounded),
                  label: const Text('Edit Soal Ini'),
                )
              else
                FilledButton.icon(
                  onPressed: _openKoreksiModal,
                  icon: const Icon(Icons.rate_review_rounded),
                  label: const Text('Beri Catatan Koreksi untuk Pembuat'),
                ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final clean = value.trim().isEmpty ? '-' : value;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12.5, color: AppTheme.muted),
            ),
          ),
          Expanded(
            child: Text(
              clean,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
