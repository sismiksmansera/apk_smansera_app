import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../sismik/data/sismik_repository.dart';
import '../../sismik/presentation/guru_bk_widgets.dart';
import '../data/delta_repository.dart';

Future<void> showDeltaImportSoalModal({
  required BuildContext context,
  required WidgetRef ref,
  required int examId,
  required String examTitle,
  required VoidCallback onSuccess,
}) async {
  String tab = 'soal'; // 'soal' or 'kunci'
  String mode = 'semua';
  String format = 'word_table';
  String tipe = 'multiple_choice';
  Uint8List? pickedBytes;
  String? pickedName;
  bool uploading = false;

  await showBkFormModal<void>(
    context: context,
    title: 'Import Soal DELTA',
    subtitle: examTitle,
    child: StatefulBuilder(
      builder: (ctx, setModal) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  selected: tab == 'soal',
                  label: const Text('Import Soal'),
                  onSelected: (_) => setModal(() => tab = 'soal'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  selected: tab == 'kunci',
                  label: const Text('Kunci Jawaban'),
                  onSelected: (_) => setModal(() => tab = 'kunci'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (tab == 'soal') ...[
            BkDatePickerField(
              label: 'Mode Import',
              compact: true,
              valueText: mode,
              onTap: () async {
                final picked = await showAuroraOptionPickerModal<String>(
                  context: ctx,
                  title: 'Mode Import',
                  options: const [
                    AuroraPickerOption(
                        value: 'semua', label: 'Semua (+Metadata)'),
                    AuroraPickerOption(value: 'soal_saja', label: 'Soal Saja'),
                    AuroraPickerOption(
                        value: 'soal_dan_pembahasan',
                        label: 'Soal & Pembahasan'),
                    AuroraPickerOption(
                        value: 'pembahasan_saja', label: 'Pembahasan Saja'),
                    AuroraPickerOption(
                        value: 'update_soal', label: 'Update Soal'),
                  ],
                  currentValue: mode,
                );
                if (picked != null) setModal(() => mode = picked);
              },
            ),
            const SizedBox(height: 10),
            BkDatePickerField(
              label: 'Format File',
              compact: true,
              valueText: format,
              onTap: () async {
                final picked = await showAuroraOptionPickerModal<String>(
                  context: ctx,
                  title: 'Format File',
                  options: const [
                    AuroraPickerOption(
                        value: 'word_table', label: 'Word Tabel (.docx)'),
                    AuroraPickerOption(
                        value: 'word_text', label: 'Word Teks (.docx)'),
                    AuroraPickerOption(
                        value: 'gift', label: 'GIFT (.txt)'),
                    AuroraPickerOption(
                        value: 'blackboard', label: 'Blackboard (.txt)'),
                  ],
                  currentValue: format,
                );
                if (picked != null) setModal(() => format = picked);
              },
            ),
            const SizedBox(height: 10),
            BkDatePickerField(
              label: 'Tipe Soal Default',
              compact: true,
              valueText: tipe,
              onTap: () async {
                final picked = await showAuroraOptionPickerModal<String>(
                  context: ctx,
                  title: 'Tipe Soal Default',
                  options: const [
                    AuroraPickerOption(
                        value: 'multiple_choice', label: 'Pilihan Ganda'),
                    AuroraPickerOption(
                        value: 'multiple_answer', label: 'Jawaban Ganda'),
                    AuroraPickerOption(
                        value: 'true_false', label: 'Benar / Salah'),
                    AuroraPickerOption(
                        value: 'true_false_multi',
                        label: 'Pernyataan Benar/Salah'),
                    AuroraPickerOption(
                        value: 'matching', label: 'Menjodohkan'),
                    AuroraPickerOption(
                        value: 'short_answer', label: 'Isian Singkat'),
                    AuroraPickerOption(value: 'essay', label: 'Essay'),
                    AuroraPickerOption(
                        value: 'word_order', label: 'Menyusun Kata'),
                  ],
                  currentValue: tipe,
                );
                if (picked != null) setModal(() => tipe = picked);
              },
            ),
          ] else
            const Text(
              'Unggah file Excel (.xlsx) berisi nomor soal dan kunci jawaban untuk memperbarui kunci jawaban pada kategori ini.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.muted),
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final res = await FilePicker.platform.pickFiles(
                withData: true,
                type: FileType.custom,
                allowedExtensions:
                    tab == 'soal' ? ['docx', 'txt'] : ['xlsx', 'xls'],
              );
              if (res != null && res.files.isNotEmpty) {
                final f = res.files.first;
                if (f.bytes != null) {
                  setModal(() {
                    pickedBytes = f.bytes;
                    pickedName = f.name;
                  });
                }
              }
            },
            icon: const Icon(Icons.upload_file_rounded),
            label: Text(pickedName ?? 'Pilih File dari Perangkat'),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: uploading || pickedBytes == null
                ? null
                : () async {
                    setModal(() => uploading = true);
                    try {
                      final repo = ref.read(deltaRepositoryProvider);
                      final Map<String, dynamic> out;
                      if (tab == 'soal') {
                        out = await repo.importQuestions(
                          examId: examId,
                          format: format,
                          tipe: tipe,
                          mode: mode,
                          bytes: pickedBytes!,
                          filename: pickedName ?? 'import.docx',
                        );
                      } else {
                        out = await repo.importAnswerKey(
                          examId: examId,
                          bytes: pickedBytes!,
                          filename: pickedName ?? 'kunci.xlsx',
                        );
                      }
                      if (ctx.mounted) {
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              (out['message'] ?? 'Import selesai').toString(),
                            ),
                          ),
                        );
                        onSuccess();
                      }
                    } catch (e) {
                      if (ctx.mounted) {
                        setModal(() => uploading = false);
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text('Gagal import: $e')),
                        );
                      }
                    }
                  },
            icon: uploading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.cloud_upload_rounded),
            label: Text(uploading ? 'Mengunggah...' : 'Mulai Import'),
          ),
        ],
      ),
    ),
  );
}

