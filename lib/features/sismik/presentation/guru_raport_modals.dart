import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/sismik_repository.dart';
import 'guru_penilaian_modals.dart';

final RegExp _kompetensiPrefixRegex = RegExp(
  r'^\s*(peserta\s+didik|siswa|murid)\s+(diharapkan\s+)?(dapat\s+|mampu\s+|bisa\s+)+',
  caseSensitive: false,
);

String _stripKompetensiPrefix(String raw) {
  final cleaned = raw.replaceFirst(_kompetensiPrefixRegex, '').trim();
  if (cleaned.isEmpty) return '';
  return cleaned[0].toUpperCase() + cleaned.substring(1);
}

class _KompetensiItem {
  _KompetensiItem({required this.teks, this.sumberTpId});

  String teks;
  final int? sumberTpId;
}

/// Panel kolaps-ekspand Finalisasi Kompetensi Raport sesuai SISMIK web
/// (`kompetensi-raport.blade.php` + `/guru/nilai-raport/kompetensi`).
class KompetensiRaportPanel extends ConsumerStatefulWidget {
  const KompetensiRaportPanel({
    super.key,
    required this.idMapel,
    required this.mapelName,
    required this.selectedRombels,
    required this.includeCrossTeacher,
  });

  final dynamic idMapel;
  final String mapelName;
  final List<Map<String, dynamic>> selectedRombels;
  final bool includeCrossTeacher;

  @override
  ConsumerState<KompetensiRaportPanel> createState() =>
      _KompetensiRaportPanelState();
}

class _KompetensiRaportPanelState extends ConsumerState<KompetensiRaportPanel> {
  bool _loading = true;
  bool _saving = false;
  bool _expanded = false;
  String? _fase;
  List<Map<String, dynamic>> _tpList = [];
  List<String> _otherRombels = [];
  final List<_KompetensiItem> _selectedItems = [];
  final Set<String> _applyRombels = {};

  final _manualCtrl = TextEditingController();
  bool _hasPrefixWarning = false;

  @override
  void initState() {
    super.initState();
    _manualCtrl.addListener(_onManualChanged);
    _loadKompetensi();
  }

  @override
  void didUpdateWidget(covariant KompetensiRaportPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldKey = _contextSignature(oldWidget);
    final newKey = _contextSignature(widget);
    if (oldKey != newKey) {
      _loadKompetensi();
    } else if (widget.selectedRombels.length !=
        oldWidget.selectedRombels.length) {
      _syncPreselectedApplyRombels();
    }
  }

  String _contextSignature(KompetensiRaportPanel w) {
    final primary = w.selectedRombels.isNotEmpty
        ? (w.selectedRombels.first['nama_rombel']?.toString() ?? '')
        : '';
    return '${w.idMapel}|${w.mapelName}|$primary|${w.includeCrossTeacher}';
  }

  void _syncPreselectedApplyRombels() {
    final primary = widget.selectedRombels.isNotEmpty
        ? (widget.selectedRombels.first['nama_rombel']?.toString() ?? '')
        : '';
    for (final sr in widget.selectedRombels) {
      final nm = sr['nama_rombel']?.toString() ?? '';
      if (nm.isNotEmpty && nm != primary && _otherRombels.contains(nm)) {
        _applyRombels.add(nm);
      }
    }
  }

  void _onManualChanged() {
    final warn = _kompetensiPrefixRegex.hasMatch(_manualCtrl.text);
    if (warn != _hasPrefixWarning) {
      setState(() => _hasPrefixWarning = warn);
    }
  }

