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

// ==================== DAFTAR KATEGORI BANK SOAL ====================

class DeltaBankSoalScreen extends ConsumerStatefulWidget {
  const DeltaBankSoalScreen({super.key});

  @override
  ConsumerState<DeltaBankSoalScreen> createState() =>
      _DeltaBankSoalScreenState();
}

class _DeltaBankSoalScreenState extends ConsumerState<DeltaBankSoalScreen> {
  final _searchCtrl = TextEditingController();
  int? _subjectId;
  String _creatorFilter = 'all';
  List<Map<String, dynamic>> _exams = [];
  List<Map<String, dynamic>> _subjects = [];
  Map<String, dynamic> _usage = const {};
  String _teacherNip = '';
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
      final res = await repo.fetchBankSoal(
        subjectId: _subjectId,
        creator: _creatorFilter == 'mine' && _teacherNip.isNotEmpty
            ? _teacherNip
            : null,
      );
      Map<String, dynamic> usageMap = const {};
      try {
        usageMap = await repo.fetchBankSoalUsage();
      } catch (_) {}

      final defaults = safeJsonMap(res['defaults']);
      if (mounted) {
        setState(() {
          _exams = safeJsonMapList(res['exams'] ?? res['data']);
          _subjects = safeJsonMapList(res['subjects']);
          _usage = usageMap;
          _teacherNip = (defaults['teacherNip'] ?? '').toString();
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

  List<Map<String, dynamic>> get _filteredExams {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _exams.where((e) {
      if (_creatorFilter == 'mine' && _teacherNip.isNotEmpty) {
        final nip = (e['created_by_nip'] ?? '').toString();
        if (nip != _teacherNip) return false;
      }
      if (q.isEmpty) return true;
      final hay =
          '${e['kategori'] ?? ''} ${e['topik'] ?? ''} ${e['subject_name'] ?? ''} ${e['created_by_name'] ?? ''}'
              .toLowerCase();
      return hay.contains(q);
    }).toList();
  }

  Future<void> _openCategoryModal({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final katCtrl = TextEditingController(
        text: (existing?['kategori'] ?? '').toString());
    final topikCtrl =
        TextEditingController(text: (existing?['topik'] ?? '').toString());
    final deskCtrl = TextEditingController(
        text: (existing?['deskripsi'] ?? '').toString());
    int? pickedSubjId = existing != null
        ? safeJsonInt(existing['subject_id'])
        : (_subjectId ??
            (_subjects.isNotEmpty
                ? safeJsonInt(_subjects.first['id'])
                : null));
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
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final exams = _filteredExams;
    final subjLabel = _subjectId == null
        ? 'Semua Mapel'
        : (_subjects.firstWhere(
                (s) => safeJsonInt(s['id']) == _subjectId,
                orElse: () => const {})['nama'] ??
            'Mapel')
            .toString();

    return Scaffold(
      appBar: const AuroraGlassAppBar(
        title: 'Bank Soal DELTA',
        subtitle: 'Kategori, butir soal, pembahasan & metadata',
        gradient: AppTheme.deltaGradient,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCategoryModal(),
        backgroundColor: AppTheme.indigo,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Kategori Baru'),
      ),
      body: ResponsiveBodyFrame(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: BkDatePickerField(
                          label: 'Mata Pelajaran',
                          compact: true,
                          valueText: subjLabel,
                          onTap: () async {
                            final p = await showAuroraOptionPickerModal<int>(
                              context: context,
                              title: 'Filter Mata Pelajaran',
                              options: [
                                const AuroraPickerOption<int>(
                                    value: -1, label: 'Semua Mata Pelajaran'),
                                ..._subjects.map((s) => AuroraPickerOption<int>(
                                      value: safeJsonInt(s['id']),
                                      label: (s['nama'] ?? '-').toString(),
                                    )),
                              ],
                              currentValue: _subjectId ?? -1,
                            );
                            if (p != null) {
                              setState(() => _subjectId = p == -1 ? null : p);
                              _load();
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 132,
                        child: BkDatePickerField(
                          label: 'Pembuat',
                          compact: true,
                          valueText:
                              _creatorFilter == 'mine' ? 'Milik Saya' : 'Semua',
                          onTap: () async {
                            final p = await showAuroraOptionPickerModal<String>(
                              context: context,
                              title: 'Filter Pembuat',
                              options: const [
                                AuroraPickerOption(
                                    value: 'all', label: 'Semua Guru'),
                                AuroraPickerOption(
                                    value: 'mine', label: 'Milik Saya'),
                              ],
                              currentValue: _creatorFilter,
                            );
                            if (p != null) {
                              setState(() => _creatorFilter = p);
                              _load();
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Cari kategori, topik, atau pembuat...',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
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
                          title: 'Gagal memuat Bank Soal',
                          subtitle: _error!,
                          action: FilledButton(
                            onPressed: _load,
                            child: const Text('Coba Lagi'),
                          ),
                        )
                      : exams.isEmpty
                          ? const EmptyModernState(
                              icon: Icons.library_books_outlined,
                              title: 'Belum ada kategori Bank Soal',
                              subtitle:
                                  'Ketuk + untuk membuat kategori atau ubah filter.',
                            )
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.separated(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 6, 16, 84),
                                itemCount: exams.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (_, i) {
                                  final e = exams[i];
                                  final id = safeJsonInt(e['id']);
                                  final qCount = safeJsonInt(
                                      e['question_count'] ??
                                          e['questions_count']);
                                  final subj = (e['subject_name'] ??
                                          safeJsonMap(e['subject'])['nama'] ??
                                          '-')
                                      .toString();
                                  final topik = (e['topik'] ?? '').toString();
                                  final creator =
                                      (e['created_by_name'] ?? '-').toString();
                                  final used = _usage['$id'] != null;

                                  return ModernCard(
                                    onTap: () => Navigator.of(context)
                                        .push(
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                DeltaBankSoalDetailScreen(
                                              examId: id,
                                              examSummary: e,
                                            ),
                                          ),
                                        )
                                        .then((_) => _load()),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 3),
                                              decoration: BoxDecoration(
                                                color: AppTheme.indigo
                                                    .withValues(alpha: 0.12),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                subj,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppTheme.indigo,
                                                ),
                                              ),
                                            ),
                                            if (topik.isNotEmpty) ...[
                                              const SizedBox(width: 6),
                                              Flexible(
                                                child: Text(
                                                  topik,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                      fontSize: 11.5,
                                                      color: AppTheme.muted),
                                                ),
                                              ),
                                            ],
                                            const Spacer(),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 3),
                                              decoration: BoxDecoration(
                                                color: AppTheme.primary
                                                    .withValues(alpha: 0.10),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                '$qCount soal',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppTheme.primaryDark,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          (e['kategori'] ?? '-').toString(),
                                          style: const TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w800,
                                            color: AppTheme.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                'Pembuat: $creator${used ? ' • Dipakai di Ujian' : ''}',
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  color: AppTheme.muted,
                                                ),
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(
                                                  Icons.edit_outlined,
                                                  size: 18),
                                              onPressed: () =>
                                                  _openCategoryModal(
                                                      existing: e),
                                            ),
                                            IconButton(
                                              icon: const Icon(
                                                  Icons.delete_outline_rounded,
                                                  size: 18,
                                                  color: Color(0xFFDC2626)),
                                              onPressed: () async {
                                                try {
                                                  await ref
                                                      .read(
                                                          deltaRepositoryProvider)
                                                      .deleteBankSoal(id);
                                                  _load();
                                                } catch (err) {
                                                  if (context.mounted) {
                                                    ScaffoldMessenger.of(
                                                            context)
                                                        .showSnackBar(SnackBar(
                                                            content:
                                                                Text('$err')));
                                                  }
                                                }
                                              },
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

// ==================== DETAIL KATEGORI (DAFTAR SOAL) ====================

class DeltaBankSoalDetailScreen extends ConsumerStatefulWidget {
  const DeltaBankSoalDetailScreen({
    super.key,
    required this.examId,
    required this.examSummary,
  });

  final int examId;
  final Map<String, dynamic> examSummary;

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

// ==================== DETAIL SOAL LENGKAP + PEMBAHASAN + METADATA ====================

class DeltaQuestionDetailScreen extends ConsumerStatefulWidget {
  const DeltaQuestionDetailScreen({
    super.key,
    required this.question,
    required this.examId,
    required this.subjectId,
    required this.canEdit,
  });

  final Map<String, dynamic> question;
  final int examId;
  final int subjectId;
  final bool canEdit;

  @override
  ConsumerState<DeltaQuestionDetailScreen> createState() =>
      _DeltaQuestionDetailScreenState();
}

class _DeltaQuestionDetailScreenState
    extends ConsumerState<DeltaQuestionDetailScreen> {
  late Map<String, dynamic> _q;
  Map<String, dynamic> _analisis = const {};
  bool _generating = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _q = widget.question;
    _loadExtras();
  }

  Future<void> _loadExtras() async {
    final qid = safeJsonInt(_q['id']);
    final repo = ref.read(deltaRepositoryProvider);
    try {
      final fresh = await repo.fetchQuestionDetail(qid);
      final an = await repo.fetchQuestionAnalisis(qid);
      if (mounted) {
        setState(() {
          if (fresh.isNotEmpty) _q = fresh;
          _analisis = an;
        });
      }
    } catch (_) {}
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

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_dirty);
      },
      child: Scaffold(
        appBar: AuroraGlassAppBar(
          title: 'Detail Soal #$qid',
          subtitle: '${_q['tipe'] ?? '-'} • Bobot ${_q['bobot'] ?? 1}',
          gradient: AppTheme.deltaGradient,
          actions: [
            if (widget.canEdit) ...[
              IconButton(
                tooltip: 'Edit Soal',
                icon: const Icon(Icons.edit_rounded),
                onPressed: () => Navigator.of(context)
                    .push(
                      MaterialPageRoute(
                        builder: (_) => DeltaQuestionEditorScreen(
                          examId: widget.examId,
                          subjectId: widget.subjectId,
                          existingQuestion: _q,
                        ),
                      ),
                    )
                    .then((saved) {
                      if (saved == true) {
                        _dirty = true;
                        _loadExtras();
                      }
                    }),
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
            ],
          ],
        ),
        body: ResponsiveBodyFrame(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              ModernCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Pertanyaan',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    QuestionHtmlView(
                      htmlContent: [
                        if ((_q['gambar'] ?? '').toString().trim().isNotEmpty &&
                            !(_q['pertanyaan'] ?? '')
                                .toString()
                                .contains(_q['gambar'].toString()))
                          '<p><img src="${_q['gambar']}" alt="gambar soal" /></p>',
                        (_q['pertanyaan'] ?? '-').toString(),
                      ].join('\n'),
                      minHeight: 80,
                    ),
                  ],
                ),
              ),
              if (options.isNotEmpty) ...[
                const SizedBox(height: 12),
                ModernCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Opsi & Kunci Jawaban',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                      const SizedBox(height: 8),
                      ...List.generate(options.length, (i) {
                        final o = options[i];
                        final correct =
                            o['is_correct'] == true || o['is_correct'] == 1;
                        final huruf = String.fromCharCode(65 + (i % 26));
                        final teks = (o['teks_opsi'] ?? '').toString();
                        final pasangan = (o['teks_pasangan'] ?? '').toString();
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: correct
                                ? AppTheme.emerald.withValues(alpha: 0.10)
                                : AppTheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: correct
                                  ? AppTheme.emerald
                                  : AppTheme.cardBorder,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 12,
                                backgroundColor: correct
                                    ? AppTheme.emerald
                                    : AppTheme.muted,
                                child: Text(
                                  huruf,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    QuestionHtmlView(
                                        htmlContent: teks, minHeight: 28),
                                    if (pasangan.isNotEmpty)
                                      Text(
                                        'Pasangan: $pasangan',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: AppTheme.indigo,
                                            fontWeight: FontWeight.w600),
                                      ),
                                  ],
                                ),
                              ),
                              if (correct)
                                const Icon(Icons.check_circle_rounded,
                                    color: AppTheme.emerald, size: 18),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              ModernCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Pembahasan',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                        if (widget.canEdit)
                          TextButton.icon(
                            onPressed:
                                _generating ? null : _generatePembahasan,
                            icon: const Icon(Icons.auto_awesome_rounded,
                                size: 16),
                            label: Text(
                                _generating ? 'Membuat...' : 'Generate AI'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    pembahasan.trim().isEmpty
                        ? const Text(
                            'Belum ada pembahasan.',
                            style: TextStyle(color: AppTheme.muted),
                          )
                        : QuestionHtmlView(
                            htmlContent: pembahasan, minHeight: 60),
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
            ],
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