Future<void> showDeltaCopyQuestionsModal({
  required BuildContext context,
  required WidgetRef ref,
  required int examId,
  required VoidCallback onSuccess,
}) async {
  final repo = ref.read(deltaRepositoryProvider);
  final sources = await repo.fetchCopySources(examId);
  if (!context.mounted) return;

  int? selectedSourceId;
  String selectedSourceName = 'Pilih Bank Soal Sumber';
  List<Map<String, dynamic>> sourceQuestions = [];
  final Set<int> pickedIds = {};
  bool loadingQ = false;
  bool saving = false;

  await showBkFormModal<void>(
    context: context,
    title: 'Salin Soal dari Bank Lain',
    subtitle: 'Pilih bank soal sumber lalu centang butir soal',
    child: StatefulBuilder(
      builder: (ctx, setModal) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BkDatePickerField(
            label: 'Bank Soal Sumber',
            compact: true,
            valueText: selectedSourceName,
            onTap: () async {
              final picked = await showAuroraOptionPickerModal<int>(
                context: ctx,
                title: 'Pilih Bank Soal Sumber',
                options: sources
                    .map((s) => AuroraPickerOption<int>(
                          value: safeJsonInt(s['id']),
                          label: (s['kategori'] ?? s['nama'] ?? '-').toString(),
                        ))
                    .toList(),
                currentValue: selectedSourceId,
              );
              if (picked != null) {
                final match = sources.firstWhere(
                  (e) => safeJsonInt(e['id']) == picked,
                  orElse: () => const {},
                );
                setModal(() {
                  selectedSourceId = picked;
                  selectedSourceName =
                      (match['kategori'] ?? match['nama'] ?? '-').toString();
                  loadingQ = true;
                  pickedIds.clear();
                });
                final qs = await repo.fetchCopySourceQuestions(examId, picked);
                if (ctx.mounted) {
                  setModal(() {
                    sourceQuestions = qs;
                    loadingQ = false;
                  });
                }
              }
            },
          ),
          const SizedBox(height: 10),
          if (loadingQ)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (sourceQuestions.isNotEmpty) ...[
            Text(
              '${pickedIds.length} dari ${sourceQuestions.length} soal dipilih',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTheme.indigo,
              ),
            ),
            const SizedBox(height: 6),
            ...sourceQuestions.take(50).map((q) {
              final qid = safeJsonInt(q['id']);
              final plain = (q['pertanyaan'] ?? '')
                  .toString()
                  .replaceAll(RegExp(r'<[^>]*>'), ' ')
                  .trim();
              return CheckboxListTile(
                dense: true,
                value: pickedIds.contains(qid),
                title: Text(
                  plain.isEmpty ? 'Soal #$qid' : plain,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5),
                ),
                subtitle: Text('${q['tipe'] ?? '-'}',
                    style: const TextStyle(fontSize: 11)),
                onChanged: (v) {
                  setModal(() {
                    if (v == true) {
                      pickedIds.add(qid);
                    } else {
                      pickedIds.remove(qid);
                    }
                  });
                },
              );
            }),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: saving || pickedIds.isEmpty
                ? null
                : () async {
                    setModal(() => saving = true);
                    try {
                      await repo.storeCopyQuestions(examId, pickedIds.toList());
                      if (ctx.mounted) {
                        Navigator.of(ctx).pop();
                        onSuccess();
                      }
                    } catch (e) {
                      if (ctx.mounted) {
                        setModal(() => saving = false);
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text('$e')),
                        );
                      }
                    }
                  },
            child: Text(saving ? 'Menyalin...' : 'Salin ${pickedIds.length} Soal'),
          ),
        ],
      ),
    ),
  );
}

