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
  String _modeMapel = 'semua'; // 'semua' or 'khusus'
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
  List<Map<String, dynamic>> _exams = [];
  List<Map<String, dynamic>> _allStudents = [];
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

      final activities = safeJsonMapList(cd['activities']);
      final subjects = safeJsonMapList(cd['subjects']);
      final exams = safeJsonMapList(cd['exams']);
      final students = safeJsonMapList(cd['students']);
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

        // Populate question groups from session detail if available
        final rawQgs = safeJsonMapList(s['questionGroups'] ?? s['qg']);
        if (rawQgs.isNotEmpty) {
          for (final g in rawQgs) {
            final cats = safeJsonMapList(g['categories']);
            _questionGroups.add(_QgDraft(
              name: (g['name'] ?? 'Kelompok Soal').toString(),
              rombels: safeJsonStringList(g['rombels']),
              categories: cats
                  .map((c) => _QgCatDraft(
                        examId: safeJsonInt(c['exam_id'] ?? c['examId']),
                        mode: (c['display_mode'] ?? c['mode'] ?? 'semua')
                            .toString(),
                        jumlah: c['jumlah_soal'] != null
                            ? safeJsonInt(c['jumlah_soal'])
                            : null,
                      ))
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
          final sid = safeJsonInt(st['student_id'] ?? st['id']);
          if (sid > 0) _selectedStudents.add(sid);
        }
      }

      if (mounted) {
        setState(() {
          _activities = activities;
          _subjects = subjects;
          _exams = exams;
          _allStudents = students;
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

  Future<void> _openGroupModal({int? editIndex}) async {
    final existing = editIndex != null ? _questionGroups[editIndex] : null;
    final nameCtrl = TextEditingController(
      text: existing?.name ?? 'Kelompok ${_questionGroups.length + 1}',
    );
    final Set<String> pickedRombels = {...?existing?.rombels};
    final List<_QgCatDraft> pickedCats = existing != null
        ? existing.categories
            .map((c) => _QgCatDraft(
                examId: c.examId, mode: c.mode, jumlah: c.jumlah))
            .toList()
        : [];
    bool showAllRombels = false;
    final searchExamCtrl = TextEditingController();

    await showBkFormModal<void>(
      context: context,
      title: existing != null
          ? 'Edit Kelompok Soal'
          : 'Tambah Kelompok Soal & Rombel',
      child: StatefulBuilder(
        builder: (ctx, setModal) {
          final rombelList = showAllRombels ? _allRombelNames : _rombelNames;
          final q = searchExamCtrl.text.trim().toLowerCase();
          final availExams = _exams.where((e) {
            if (_modeMapel == 'khusus' &&
                _subjectId != null &&
                safeJsonInt(e['subject_id']) != _subjectId) {
              return false;
            }
            if (q.isEmpty) return true;
            return '${e['kategori'] ?? ''} ${e['subject_name'] ?? ''}'
                .toLowerCase()
                .contains(q);
          }).toList();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: nameCtrl,
                decoration:
                    const InputDecoration(labelText: 'Nama Kelompok Soal *'),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Pilih Rombel (${pickedRombels.length})',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                  TextButton(
                    onPressed: () =>
                        setModal(() => showAllRombels = !showAllRombels),
                    child: Text(showAllRombels
                        ? 'Rombel Diampu'
                        : 'Semua Rombel (${_allRombelNames.length})'),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: rombelList.map((r) {
                  final sel = pickedRombels.contains(r);
                  return FilterChip(
                    selected: sel,
                    label: Text(r, style: const TextStyle(fontSize: 11.5)),
                    onSelected: (v) {
                      setModal(() {
                        if (v) {
                          pickedRombels.add(r);
                        } else {
                          pickedRombels.remove(r);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Text(
                'Pilih Kategori Bank Soal (${pickedCats.length})',
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: searchExamCtrl,
                onChanged: (_) => setModal(() {}),
                decoration: const InputDecoration(
                  hintText: 'Cari kategori bank soal...',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 6),
              ...availExams.take(25).map((e) {
                final eid = safeJsonInt(e['id']);
                final idx = pickedCats.indexWhere((c) => c.examId == eid);
                final sel = idx >= 0;
                return CheckboxListTile(
                  dense: true,
                  value: sel,
                  title: Text(
                    (e['kategori'] ?? '-').toString(),
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  subtitle: Text(
                    '${e['subject_name'] ?? '-'} • ${safeJsonInt(e['questionsCount'] ?? e['question_count'])} soal',
                    style: const TextStyle(fontSize: 11),
                  ),
                  onChanged: (v) {
                    setModal(() {
                      if (v == true && !sel) {
                        pickedCats.add(_QgCatDraft(examId: eid));
                      } else if (v != true && sel) {
                        pickedCats.removeAt(idx);
                      }
                    });
                  },
                );
              }),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () {
                  if (nameCtrl.text.trim().isEmpty ||
                      pickedRombels.isEmpty ||
                      pickedCats.isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                        content: Text(
                            'Isi nama kelompok, pilih minimal 1 rombel & 1 kategori soal.'),
                      ),
                    );
                    return;
                  }
                  setState(() {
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
                child: const Text('Simpan Kelompok'),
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
                'jumlah_soal': g.categories.map((c) => c.jumlah).toList(),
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
        ? 'Pilih Mapel'
        : (_subjects.firstWhere(
                (s) => safeJsonInt(s['id']) == _subjectId,
                orElse: () => const {})['nama'] ??
            'Pilih Mapel')
            .toString();

    final assignedRombels = _questionGroups.expand((g) => g.rombels).toSet();
    final eligibleStudents = _allStudents
        .where((st) => assignedRombels.contains((st['kelas'] ?? '').toString()))
        .toList();

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: _isEdit ? 'Edit Sesi Ujian' : 'Buat Sesi Ujian Baru',
        subtitle: 'Pengaturan jadwal, rombel, kelompok soal & aturan',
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
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    children: [
                      ModernCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text('Informasi Sesi Ujian',
                                style: TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 14)),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _namaCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Nama Sesi Ujian *',
                                hintText: 'Contoh: ASAS Ganjil Matematika XII',
                              ),
                            ),
                            const SizedBox(height: 10),
                            BkDatePickerField(
                              label: 'Mode Sesi',
                              compact: true,
                              valueText: _mode == 'digital'
                                  ? 'Digital (CBT)'
                                  : (_mode == 'paper'
                                      ? 'Kertas (QR/LJK)'
                                      : 'Kertas (Paket Soal)'),
                              onTap: () async {
                                final p =
                                    await showAuroraOptionPickerModal<String>(
                                  context: context,
                                  title: 'Pilih Mode Sesi',
                                  options: const [
                                    AuroraPickerOption(
                                        value: 'digital',
                                        label: 'Digital (CBT)'),
                                    AuroraPickerOption(
                                        value: 'paper',
                                        label: 'Kertas (QR/LJK)'),
                                    AuroraPickerOption(
                                        value: 'paper_paket',
                                        label: 'Kertas (Paket Soal)'),
                                  ],
                                  currentValue: _mode,
                                );
                                if (p != null) setState(() => _mode = p);
                              },
                            ),
                            if (_mode == 'paper_paket') ...[
                              const SizedBox(height: 10),
                              TextField(
                                controller: _paketCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                    labelText: 'Jumlah Paket Soal'),
                              ),
                            ],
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
                                    selected: _modeMapel == 'semua',
                                    label: const Text('Semua Mapel'),
                                    onSelected: (_) =>
                                        setState(() => _modeMapel = 'semua'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ChoiceChip(
                                    selected: _modeMapel == 'khusus',
                                    label: const Text('Mapel Tertentu'),
                                    onSelected: (_) =>
                                        setState(() => _modeMapel = 'khusus'),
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
                                onTap: () async {
                                  final p =
                                      await showAuroraOptionPickerModal<int>(
                                    context: context,
                                    title: 'Pilih Mata Pelajaran',
                                    options: _subjects
                                        .map((s) => AuroraPickerOption<int>(
                                              value: safeJsonInt(s['id']),
                                              label:
                                                  (s['nama'] ?? '-').toString(),
                                            ))
                                        .toList(),
                                    currentValue: _subjectId,
                                  );
                                  if (p != null) setState(() => _subjectId = p);
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      ModernCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text('Jadwal & Durasi',
                                style: TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 14)),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _durasiCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                  labelText: 'Durasi Ujian (menit) *'),
                            ),
                            const SizedBox(height: 10),
                            BkDatePickerField(
                              label: 'Waktu Mulai',
                              compact: true,
                              valueText: _fmtDisplay(_waktuMulai),
                              onTap: () => _pickDateTime(isStart: true),
                            ),
                            const SizedBox(height: 10),
                            BkDatePickerField(
                              label: 'Waktu Selesai',
                              compact: true,
                              valueText: _fmtDisplay(_waktuSelesai),
                              onTap: () => _pickDateTime(isStart: false),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      ModernCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Kelompok Soal & Rombel (${_questionGroups.length})',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14),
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
                              const Text(
                                'Belum ada kelompok soal & rombel.',
                                style: TextStyle(
                                    fontSize: 12.5, color: AppTheme.muted),
                              )
                            else
                              ...List.generate(_questionGroups.length, (i) {
                                final g = _questionGroups[i];
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: AppTheme.surface,
                                    borderRadius: BorderRadius.circular(12),
                                    border:
                                        Border.all(color: AppTheme.cardBorder),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(g.name,
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 13)),
                                            Text(
                                              'Rombel: ${g.rombels.join(', ')}',
                                              style: const TextStyle(
                                                  fontSize: 11.5,
                                                  color: AppTheme.muted),
                                            ),
                                            Text(
                                              '${g.categories.length} kategori bank soal',
                                              style: const TextStyle(
                                                  fontSize: 11.5,
                                                  color: AppTheme.indigo),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.edit_outlined,
                                            size: 18),
                                        onPressed: () =>
                                            _openGroupModal(editIndex: i),
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: Color(0xFFDC2626)),
                                        onPressed: () => setState(
                                            () => _questionGroups.removeAt(i)),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            if (eligibleStudents.isNotEmpty) ...[
                              const Divider(height: 16),
                              Text(
                                'Peserta Khusus (${_selectedStudents.isEmpty ? 'Semua ${eligibleStudents.length} siswa rombel' : '${_selectedStudents.length} siswa dipilih'})',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 12.5),
                              ),
                              const SizedBox(height: 4),
                              TextButton.icon(
                                onPressed: () async {
                                  await showBkFormModal<void>(
                                    context: context,
                                    title: 'Pilih Peserta Khusus (Opsional)',
                                    subtitle:
                                        'Kosongkan jika seluruh siswa di rombel terpilih ikut ujian',
                                    child: StatefulBuilder(
                                      builder: (ctx, setModal) => Column(
                                        children: [
                                          if (_selectedStudents.isNotEmpty)
                                            Align(
                                              alignment: Alignment.centerRight,
                                              child: TextButton(
                                                onPressed: () {
                                                  setModal(() =>
                                                      _selectedStudents.clear());
                                                  setState(() {});
                                                },
                                                child:
                                                    const Text('Reset Semua'),
                                              ),
                                            ),
                                          ...eligibleStudents
                                              .take(120)
                                              .map((st) {
                                            final sid = safeJsonInt(st['id']);
                                            return CheckboxListTile(
                                              dense: true,
                                              value: _selectedStudents
                                                  .contains(sid),
                                              title: Text(
                                                  (st['nama'] ?? '-')
                                                      .toString(),
                                                  style: const TextStyle(
                                                      fontSize: 12.5)),
                                              subtitle: Text(
                                                  '${st['kelas'] ?? '-'} • ${st['nisn'] ?? '-'}',
                                                  style: const TextStyle(
                                                      fontSize: 11)),
                                              onChanged: (v) {
                                                setModal(() {
                                                  if (v == true) {
                                                    _selectedStudents.add(sid);
                                                  } else {
                                                    _selectedStudents
                                                        .remove(sid);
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
                                icon: const Icon(Icons.people_alt_outlined,
                                    size: 17),
                                label: const Text('Atur Daftar Peserta'),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (_mode == 'digital') ...[
                        const SizedBox(height: 12),
                        ModernCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text('Pengaturan Ujian Digital',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14)),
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
                                title: const Text('Kirim Nilai Otomatis ke SISMIK',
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
                                      valueText: _maxLoginAttempts == 'unlimited'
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
                                          setState(() => _maxLoginAttempts = p);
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
                                                value: '0', label: '0x (Tidak Ada)'),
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
  final String mode;
  final int? jumlah;
}
