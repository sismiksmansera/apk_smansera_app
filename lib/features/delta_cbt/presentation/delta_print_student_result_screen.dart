import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/web_print_helper.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../sismik/data/sismik_repository.dart';
import 'widgets/question_html_view.dart';

class DeltaPrintStudentResultScreen extends StatefulWidget {
  const DeltaPrintStudentResultScreen({
    super.key,
    required this.data,
    required this.questions,
    required this.answersMap,
    required this.attemptLabel,
    this.attemptScore,
  });

  final Map<String, dynamic> data;
  final List<Map<String, dynamic>> questions;
  final Map<int, Map<String, dynamic>> answersMap;
  final String attemptLabel;
  final dynamic attemptScore;

  @override
  State<DeltaPrintStudentResultScreen> createState() =>
      _DeltaPrintStudentResultScreenState();
}

class _DeltaPrintStudentResultScreenState
    extends State<DeltaPrintStudentResultScreen> {
  int _kolomSoal = 2;
  int _kolomPilihan = 0; // 0 = Otomatis
  int _fontSize = 10;
  bool _duaSisi = false;
  String _jenisKertas = 'A4';
  bool _showSettings = true;

  String _escapeHtml(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  String _stripTags(String html) => html
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll('&nbsp;', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  int _estimasiKolomOtomatis(List<Map<String, dynamic>> opts) {
    if (opts.isEmpty) return 1;
    var maxLen = 0;
    for (final o in opts) {
      final t = _stripTags((o['teks_opsi'] ?? '').toString());
      if (t.length > maxLen) maxLen = t.length;
    }
    if (maxLen <= 14 && opts.length <= 5) return opts.length;
    if (maxLen <= 28) return 2;
    return 1;
  }

  List<String> _parseSelectedIds(dynamic raw) {
    if (raw == null) return const [];
    final s = raw.toString().trim();
    if (s.isEmpty) return const [];
    if (s.startsWith('[')) {
      try {
        final decoded = jsonDecode(s);
        if (decoded is List) return decoded.map((e) => e.toString()).toList();
      } catch (_) {}
    }
    return [s];
  }

  Map<String, String> _parseMatching(dynamic raw) {
    if (raw == null) return const {};
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), (v ?? '').toString()));
    }
    try {
      final decoded = jsonDecode(raw.toString());
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry(k.toString(), (v ?? '').toString()));
      }
    } catch (_) {}
    return const {};
  }

  String _buildBodyHtml() {
    final st = safeJsonMap(widget.data['student']);
    final si = safeJsonMap(widget.data['sessionInfo']);
    final session = safeJsonMap(widget.data['session']);
    final sm = safeJsonMap(widget.data['summary']);
    final result = safeJsonMap(widget.data['result']);

    final namaSesi = (si['nama_sesi'] ?? session['nama_sesi'] ?? '-').toString();
    final namaKegiatan = (si['nama_kegiatan'] ?? '').toString();
    final namaMapel = (si['mata_pelajaran'] ?? '').toString();
    final tp = (si['tahun_pelajaran'] ?? '').toString();
    final smt = (si['semester'] ?? '').toString();

    final skor = widget.attemptScore ?? sm['skor'] ?? result['skor'] ?? '—';

    var benar = 0;
    var sebagian = 0;
    var salah = 0;
    var kosong = 0;
    for (final q in widget.questions) {
      final qid = safeJsonInt(q['id']);
      final a = widget.answersMap[qid];
      final rawAns = (a?['jawaban'] ?? '').toString().trim();
      if (a == null || rawAns.isEmpty) {
        kosong++;
      } else if (a['is_correct'] == true) {
        benar++;
      } else if (a['is_correct'] == false) {
        final sk = double.tryParse((a['skor'] ?? '0').toString()) ?? 0;
        if (sk > 0) {
          sebagian++;
        } else {
          salah++;
        }
      }
    }

    final tglCetak = DateFormat('dd MMM yyyy').format(DateTime.now());
    final buf = StringBuffer();

    buf.write('''
<div class="print-sheet" style="font-family:'Times New Roman',Georgia,serif;font-size:${_fontSize}pt;line-height:1.42;color:#111;background:#fff;padding:6px 4px;">
  <div style="border-bottom:2px solid #000;padding-bottom:8px;margin-bottom:8px;display:flex;justify-content:space-between;align-items:flex-end;gap:12px;">
    <div style="flex:1;min-width:0;">
      <div style="font-size:${_fontSize + 3}pt;font-weight:bold;text-transform:uppercase;letter-spacing:0.4px;">
        Detail Jawaban Ujian Peserta
      </div>
      <div style="font-size:${_fontSize - 0.5}pt;margin-top:2px;">
        <strong>${namaKegiatan.isNotEmpty && namaKegiatan != '-' ? '${_escapeHtml(namaKegiatan)} · ' : ''}${_escapeHtml(namaSesi)}</strong>${namaMapel.isNotEmpty && namaMapel != '-' ? ' · ${_escapeHtml(namaMapel)}' : ''}
      </div>
      ${(tp.isNotEmpty && tp != '-') || (smt.isNotEmpty && smt != '-') ? '<div style="font-size:${(_fontSize - 1.5).clamp(8, 12)}pt;color:#444;">Tahun Pelajaran ${_escapeHtml(tp.isEmpty ? '-' : tp)} · Semester ${_escapeHtml(smt.isEmpty ? '-' : smt)} (${_escapeHtml(widget.attemptLabel)})</div>' : ''}
    </div>
    <div style="border:1.5px solid #000;padding:4px 12px;text-align:center;flex-shrink:0;">
      <div style="font-size:${(_fontSize - 2).clamp(7.5, 11)}pt;color:#444;">Nilai Akhir</div>
      <div style="font-size:${_fontSize + 5}pt;font-weight:bold;line-height:1.1;">${_escapeHtml(skor.toString())}</div>
    </div>
  </div>

  <div style="display:flex;justify-content:space-between;gap:10px;flex-wrap:wrap;padding:5px 8px;border:1px solid #999;margin-bottom:7px;font-size:${(_fontSize - 1).clamp(8, 12)}pt;">
    <div>
      <strong>Nama:</strong> ${_escapeHtml((st['nama'] ?? '-').toString())} &nbsp;|&nbsp;
      <strong>NISN:</strong> ${_escapeHtml((st['nisn'] ?? '-').toString())} &nbsp;|&nbsp;
      <strong>Kelas:</strong> ${_escapeHtml((st['kelas'] ?? '-').toString())}
    </div>
    <div>
      <strong>Benar:</strong> $benar
      ${sebagian > 0 ? '&nbsp;|&nbsp; <strong>Sebagian:</strong> $sebagian' : ''}
      &nbsp;|&nbsp; <strong>Salah:</strong> $salah
      &nbsp;|&nbsp; <strong>Kosong:</strong> $kosong
    </div>
  </div>

  <div style="font-size:${(_fontSize - 1.5).clamp(7.5, 11)}pt;color:#333;margin-bottom:10px;display:flex;gap:10px;flex-wrap:wrap;align-items:center;">
    <span><strong style="color:#166534;background:#f0fdf4;padding:1px 4px;">[Kunci]</strong> = Pilihan Benar</span>
    <span><strong style="color:#14532d;background:#dcfce7;padding:1px 4px;">[Siswa]</strong> = Pilihan Siswa Benar</span>
    <span><strong style="color:#991b1b;background:#fee2e2;padding:1px 4px;">[Siswa]</strong> = Pilihan Siswa Salah</span>
    <span style="margin-left:auto;font-style:italic;color:#555;">Dicetak: $tglCetak</span>
  </div>

  <div style="column-count:$_kolomSoal;column-gap:16px;${_kolomSoal > 1 ? 'column-rule:1px solid #ccc;' : ''}">
''');

    for (var i = 0; i < widget.questions.length; i++) {
      final q = widget.questions[i];
      final qid = safeJsonInt(q['id']);
      final a = widget.answersMap[qid];
      final nomor = i + 1;
      final tipe = (q['tipe'] ?? 'multiple_choice').toString();
      final opts = safeJsonMapList(q['options']);
      final selectedIds = _parseSelectedIds(a?['jawaban']).toSet();
      final isCorrect = a?['is_correct'];
      final sk = double.tryParse((a?['skor'] ?? '0').toString()) ?? 0;
      final parsial = isCorrect == false && sk > 0;
      final statusMark = isCorrect == true
          ? '✓'
          : parsial
              ? '◐'
              : isCorrect == false
                  ? '✗'
                  : '—';
      final statusColor = isCorrect == true
          ? '#15803d'
          : parsial
              ? '#b45309'
              : isCorrect == false
                  ? '#b91c1c'
                  : '#64748b';

      buf.write('''
    <div style="break-inside:avoid;page-break-inside:avoid;margin-bottom:10px;">
      <div style="display:flex;gap:6px;align-items:flex-start;">
        <span style="font-weight:700;min-width:18px;flex-shrink:0;">$nomor.</span>
        <div style="flex:1;min-width:0;">
          <div style="display:flex;align-items:flex-start;justify-content:space-between;gap:6px;">
            <div style="flex:1;min-width:0;overflow-wrap:anywhere;">${(q['pertanyaan'] ?? '-').toString()}</div>
            <span style="font-weight:800;color:$statusColor;flex-shrink:0;">[$statusMark]</span>
          </div>
''');
      final gambar = (q['gambar'] ?? '').toString().trim();
      if (gambar.isNotEmpty) {
        buf.write(
            '<div style="margin-top:4px;"><img src="${_escapeHtml(gambar)}" style="max-width:100%;max-height:150px;object-fit:contain;" /></div>');
      }
      buf.write('</div></div>');

      final isOptType =
          (tipe == 'multiple_choice' ||
                  tipe == 'multiple_answer' ||
                  tipe == 'true_false') &&
              opts.isNotEmpty;

      if (isOptType) {
        final colCount = _kolomPilihan == 0
            ? _estimasiKolomOtomatis(opts).clamp(1, opts.length)
            : _kolomPilihan.clamp(1, opts.length);
        buf.write(
            '<div style="display:grid;grid-template-columns:repeat($colCount,minmax(0,1fr));gap:3px 10px;margin-top:4px;margin-left:22px;font-size:${(_fontSize - 0.5).clamp(8, 12)}pt;">');
        for (var oi = 0; oi < opts.length; oi++) {
          final opt = opts[oi];
          final oid = (opt['id'] ?? '').toString();
          final isStudent = selectedIds.contains(oid);
          final isKey = opt['is_correct'] == true || opt['is_correct'] == 1;
          final letter = String.fromCharCode(65 + oi);

          var color = '#111';
          var bg = 'transparent';
          var fw = 'normal';
          if (isKey && isStudent) {
            color = '#14532d';
            bg = '#dcfce7';
            fw = '700';
          } else if (isKey) {
            color = '#166534';
            bg = '#f0fdf4';
            fw = '700';
          } else if (isStudent) {
            color = '#991b1b';
            bg = '#fee2e2';
            fw = '700';
          }

          buf.write('''
          <div style="display:flex;align-items:flex-start;gap:4px;min-width:0;padding:${bg != 'transparent' ? '2px 5px' : '2px 0'};border-radius:3px;background:$bg;color:$color;font-weight:$fw;">
            <span style="flex-shrink:0;">$letter.</span>
            <span style="flex:1;min-width:0;overflow-wrap:anywhere;">${(opt['teks_opsi'] ?? '-').toString()}</span>
            ${isStudent ? '<span style="flex-shrink:0;font-size:${(_fontSize - 2).clamp(7, 10)}pt;font-weight:700;border:1px solid ${isKey ? '#16a34a' : '#dc2626'};padding:0 3px;border-radius:3px;">Siswa</span>' : ''}
            ${isKey && !isStudent ? '<span style="flex-shrink:0;font-size:${(_fontSize - 2).clamp(7, 10)}pt;font-weight:700;border:1px solid #16a34a;padding:0 3px;border-radius:3px;">Kunci</span>' : ''}
          </div>
''');
        }
        buf.write('</div>');
      } else if (tipe == 'matching' && opts.isNotEmpty) {
        final pairs = _parseMatching(a?['jawaban']);
        buf.write(
            '<div style="margin-top:4px;margin-left:22px;font-size:${(_fontSize - 0.5).clamp(8, 12)}pt;">');
        for (final opt in opts) {
          final oid = (opt['id'] ?? '').toString();
          final ansPair = pairs[oid] ?? '';
          final expected = (opt['teks_pasangan'] ?? '').toString();
          final okPair = ansPair.isNotEmpty && ansPair == expected;
          buf.write(
              '<div style="margin-bottom:2px;">• ${(opt['teks_opsi'] ?? '-').toString()} &rarr; <strong style="color:${ansPair.isEmpty ? '#64748b' : okPair ? '#15803d' : '#b91c1c'};">${_escapeHtml(ansPair.isEmpty ? '-' : ansPair)}</strong> (Kunci: ${_escapeHtml(expected)})</div>');
        }
        buf.write('</div>');
      } else {
        final ansText = (a?['jawaban'] ?? '').toString().trim();
        buf.write(
            '<div style="margin-top:4px;margin-left:22px;padding:3px 6px;border:1px solid #cbd5e1;border-radius:4px;font-size:${(_fontSize - 0.5).clamp(8, 12)}pt;"><strong>Jawaban:</strong> ${ansText.isEmpty ? '<em>Kosong</em>' : _escapeHtml(ansText)}</div>');
      }

      buf.write('</div>');
    }

    buf.write('</div></div>');
    return buf.toString();
  }

  String _buildStandalonePrintDocument({required bool autoPrint}) {
    final pageSizeCss = _jenisKertas == 'F4'
        ? (_duaSisi ? '330mm 215mm' : '215mm 330mm')
        : (_duaSisi ? 'A4 landscape' : 'A4 portrait');
    final bodyHtml = _buildBodyHtml();
    return '''<!DOCTYPE html>
<html lang="id">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<title>Detail Jawaban Ujian Peserta</title>
<link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/katex@0.16.11/dist/katex.min.css" />
<script defer src="https://cdn.jsdelivr.net/npm/katex@0.16.11/dist/katex.min.js"></script>
<script defer src="https://cdn.jsdelivr.net/npm/katex@0.16.11/dist/contrib/auto-render.min.js"></script>
<style>
  @page {
    size: $pageSizeCss;
    margin: ${_duaSisi ? '8mm 10mm 11mm' : '11mm 12mm 13mm'};
  }
  html, body { margin: 0; padding: 0; background: #e5e7eb; }
  .print-wrap { max-width: ${_duaSisi ? '297mm' : '210mm'}; margin: 14px auto; background: #fff; padding: 10mm 12mm; box-shadow: 0 2px 12px rgba(0,0,0,0.12); box-sizing: border-box; }
  img { max-width: 100%; height: auto; }
  @media print {
    html, body { background: #fff !important; -webkit-print-color-adjust: exact; print-color-adjust: exact; }
    .print-wrap { max-width: 100%; margin: 0; padding: 0; box-shadow: none; }
  }
</style>
</head>
<body>
<div class="print-wrap">$bodyHtml</div>
<script>
document.addEventListener('DOMContentLoaded', function() {
  function runMath() {
    if (window.renderMathInElement) {
      window.renderMathInElement(document.body, {
        delimiters: [
          {left: '\$\$', right: '\$\$', display: true},
          {left: '\\\\[', right: '\\\\]', display: true},
          {left: '\$', right: '\$', display: false},
          {left: '\\\\(', right: '\\\\)', display: false}
        ],
        throwOnError: false
      });
    }
    ${autoPrint ? 'setTimeout(function() { window.print(); }, 550);' : ''}
  }
  setTimeout(runMath, 200);
});
</script>
</body>
</html>''';
  }

  Future<void> _handlePrint() async {
    final fullDoc = _buildStandalonePrintDocument(autoPrint: true);
    if (kIsWeb) {
      openHtmlPrintWindow(fullDoc);
      return;
    }
    // Di Android / native: buka WebView fullscreen cetak yang memanggil window.print()
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _NativePrintWebViewScreen(htmlDocument: fullDoc),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = safeJsonMap(widget.data['student']);
    final bodyHtml = _buildBodyHtml();

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Cetak Hasil Ujian',
        subtitle: '${st['nama'] ?? '-'} • ${st['kelas'] ?? '-'}',
        gradient: AppTheme.deltaGradient,
        actions: [
          IconButton(
            tooltip: 'Pengaturan Cetak',
            icon: Icon(
              _showSettings ? Icons.tune_rounded : Icons.tune_outlined,
              color: Colors.white,
            ),
            onPressed: () => setState(() => _showSettings = !_showSettings),
          ),
          IconButton(
            tooltip: 'Cetak / Simpan PDF',
            icon: const Icon(Icons.print_rounded, color: Colors.white),
            onPressed: _handlePrint,
          ),
        ],
      ),
      body: Column(
        children: [
          if (_showSettings)
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: AppTheme.cardBorder)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _compactDropdown<int>(
                          label: 'Kolom Soal',
                          value: _kolomSoal,
                          items: const [
                            DropdownMenuItem(value: 1, child: Text('1 kolom')),
                            DropdownMenuItem(value: 2, child: Text('2 kolom')),
                            DropdownMenuItem(value: 3, child: Text('3 kolom')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _kolomSoal = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _compactDropdown<int>(
                          label: 'Kolom Jawaban',
                          value: _kolomPilihan,
                          items: const [
                            DropdownMenuItem(value: 0, child: Text('Otomatis')),
                            DropdownMenuItem(value: 1, child: Text('1 kolom')),
                            DropdownMenuItem(value: 2, child: Text('2 kolom')),
                            DropdownMenuItem(value: 3, child: Text('3 kolom')),
                            DropdownMenuItem(value: 4, child: Text('4 kolom')),
                            DropdownMenuItem(value: 5, child: Text('5 kolom')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _kolomPilihan = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _compactDropdown<int>(
                          label: 'Font',
                          value: _fontSize,
                          items: const [
                            DropdownMenuItem(value: 9, child: Text('9 pt')),
                            DropdownMenuItem(value: 10, child: Text('10 pt')),
                            DropdownMenuItem(value: 11, child: Text('11 pt')),
                            DropdownMenuItem(value: 12, child: Text('12 pt')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _fontSize = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _compactDropdown<bool>(
                          label: 'Halaman',
                          value: _duaSisi,
                          items: const [
                            DropdownMenuItem(
                                value: false, child: Text('1 Sisi (Potret)')),
                            DropdownMenuItem(
                                value: true, child: Text('2 Sisi (Lanskap)')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _duaSisi = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _compactDropdown<String>(
                          label: 'Kertas',
                          value: _jenisKertas,
                          items: const [
                            DropdownMenuItem(value: 'A4', child: Text('A4')),
                            DropdownMenuItem(value: 'F4', child: Text('F4')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _jenisKertas = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: _handlePrint,
                        icon: const Icon(Icons.print_rounded, size: 17),
                        label: const Text('Cetak PDF'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.cardBorder),
                  boxShadow: AppTheme.softShadow(),
                ),
                padding: const EdgeInsets.all(8),
                child: QuestionHtmlView(
                  key: ValueKey(
                      'print_${_kolomSoal}_${_kolomPilihan}_${_fontSize}_${_duaSisi}_$_jenisKertas'),
                  htmlContent: bodyHtml,
                  minHeight: 400,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _compactDropdown<T>({
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      isDense: true,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      ),
      style: const TextStyle(
        fontSize: 11,
        color: AppTheme.ink,
        overflow: TextOverflow.ellipsis,
      ),
      items: items,
      onChanged: onChanged,
    );
  }
}

class _NativePrintWebViewScreen extends StatefulWidget {
  const _NativePrintWebViewScreen({required this.htmlDocument});
  final String htmlDocument;

  @override
  State<_NativePrintWebViewScreen> createState() =>
      _NativePrintWebViewScreenState();
}

class _NativePrintWebViewScreenState extends State<_NativePrintWebViewScreen> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..loadHtmlString(widget.htmlDocument);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Siap Cetak / Simpan PDF',
        gradient: AppTheme.deltaGradient,
        actions: [
          IconButton(
            icon: const Icon(Icons.print_rounded, color: Colors.white),
            onPressed: () => _controller.runJavaScript('window.print();'),
          ),
        ],
      ),
      body: WebViewWidget(controller: _controller),
    );
  }
}