Future<void> showDeltaMetadataBulkModal({
  required BuildContext context,
  required WidgetRef ref,
  required int examId,
  required VoidCallback onSuccess,
}) async {
  final repo = ref.read(deltaRepositoryProvider);
  final summary = await repo.fetchMetadataRingkasan(examId);
  if (!context.mounted) return;

  String field = 'status_soal';
  final dariCtrl = TextEditingController();
  final keCtrl = TextEditingController();
  bool saving = false;

  await showBkFormModal<void>(
    context: context,
    title: 'Kelola Metadata Massal',
    subtitle: 'Ubah nilai metadata untuk seluruh soal pada kategori ini',
    child: StatefulBuilder(
      builder: (ctx, setModal) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (summary.isNotEmpty) ...[
            Text(
              'Ringkasan nilai terpakai:',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
            ),
            const SizedBox(height: 6),
            ...summary.entries.take(6).map((e) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '• ${e.key}: ${e.value}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: AppTheme.muted),
                  ),
                )),
            const Divider(height: 16),
          ],
          BkDatePickerField(
            label: 'Field Metadata',
            compact: true,
            valueText: field,
            onTap: () async {
              final p = await showAuroraOptionPickerModal<String>(
                context: ctx,
                title: 'Pilih Field',
                options: const [
                  AuroraPickerOption(value: 'status_soal', label: 'Status Soal'),
                  AuroraPickerOption(value: 'level', label: 'Level Kognitif'),
                  AuroraPickerOption(value: 'fase', label: 'Fase'),
                  AuroraPickerOption(value: 'elemen', label: 'Elemen'),
                  AuroraPickerOption(value: 'konteks', label: 'Konteks'),
                  AuroraPickerOption(value: 'tag_kelompok', label: 'Tag Kelompok'),
                ],
                currentValue: field,
              );
              if (p != null) setModal(() => field = p);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: dariCtrl,
            decoration: const InputDecoration(labelText: 'Nilai Lama (dari)'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: keCtrl,
            decoration: const InputDecoration(labelText: 'Nilai Baru (ke)'),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: saving
                ? null
                : () async {
                    if (keCtrl.text.trim().isEmpty) return;
                    setModal(() => saving = true);
                    try {
                      await repo.renameMetadataBulk(
                        examId,
                        field: field,
                        dari: dariCtrl.text.trim(),
                        ke: keCtrl.text.trim(),
                      );
                      if (ctx.mounted) {
                        Navigator.of(ctx).pop();
                        onSuccess();
                      }
                    } catch (e) {
                      if (ctx.mounted) {
                        setModal(() => saving = false);
                        ScaffoldMessenger.of(ctx)
                            .showSnackBar(SnackBar(content: Text('$e')));
                      }
                    }
                  },
            child: Text(saving ? 'Menyimpan...' : 'Terapkan Massal'),
          ),
        ],
      ),
    ),
  );
}