  @override
  void dispose() {
    _manualCtrl.removeListener(_onManualChanged);
    _manualCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadKompetensi() async {
    if (widget.selectedRombels.isEmpty) return;
    final primaryRombel =
        widget.selectedRombels.first['nama_rombel']?.toString() ?? '';
    if (primaryRombel.isEmpty) return;

    setState(() => _loading = true);
    try {
      final res =
          await ref.read(sismikRepositoryProvider).fetchNilaiRaportKompetensi(
                idMapel: widget.idMapel,
                mapel: widget.mapelName,
                rombel: primaryRombel,
                includeCrossTeacher: widget.includeCrossTeacher,
              );
      if (!mounted) return;
      final tps = (res['tp_list'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final saved = (res['kompetensi'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final others = (res['other_rombels'] as List? ?? const [])
          .map((e) => e.toString())
          .toList();

      setState(() {
        _fase = res['fase']?.toString();
        _tpList = tps;
        _otherRombels = others;
        _selectedItems
          ..clear()
          ..addAll(
            saved.map(
              (k) => _KompetensiItem(
                teks: k['kompetensi']?.toString() ?? '',
                sumberTpId: (k['sumber_tp_id'] as num?)?.toInt(),
              ),
            ),
          );
        _applyRombels.clear();
        _syncPreselectedApplyRombels();
        _expanded = _selectedItems.isEmpty;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _addManual() {
    final txt = _manualCtrl.text.trim();
    if (txt.isEmpty) return;
    setState(() {
      _selectedItems.add(_KompetensiItem(teks: txt));
      _manualCtrl.clear();
      _hasPrefixWarning = false;
    });
  }

  Future<void> _openBankTpModal() async {
    await showAuroraCenterModal<void>(
      context: context,
      maxWidth: 480,
      maxHeightFraction: 0.82,
      builder: (ctx) {
        var query = '';
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final q = query.trim().toLowerCase();
            final addedIds = _selectedItems
                .map((e) => e.sumberTpId)
                .whereType<int>()
                .toSet();
            final filtered = _tpList.where((tp) {
              if (q.isEmpty) return true;
              final tujuan =
                  (tp['tujuan_pembelajaran'] ?? '').toString().toLowerCase();
              final elemen = (tp['elemen'] ?? '').toString().toLowerCase();
              return tujuan.contains(q) || elemen.contains(q);
            }).toList();

            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppTheme.indigo.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.library_books_rounded,
                          size: 17,
                          color: AppTheme.indigo,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Bank CP - TP (${_fase != null ? 'Fase $_fase' : 'Semua Fase'})',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.ink,
                              ),
                            ),
                            Text(
                              '${widget.mapelName} • Ketuk + Pilih untuk menambah',
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppTheme.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: AppTheme.muted,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    onChanged: (v) => setModalState(() => query = v),
                    style: const TextStyle(fontSize: 12),
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: 'Cari Tujuan Pembelajaran atau Elemen...',
                      prefixIcon: Icon(Icons.search_rounded, size: 17),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Flexible(
                    child: filtered.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 28),
                            child: Text(
                              'Tidak ada data CP - TP yang cocok.',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppTheme.muted,
                              ),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 7),
                            itemBuilder: (_, idx) {
                              final tp = filtered[idx];
                              final tpId = (tp['id'] as num?)?.toInt();
                              final added =
                                  tpId != null && addedIds.contains(tpId);
                              final faseTp = tp['fase']?.toString() ?? '';
                              final elemen = tp['elemen']?.toString() ?? '';
                              final teks =
                                  tp['tujuan_pembelajaran']?.toString() ?? '';
                              return Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: added
                                      ? const Color(0xFFF0FDF4)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: added
                                        ? const Color(0xFF86EFAC)
                                        : AppTheme.cardBorder,
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (faseTp.isNotEmpty ||
                                              elemen.isNotEmpty)
                                            Text(
                                              [
                                                if (faseTp.isNotEmpty)
                                                  'Fase $faseTp',
                                                if (elemen.isNotEmpty) elemen,
                                              ].join(' · '),
                                              style: const TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                                color: AppTheme.indigo,
                                              ),
                                            ),
                                          const SizedBox(height: 2),
                                          Text(
                                            teks,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppTheme.ink,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    FilledButton(
                                      onPressed: added
                                          ? null
                                          : () {
                                              setState(() {
                                                _selectedItems.add(
                                                  _KompetensiItem(
                                                    teks: _stripKompetensiPrefix(
                                                      teks,
                                                    ),
                                                    sumberTpId: tpId,
                                                  ),
                                                );
                                              });
                                              setModalState(() {});
                                            },
                                      style: FilledButton.styleFrom(
                                        backgroundColor: added
                                            ? AppTheme.emerald
                                            : AppTheme.indigo,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        minimumSize: const Size(0, 30),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                      child: Text(
                                        added ? '✓ Dipilih' : '+ Pilih',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _editSelectedItem(int idx) async {
    final item = _selectedItems[idx];
    final ctrl = TextEditingController(text: item.teks);
    final updated = await showAuroraCenterModal<String>(
      context: context,
      maxWidth: 400,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Edit Butir Kompetensi #${idx + 1}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              maxLines: 4,
              autofocus: true,
              style: const TextStyle(fontSize: 12),
              decoration: const InputDecoration(
                labelText: 'Teks Kompetensi',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                TextButton(
                  onPressed: () {
                    ctrl.text = _stripKompetensiPrefix(ctrl.text);
                  },
                  child: const Text('Rapikan Awalan'),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Batal'),
                ),
                const SizedBox(width: 6),
                FilledButton(
                  onPressed: () {
                    final v = ctrl.text.trim();
                    if (v.isNotEmpty) Navigator.of(ctx).pop(v);
                  },
                  child: const Text('Simpan'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (updated != null && mounted) {
      setState(() => item.teks = updated);
    }
  }

  Future<void> _saveKompetensi() async {
    final validItems = _selectedItems
        .where((e) => e.teks.trim().isNotEmpty)
        .toList();
    if (validItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Minimal harus ada 1 kompetensi yang dipilih/diisi.'),
        ),
      );
      return;
    }

    final primaryRombel =
        widget.selectedRombels.first['nama_rombel']?.toString() ?? '';
    final applyList = <String>{..._applyRombels};
    for (final sr in widget.selectedRombels) {
      final nm = sr['nama_rombel']?.toString() ?? '';
      if (nm.isNotEmpty && nm != primaryRombel) {
        applyList.add(nm);
      }
    }

    setState(() => _saving = true);
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .simpanNilaiRaportKompetensi({
        'id_mapel': widget.idMapel,
        'mapel': widget.mapelName,
        'rombel': primaryRombel,
        'items': validItems
            .map((e) => {'teks': e.teks.trim(), 'sumber_tp_id': e.sumberTpId})
            .toList(),
        'apply_rombels': applyList.toList(),
      });
      if (!mounted) return;
      setState(() {
        _saving = false;
        _expanded = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ??
                'Kompetensi raport berhasil difinalisasi.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan kompetensi: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final rombelLabels = widget.selectedRombels
        .map((r) => r['nama_rombel']?.toString() ?? '')
        .where((e) => e.isNotEmpty)
        .join(', ');
    final isDone = _selectedItems.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: (isDone ? AppTheme.emerald : AppTheme.indigo)
              .withValues(alpha: 0.25),
        ),
        boxShadow: AppTheme.softShadow(
          isDone ? AppTheme.emerald : AppTheme.indigo,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 11, 12, 11),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppTheme.indigo.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.playlist_add_check_rounded,
                      size: 18,
                      color: AppTheme.indigo,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Finalisasi Kompetensi Raport',
                          style: TextStyle(
                            fontSize: 12.2,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink,
                          ),
                        ),
                        Text(
                          '${widget.mapelName} • $rombelLabels',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (_loading)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: isDone
                            ? const Color(0xFFDCFCE7)
                            : const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        isDone
                            ? 'Terisi (${_selectedItems.length})'
                            : 'Belum Terisi',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: isDone
                              ? const Color(0xFF166534)
                              : const Color(0xFF92400E),
                        ),
                      ),
                    ),
                  const SizedBox(width: 4),
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 19,
                    color: AppTheme.muted,
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 180),
            crossFadeState: _expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(13, 0, 13, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Divider(height: 1),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: const Text(
                      'Panduan: Langsung awali dengan kata kerja aktif (mis. "Menganalisis konsep algoritma"). Tidak perlu menuliskan "Siswa/Peserta didik mampu...".',
                      style: TextStyle(
                        fontSize: 10.2,
                        color: Color(0xFF1E3A8A),
                        height: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _tpList.isEmpty ? null : _openBankTpModal,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      side: BorderSide(
                        color: AppTheme.indigo.withValues(alpha: 0.4),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                    icon: const Icon(
                      Icons.library_books_rounded,
                      size: 16,
                      color: AppTheme.indigo,
                    ),
                    label: Text(
                      _tpList.isEmpty
                          ? 'Bank CP - TP belum tersedia'
                          : 'Pilih dari Bank CP - TP (${_tpList.length} TP · ${_fase != null ? 'Fase $_fase' : 'Semua'})',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.indigo,
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _manualCtrl,
                          maxLines: 2,
                          style: const TextStyle(fontSize: 11.5),
                          decoration: const InputDecoration(
                            isDense: true,
                            hintText:
                                'Ketik kompetensi baru dengan kata kerja aktif...',
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      FilledButton(
                        onPressed: _addManual,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.indigo,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 13,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        child: const Text(
                          '+ Tambah',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_hasPrefixWarning) ...[
                    const SizedBox(height: 7),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Hindari awalan "Siswa/Peserta didik mampu". Langsung kata kerja.',
                              style: TextStyle(
                                fontSize: 9.8,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: () {
                              _manualCtrl.text =
                                  _stripKompetensiPrefix(_manualCtrl.text);
                              setState(() => _hasPrefixWarning = false);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.accentAmber,
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: const Text(
                                'Rapikan',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  if (_selectedItems.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'Belum ada kompetensi dipilih. Pilih dari Bank CP-TP atau ketik manual di atas.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 10.5, color: AppTheme.muted),
                      ),
                    )
                  else
                    Column(
                      children: List.generate(_selectedItems.length, (idx) {
                        final item = _selectedItems[idx];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 7),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: AppTheme.cardBorder),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFEDE9FE),
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '${idx + 1}',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF5B21B6),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: InkWell(
                                  onTap: () => _editSelectedItem(idx),
                                  child: Text(
                                    item.teks,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.ink,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              IconButton(
                                onPressed: () => _editSelectedItem(idx),
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 16,
                                  color: AppTheme.primary,
                                ),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 26,
                                  minHeight: 26,
                                ),
                              ),
                              IconButton(
                                onPressed: () {
                                  setState(() => _selectedItems.removeAt(idx));
                                },
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 16,
                                  color: Color(0xFFDC2626),
                                ),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 26,
                                  minHeight: 26,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                  if (_otherRombels.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: AppTheme.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Berlakukan juga ke rombel lain:',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.ink,
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () {
                                  setState(() {
                                    if (_applyRombels.length ==
                                        _otherRombels.length) {
                                      _applyRombels.clear();
                                    } else {
                                      _applyRombels.addAll(_otherRombels);
                                    }
                                  });
                                },
                                child: Text(
                                  _applyRombels.length == _otherRombels.length
                                      ? 'Batal Semua'
                                      : 'Pilih Semua',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.indigo,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 5,
                            children: _otherRombels.map((rb) {
                              final checked = _applyRombels.contains(rb);
                              return FilterChip(
                                selected: checked,
                                label: Text(
                                  rb,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: checked
                                        ? AppTheme.indigo
                                        : AppTheme.ink,
                                  ),
                                ),
                                selectedColor:
                                    AppTheme.indigo.withValues(alpha: 0.14),
                                checkmarkColor: AppTheme.indigo,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                onSelected: (v) {
                                  setState(() {
                                    if (v) {
                                      _applyRombels.add(rb);
                                    } else {
                                      _applyRombels.remove(rb);
                                    }
                                  });
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _saving ? null : _saveKompetensi,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.indigo,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _saving
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_circle_rounded, size: 17),
                    label: Text(
                      _saving
                          ? 'Menyimpan...'
                          : 'Finalisasi & Simpan Kompetensi',
                      style: const TextStyle(
                        fontSize: 11.8,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Modal terpusat untuk melihat nilai siswa pada semester-semester sebelumnya
/// (`GET /guru/nilai-raport/nilai-sebelumnya`).
Future<void> showNilaiSebelumnyaModal({
  required BuildContext context,
  required WidgetRef ref,
  required Map<String, dynamic> student,
  required String mapelName,
}) {
  final nisn = student['nisn']?.toString() ?? '';
  final nama = student['nama']?.toString() ?? '-';
  final fotoExists = student['foto_exists'] == true;
  final fotoPath = student['foto_path']?.toString() ?? '';
  final initials = student['initials']?.toString() ?? 'S';

  return showAuroraCenterModal<void>(
    context: context,
    maxWidth: 440,
    maxHeightFraction: 0.78,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [Color(0xFF4F46E5), Color(0xFF0F4C81)],
                  ),
                ),
                child: PenilaianStudentAvatar(
                  fotoExists: fotoExists,
                  fotoPath: fotoPath,
                  initials: initials,
                  size: 40,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                      ),
                    ),
                    Text(
                      'NISN $nisn · $mapelName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppTheme.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: AppTheme.muted,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF4F46E5), Color(0xFF3730A3)],
              ),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Row(
              children: [
                Icon(Icons.history_rounded, size: 15, color: Colors.white),
                SizedBox(width: 7),
                Text(
                  'Riwayat Nilai Semester Sebelumnya',
                  style: TextStyle(
                    fontSize: 11.2,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Flexible(
            child: FutureBuilder<Map<String, dynamic>>(
              future: ref
                  .read(sismikRepositoryProvider)
                  .fetchNilaiRaportSebelumnya(nisn: nisn, mapel: mapelName),
              builder: (_, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snap.hasError) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      'Gagal memuat data: ${snap.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFFDC2626),
                      ),
                    ),
                  );
                }
                final res = snap.data ?? const <String, dynamic>{};
                final rows = (res['data'] as List? ?? const [])
                    .whereType<Map<String, dynamic>>()
                    .toList();
                if (rows.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 26),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.inbox_rounded,
                          size: 32,
                          color: AppTheme.muted,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Belum ada data nilai semester sebelumnya untuk mata pelajaran ini.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 7),
                  itemBuilder: (_, idx) {
                    final r = rows[idx];
                    final tp = r['tahun_pelajaran']?.toString() ?? '-';
                    final sem = r['semester']?.toString() ?? '-';
                    final rombel = r['nama_rombel']?.toString() ?? '-';
                    final nilaiNum = double.tryParse('${r['nilai'] ?? 0}') ?? 0;
                    final scoreColor = nilaiNum >= 85
                        ? AppTheme.emerald
                        : (nilaiNum >= 75
                            ? AppTheme.primary
                            : AppTheme.accentAmber);
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: scoreColor.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: AppTheme.indigo.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: const Icon(
                              Icons.calendar_today_rounded,
                              size: 15,
                              color: AppTheme.indigo,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'TP $tp · Semester $sem',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.ink,
                                  ),
                                ),
                                Text(
                                  'Rombel $rombel',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: AppTheme.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: scoreColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              formatStatNilai(nilaiNum),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: scoreColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
