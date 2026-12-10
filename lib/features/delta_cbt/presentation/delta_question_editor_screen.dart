import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../sismik/data/sismik_repository.dart';
import '../../sismik/presentation/guru_bk_widgets.dart';
import '../data/delta_repository.dart';
import 'widgets/question_html_view.dart';

class DeltaQuestionEditorScreen extends ConsumerStatefulWidget {
  const DeltaQuestionEditorScreen({
    super.key,
    required this.examId,
    required this.subjectId,
    this.existingQuestion,
  });

  final int examId;
  final int subjectId;
  final Map<String, dynamic>? existingQuestion;

  @override
  ConsumerState<DeltaQuestionEditorScreen> createState() =>
      _DeltaQuestionEditorScreenState();
}

class _DeltaQuestionEditorScreenState
    extends ConsumerState<DeltaQuestionEditorScreen> {
  final _pertanyaanCtrl = TextEditingController();
  final _pembahasanCtrl = TextEditingController();
  final _bobotCtrl = TextEditingController(text: '1');
  final _elemenCtrl = TextEditingController();
  final _representasiCtrl = TextEditingController();
  final _tagCtrl = TextEditingController();

  String _tipe = 'multiple_choice';
  String _level = '';
  String _fase = '';
  String _stimulusType = '';
  String _konteks = '';
  String _statusSoal = 'active';
  int? _cpId;
  int? _tpId;
  int? _indikatorId;
  int? _konsepId;

  List<Map<String, dynamic>> _cpList = [];
  List<Map<String, dynamic>> _tpList = [];
  List<Map<String, dynamic>> _indikatorList = [];
  List<Map<String, dynamic>> _konsepList = [];

  final List<_OptionDraft> _options = [];
  bool _previewMode = false;
  bool _saving = false;
  bool _uploadingImg = false;

  bool get _isEdit => widget.existingQuestion != null;

  @override
  void initState() {
    super.initState();
    final q = widget.existingQuestion;
    if (q != null) {
      _tipe = (q['tipe'] ?? 'multiple_choice').toString();
      _pertanyaanCtrl.text = (q['pertanyaan'] ?? '').toString();
      _pembahasanCtrl.text = (q['pembahasan'] ?? '').toString();
      _bobotCtrl.text = (q['bobot'] ?? 1).toString();
      final lvl = safeJsonInt(q['level']);
      _level = (lvl >= 1 && lvl <= 6) ? 'C$lvl' : '';
      _fase = (q['fase'] ?? '').toString();
      _elemenCtrl.text = (q['elemen'] ?? '').toString();
      _stimulusType = (q['stimulus_type'] ?? '').toString();
      final repr = q['representasi'];
      _representasiCtrl.text = repr is List
          ? repr.map((e) => e.toString()).join(', ')
          : (repr ?? '').toString();
      _konteks = (q['konteks'] ?? '').toString();
      _tagCtrl.text = (q['tag_kelompok'] ?? '').toString();
      _statusSoal = (q['status_soal'] ?? 'active').toString();
      if (q['simas_cp_id'] != null) _cpId = safeJsonInt(q['simas_cp_id']);
      if (q['simas_tp_id'] != null) _tpId = safeJsonInt(q['simas_tp_id']);

      final rawOpts = safeJsonMapList(q['options']);
      for (final o in rawOpts) {
        _options.add(_OptionDraft(
          teks: (o['teks_opsi'] ?? '').toString(),
          pasangan: (o['teks_pasangan'] ?? '').toString(),
          isCorrect: o['is_correct'] == true || o['is_correct'] == 1,
          skor: (o['skor'] ?? 0).toString(),
        ));
      }
    } else {
      for (var i = 0; i < 5; i++) {
        _options.add(_OptionDraft(isCorrect: i == 0));
      }
    }
    _loadKatalog();
  }

  @override
  void dispose() {
    _pertanyaanCtrl.dispose();
    _pembahasanCtrl.dispose();
    _bobotCtrl.dispose();
    _elemenCtrl.dispose();
    _representasiCtrl.dispose();
    _tagCtrl.dispose();
    for (final o in _options) {
      o.dispose();
    }
    super.dispose();
  }

  Future<void> _loadKatalog() async {
    try {
      final res = await ref
          .read(deltaRepositoryProvider)
          .fetchKatalogPilihan(widget.examId);
      if (mounted) {
        setState(() {
          _cpList = safeJsonMapList(res['cp']);
          _tpList = safeJsonMapList(res['tp']);
          _indikatorList = safeJsonMapList(res['indikator']);
          _konsepList = safeJsonMapList(res['konsep']);
        });
      }
    } catch (_) {}
  }

  Future<void> _uploadImage() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (picked == null) return;
    setState(() => _uploadingImg = true);
    try {
      final bytes = await picked.readAsBytes();
      final res = await ref.read(deltaRepositoryProvider).uploadQuestionImage(
            bytes: bytes,
            filename: picked.name,
          );
      final url = (res['url'] ?? res['path'] ?? '').toString();
      if (url.isNotEmpty) {
        _pertanyaanCtrl.text =
            '${_pertanyaanCtrl.text}\n<p><img src="$url" alt="gambar soal" /></p>';
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Upload gagal: $e')));
      }
    } finally {
      if (mounted) setState(() => _uploadingImg = false);
    }
  }

  Future<void> _save() async {
    if (_pertanyaanCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pertanyaan wajib diisi.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final levelInt = int.tryParse(_level.replaceAll('C', ''));
      final reprList = _representasiCtrl.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      final payload = <String, dynamic>{
        'exam_id': widget.examId,
        'subject_id': widget.subjectId,
        'tipe': _tipe,
        'pertanyaan': _pertanyaanCtrl.text.trim(),
        'pembahasan': _pembahasanCtrl.text.trim(),
        'bobot': double.tryParse(_bobotCtrl.text.trim()) ?? 1,
        if (levelInt != null) 'level': levelInt,
        if (_fase.isNotEmpty) 'fase': _fase,
        if (_elemenCtrl.text.trim().isNotEmpty)
          'elemen': _elemenCtrl.text.trim(),
        if (_stimulusType.isNotEmpty) 'stimulus_type': _stimulusType,
        if (reprList.isNotEmpty) 'representasi': reprList,
        if (_konteks.isNotEmpty) 'konteks': _konteks,
        if (_tagCtrl.text.trim().isNotEmpty)
          'tag_kelompok': _tagCtrl.text.trim(),
        'status_soal': _statusSoal,
        if (_cpId != null) 'simas_cp_id': _cpId,
        if (_tpId != null) 'simas_tp_id': _tpId,
        if (_indikatorId != null) 'indikator_ids': [_indikatorId],
        if (_konsepId != null) 'konsep_ids': [_konsepId],
        'options': _options
            .where((o) => o.teksCtrl.text.trim().isNotEmpty)
            .map((o) => {
                  'teks_opsi': o.teksCtrl.text.trim(),
                  if (o.pasanganCtrl.text.trim().isNotEmpty)
                    'teks_pasangan': o.pasanganCtrl.text.trim(),
                  'is_correct': o.isCorrect,
                  'skor': double.tryParse(o.skorCtrl.text.trim()) ??
                      (o.isCorrect ? 1 : 0),
                })
            .toList(),
      };

      final repo = ref.read(deltaRepositoryProvider);
      if (_isEdit) {
        await repo.updateQuestion(
          safeJsonInt(widget.existingQuestion!['id']),
          payload,
        );
      } else {
        await repo.createQuestion(payload);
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

  String _findLabel(List<Map<String, dynamic>> list, int? id, String fallback) {
    if (id == null) return fallback;
    final m = list.firstWhere((e) => safeJsonInt(e['id']) == id,
        orElse: () => const {});
    return (m['nama'] ?? m['kode'] ?? m['deskripsi'] ?? fallback).toString();
  }

  @override
  Widget build(BuildContext context) {
    final needsOptions = _tipe != 'essay';

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: _isEdit ? 'Edit Soal DELTA' : 'Buat Soal DELTA',
        subtitle: 'Tipe, opsi, pembahasan & metadata lengkap',
        gradient: AppTheme.deltaGradient,
        actions: [
          IconButton(
            tooltip: _previewMode ? 'Mode Edit' : 'Pratinjau KaTeX',
            icon: Icon(
                _previewMode ? Icons.edit_rounded : Icons.visibility_rounded),
            onPressed: () => setState(() => _previewMode = !_previewMode),
          ),
        ],
      ),
      body: ResponsiveBodyFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            ModernCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: BkDatePickerField(
                          label: 'Tipe Soal',
                          compact: true,
                          valueText: _tipe,
                          onTap: () async {
                            final p = await showAuroraOptionPickerModal<String>(
                              context: context,
                              title: 'Pilih Tipe Soal',
                              options: const [
                                AuroraPickerOption(
                                    value: 'multiple_choice',
                                    label: 'Pilihan Ganda'),
                                AuroraPickerOption(
                                    value: 'multiple_answer',
                                    label: 'Jawaban Ganda'),
                                AuroraPickerOption(
                                    value: 'true_false',
                                    label: 'Benar / Salah'),
                                AuroraPickerOption(
                                    value: 'true_false_multi',
                                    label: 'Pernyataan Benar/Salah'),
                                AuroraPickerOption(
                                    value: 'matching', label: 'Menjodohkan'),
                                AuroraPickerOption(
                                    value: 'graded',
                                    label: 'Jawaban Berjenjang'),
                                AuroraPickerOption(
                                    value: 'short_answer',
                                    label: 'Isian Singkat'),
                                AuroraPickerOption(
                                    value: 'essay', label: 'Essay'),
                                AuroraPickerOption(
                                    value: 'word_order',
                                    label: 'Menyusun Kata'),
                              ],
                              currentValue: _tipe,
                            );
                            if (p != null) setState(() => _tipe = p);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _bobotCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Bobot'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Pertanyaan (HTML / LaTeX \$...\$)',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                      TextButton.icon(
                        onPressed: _uploadingImg ? null : _uploadImage,
                        icon: const Icon(Icons.image_rounded, size: 17),
                        label: Text(_uploadingImg ? 'Upload...' : 'Gambar'),
                      ),
                    ],
                  ),
                  if (_previewMode)
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: QuestionHtmlView(
                          htmlContent: _pertanyaanCtrl.text, minHeight: 80),
                    )
                  else
                    TextField(
                      controller: _pertanyaanCtrl,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        hintText: 'Tulis pertanyaan soal...',
                      ),
                    ),
                ],
              ),
            ),
            if (needsOptions) ...[
              const SizedBox(height: 14),
              ModernCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Opsi & Kunci Jawaban',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              setState(() => _options.add(_OptionDraft())),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Tambah Opsi'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ...List.generate(_options.length, (i) {
                      final opt = _options[i];
                      final huruf = String.fromCharCode(65 + (i % 26));
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Checkbox(
                              value: opt.isCorrect,
                              onChanged: (v) {
                                setState(() {
                                  if (_tipe == 'multiple_choice' ||
                                      _tipe == 'true_false') {
                                    for (final o in _options) {
                                      o.isCorrect = false;
                                    }
                                  }
                                  opt.isCorrect = v == true;
                                });
                              },
                            ),
                            Expanded(
                              child: Column(
                                children: [
                                  TextField(
                                    controller: opt.teksCtrl,
                                    maxLines: 2,
                                    decoration: InputDecoration(
                                      labelText: 'Opsi $huruf',
                                      isDense: true,
                                    ),
                                  ),
                                  if (_tipe == 'matching' ||
                                      _tipe == 'graded') ...[
                                    const SizedBox(height: 6),
                                    TextField(
                                      controller: opt.pasanganCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Pasangan / Skor',
                                        isDense: true,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: _options.length <= 1
                                  ? null
                                  : () => setState(() {
                                        final removed = _options.removeAt(i);
                                        removed.dispose();
                                      }),
                              icon: const Icon(Icons.close_rounded, size: 18),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            ModernCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Pembahasan Soal',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  if (_previewMode)
                    QuestionHtmlView(
                      htmlContent: _pembahasanCtrl.text.isEmpty
                          ? '<i>Belum ada pembahasan</i>'
                          : _pembahasanCtrl.text,
                      minHeight: 60,
                    )
                  else
                    TextField(
                      controller: _pembahasanCtrl,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: 'Tulis pembahasan lengkap (mendukung LaTeX)...',
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            ModernCard(
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text(
                  'Metadata Soal & Kurikulum',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
                subtitle: Text(
                  '${_level.isEmpty ? 'Level -' : _level} • ${_fase.isEmpty ? 'Fase -' : 'Fase $_fase'} • $_statusSoal',
                  style: const TextStyle(fontSize: 12, color: AppTheme.muted),
                ),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: BkDatePickerField(
                          label: 'Level Kognitif',
                          compact: true,
                          valueText: _level.isEmpty ? 'Pilih' : _level,
                          onTap: () async {
                            final p = await showAuroraOptionPickerModal<String>(
                              context: context,
                              title: 'Level Kognitif',
                              options: const [
                                AuroraPickerOption(value: '', label: 'Kosong'),
                                AuroraPickerOption(value: 'C1', label: 'C1 Mengingat'),
                                AuroraPickerOption(value: 'C2', label: 'C2 Pemahaman'),
                                AuroraPickerOption(value: 'C3', label: 'C3 Aplikasi'),
                                AuroraPickerOption(value: 'C4', label: 'C4 Analisis'),
                                AuroraPickerOption(value: 'C5', label: 'C5 Evaluasi'),
                                AuroraPickerOption(value: 'C6', label: 'C6 Mengkreasi'),
                              ],
                              currentValue: _level,
                            );
                            if (p != null) setState(() => _level = p);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: BkDatePickerField(
                          label: 'Fase',
                          compact: true,
                          valueText: _fase.isEmpty ? 'Pilih' : 'Fase $_fase',
                          onTap: () async {
                            final p = await showAuroraOptionPickerModal<String>(
                              context: context,
                              title: 'Fase Kurikulum',
                              options: const [
                                AuroraPickerOption(value: '', label: 'Kosong'),
                                AuroraPickerOption(value: 'E', label: 'Fase E (X)'),
                                AuroraPickerOption(value: 'F', label: 'Fase F (XI-XII)'),
                                AuroraPickerOption(value: 'D', label: 'Fase D'),
                              ],
                              currentValue: _fase,
                            );
                            if (p != null) setState(() => _fase = p);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: BkDatePickerField(
                          label: 'Stimulus',
                          compact: true,
                          valueText:
                              _stimulusType.isEmpty ? 'Pilih' : _stimulusType,
                          onTap: () async {
                            final p = await showAuroraOptionPickerModal<String>(
                              context: context,
                              title: 'Tipe Stimulus',
                              options: const [
                                AuroraPickerOption(value: '', label: 'Kosong'),
                                AuroraPickerOption(value: 'teks', label: 'Teks'),
                                AuroraPickerOption(value: 'gambar', label: 'Gambar'),
                                AuroraPickerOption(value: 'tabel', label: 'Tabel'),
                                AuroraPickerOption(value: 'grafik', label: 'Grafik'),
                                AuroraPickerOption(value: 'persamaan', label: 'Persamaan'),
                                AuroraPickerOption(value: 'konteks', label: 'Konteks Nyata'),
                              ],
                              currentValue: _stimulusType,
                            );
                            if (p != null) setState(() => _stimulusType = p);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: BkDatePickerField(
                          label: 'Konteks',
                          compact: true,
                          valueText: _konteks.isEmpty ? 'Pilih' : _konteks,
                          onTap: () async {
                            final p = await showAuroraOptionPickerModal<String>(
                              context: context,
                              title: 'Konteks Soal',
                              options: const [
                                AuroraPickerOption(value: '', label: 'Kosong'),
                                AuroraPickerOption(value: 'personal', label: 'Personal'),
                                AuroraPickerOption(value: 'sosial', label: 'Sosial'),
                                AuroraPickerOption(value: 'saintifik', label: 'Saintifik'),
                                AuroraPickerOption(value: 'pekerjaan', label: 'Pekerjaan'),
                              ],
                              currentValue: _konteks,
                            );
                            if (p != null) setState(() => _konteks = p);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  BkDatePickerField(
                    label: 'Status Soal',
                    compact: true,
                    valueText: _statusSoal,
                    onTap: () async {
                      final p = await showAuroraOptionPickerModal<String>(
                        context: context,
                        title: 'Status Soal',
                        options: const [
                          AuroraPickerOption(value: 'active', label: 'Active'),
                          AuroraPickerOption(value: 'draft', label: 'Draft'),
                          AuroraPickerOption(value: 'revisi', label: 'Perlu Revisi'),
                          AuroraPickerOption(value: 'arsip', label: 'Arsip'),
                        ],
                        currentValue: _statusSoal,
                      );
                      if (p != null) setState(() => _statusSoal = p);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _elemenCtrl,
                    decoration: const InputDecoration(labelText: 'Elemen'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _representasiCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Representasi (pisah koma)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _tagCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Tag Kelompok'),
                  ),
                  if (_cpList.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    BkDatePickerField(
                      label: 'Capaian Pembelajaran (CP)',
                      compact: true,
                      valueText: _findLabel(_cpList, _cpId, 'Pilih CP'),
                      onTap: () async {
                        final p = await showAuroraOptionPickerModal<int>(
                          context: context,
                          title: 'Pilih CP',
                          options: _cpList
                              .map((e) => AuroraPickerOption<int>(
                                    value: safeJsonInt(e['id']),
                                    label: (e['kode'] ?? e['deskripsi'] ?? '-')
                                        .toString(),
                                  ))
                              .toList(),
                          currentValue: _cpId,
                        );
                        if (p != null) setState(() => _cpId = p);
                      },
                    ),
                  ],
                  if (_tpList.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    BkDatePickerField(
                      label: 'Tujuan Pembelajaran (TP)',
                      compact: true,
                      valueText: _findLabel(_tpList, _tpId, 'Pilih TP'),
                      onTap: () async {
                        final p = await showAuroraOptionPickerModal<int>(
                          context: context,
                          title: 'Pilih TP',
                          options: _tpList
                              .map((e) => AuroraPickerOption<int>(
                                    value: safeJsonInt(e['id']),
                                    label: (e['kode'] ?? e['deskripsi'] ?? '-')
                                        .toString(),
                                  ))
                              .toList(),
                          currentValue: _tpId,
                        );
                        if (p != null) setState(() => _tpId = p);
                      },
                    ),
                  ],
                  if (_indikatorList.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    BkDatePickerField(
                      label: 'Indikator',
                      compact: true,
                      valueText: _findLabel(
                          _indikatorList, _indikatorId, 'Pilih Indikator'),
                      onTap: () async {
                        final p = await showAuroraOptionPickerModal<int>(
                          context: context,
                          title: 'Pilih Indikator',
                          options: _indikatorList
                              .map((e) => AuroraPickerOption<int>(
                                    value: safeJsonInt(e['id']),
                                    label: (e['nama'] ?? '-').toString(),
                                  ))
                              .toList(),
                          currentValue: _indikatorId,
                        );
                        if (p != null) setState(() => _indikatorId = p);
                      },
                    ),
                  ],
                  if (_konsepList.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    BkDatePickerField(
                      label: 'Konsep',
                      compact: true,
                      valueText:
                          _findLabel(_konsepList, _konsepId, 'Pilih Konsep'),
                      onTap: () async {
                        final p = await showAuroraOptionPickerModal<int>(
                          context: context,
                          title: 'Pilih Konsep',
                          options: _konsepList
                              .map((e) => AuroraPickerOption<int>(
                                    value: safeJsonInt(e['id']),
                                    label: (e['nama'] ?? '-').toString(),
                                  ))
                              .toList(),
                          currentValue: _konsepId,
                        );
                        if (p != null) setState(() => _konsepId = p);
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_rounded),
              label: Text(_saving
                  ? 'Menyimpan...'
                  : (_isEdit ? 'Simpan Perubahan Soal' : 'Simpan Soal Baru')),
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionDraft {
  _OptionDraft({
    String teks = '',
    String pasangan = '',
    this.isCorrect = false,
    String skor = '0',
  })  : teksCtrl = TextEditingController(text: teks),
        pasanganCtrl = TextEditingController(text: pasangan),
        skorCtrl = TextEditingController(text: skor);

  final TextEditingController teksCtrl;
  final TextEditingController pasanganCtrl;
  final TextEditingController skorCtrl;
  bool isCorrect;

  void dispose() {
    teksCtrl.dispose();
    pasanganCtrl.dispose();
    skorCtrl.dispose();
  }
}