Future<void> showDeltaAiGenerateModal({
  required BuildContext context,
  required WidgetRef ref,
  required int examId,
  required VoidCallback onSuccess,
}) async {
  final topikCtrl = TextEditingController();
  String tipe = 'multiple_choice';
  String jumlah = '5';
  String kesulitan = 'sedang';
  bool generating = false;

  await showBkFormModal<void>(
    context: context,
    title: 'Generate Soal dengan AI',
    subtitle: 'Buat butir soal otomatis lalu simpan ke bank soal ini',
    child: StatefulBuilder(
      builder: (ctx, setModal) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: topikCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Topik / Materi / Indikator *',
              hintText: 'Contoh: Persamaan Eksponensial Kelas X',
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: BkDatePickerField(
                  label: 'Jumlah',
                  compact: true,
                  valueText: jumlah,
                  onTap: () async {
                    final p = await showAuroraOptionPickerModal<String>(
                      context: ctx,
                      title: 'Jumlah Soal',
                      options: const [
                        AuroraPickerOption(value: '3', label: '3 Soal'),
                        AuroraPickerOption(value: '5', label: '5 Soal'),
                        AuroraPickerOption(value: '10', label: '10 Soal'),
                      ],
                      currentValue: jumlah,
                    );
                    if (p != null) setModal(() => jumlah = p);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: BkDatePickerField(
                  label: 'Kesulitan',
                  compact: true,
                  valueText: kesulitan,
                  onTap: () async {
                    final p = await showAuroraOptionPickerModal<String>(
                      context: ctx,
                      title: 'Tingkat Kesulitan',
                      options: const [
                        AuroraPickerOption(value: 'mudah', label: 'Mudah'),
                        AuroraPickerOption(value: 'sedang', label: 'Sedang'),
                        AuroraPickerOption(value: 'sulit', label: 'Sulit / HOTS'),
                      ],
                      currentValue: kesulitan,
                    );
                    if (p != null) setModal(() => kesulitan = p);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: generating
                ? null
                : () async {
                    if (topikCtrl.text.trim().isEmpty) return;
                    setModal(() => generating = true);
                    try {
                      final repo = ref.read(deltaRepositoryProvider);
                      final gen = await repo.generateAiQuestions({
                        'exam_id': examId,
                        'topik': topikCtrl.text.trim(),
                        'tipe': tipe,
                        'jumlah': int.tryParse(jumlah) ?? 5,
                        'tingkat_kesulitan': kesulitan,
                      });
                      final qs = safeJsonMapList(gen['questions']);
                      if (qs.isNotEmpty) {
                        await repo.storeAiQuestions({
                          'exam_id': examId,
                          'questions': qs,
                        });
                      }
                      if (ctx.mounted) {
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('${qs.length} soal AI disimpan.'),
                          ),
                        );
                        onSuccess();
                      }
                    } catch (e) {
                      if (ctx.mounted) {
                        setModal(() => generating = false);
                        ScaffoldMessenger.of(ctx)
                            .showSnackBar(SnackBar(content: Text('$e')));
                      }
                    }
                  },
            icon: const Icon(Icons.auto_awesome_rounded),
            label: Text(generating ? 'Membuat Soal...' : 'Generate & Simpan'),
          ),
        ],
      ),
    ),
  );
}
