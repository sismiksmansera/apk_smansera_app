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
  String _modeMapel = 'campuran'; // 'khusus' or 'campuran'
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

  Future<void> _openCategoryPicker(
    BuildContext parentCtx,
    void Function(_QgCatDraft picked) onPicked,
    Set<int> alreadyPickedExamIds,
  ) async {
    final searchCtrl = TextEditingController();
    await showBkFormModal<void>(
      context: parentCtx,
      title: 'Pilih Kategori Bank Soal',
      subtitle: _modeMapel == 'khusus' && _subjectId != null
          ? 'Menampilkan kategori pada mapel terpilih'
          : 'Menampilkan seluruh kategori mapel',
      child: StatefulBuilder(
        builder: (ctx, setModal) {
          final q = searchCtrl.text.trim().toLowerCase();
          final avail = _exams.where((e) {
            if (_modeMapel == 'khusus' &&
                _subjectId != null &&
                safeJsonInt(e['subject_id']) != _subjectId) {
              return false;
            }
            final eid = safeJsonInt(e['id']);
            if (alreadyPickedExamIds.contains(eid)) return false;
            if (q.isEmpty) return true;
            final hay =
                '${e['kategori'] ?? ''} ${e['topik'] ?? ''} ${e['subject_name'] ?? safeJsonMap(e['subject'])['nama'] ?? ''}'
                    .toLowerCase();
            return hay.contains(q);
          }).toList()
            ..sort((a, b) => (a['kategori'] ?? '')
                .toString()
                .toLowerCase()
                .compareTo((b['kategori'] ?? '').toString().toLowerCase()));

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: searchCtrl,
                onChanged: (_) => setModal(() {}),
                decoration: const InputDecoration(
                  hintText: 'Cari nama kategori, topik, atau mapel...',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 10),
              if (avail.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'Tidak ada kategori soal tersedia.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.muted),
                  ),
                )
              else
                ...avail.take(40).map((e) {
                  final eid = safeJsonInt(e['id']);
                  final qCnt = safeJsonInt(e['questionsCount'] ??
                      e['questions_count'] ??
                      e['question_count']);
                  final subj = (e['subject_name'] ??
                          safeJsonMap(e['subject'])['nama'] ??
                          '-')
                      .toString();
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: ListTile(
                      dense: true,
                      title: Text(
                        (e['kategori'] ?? '-').toString(),
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                      subtitle: Text(
                        '$subj • $qCnt soal',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      trailing: const Icon(Icons.add_circle_rounded,
                          color: AppTheme.indigo),
                      onTap: () {
                        onPicked(_QgCatDraft(examId: eid));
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

  Future<void> _openGroupModal({int? editIndex}) async {
    final existing = editIndex != null ? _questionGroups[editIndex] : null;
    final nameCtrl = TextEditingController(
      text: existing?.name ?? 'Kelompok ${_questionGroups.length + 1}',
    );
    final Set<String> pickedRombels = {...?existing?.rombels};
    final List<_QgCatDraft> pickedCats = existing != null
        ? existing.categories
            .map((c) => _QgCatDraft(
                  examId: c.examId,
                  mode: c.mode,
                  jumlah: c.jumlah,
                ))
            .toList()
        : [];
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
      subtitle: 'Pilih kategori soal (Semua / Sebagian) & rombel peserta',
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
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Kelas $jenjang (${rList.length})',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 12),
                          ),
                          InkWell(
                            onTap: () {
                              setModal(() {
                                if (allPicked) {
                                  pickedRombels.removeAll(rList);
                                } else {
                                  pickedRombels.addAll(rList);
                                }
                              });
                            },
                            child: Text(
                              allPicked ? 'Batal semua' : 'Pilih semua',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.indigo,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: rList.map((r) {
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
                                      onPressed: () => setState(
                                          () => _questionGroups.removeAt(i)),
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
                                  children: g.rombels
                                      .map((r) => Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: AppTheme.secondary
                                                  .withValues(alpha: 0.10),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              r,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: AppTheme.secondary,
                                              ),
                                            ),
                                          ))
                                      .toList(),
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
