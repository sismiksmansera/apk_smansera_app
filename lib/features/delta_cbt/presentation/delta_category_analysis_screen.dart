import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../sismik/data/sismik_repository.dart';
import '../../sismik/presentation/guru_bk_widgets.dart';
import '../data/delta_repository.dart';

class DeltaCategoryAnalysisScreen extends ConsumerStatefulWidget {
  const DeltaCategoryAnalysisScreen({
    super.key,
    required this.sessionId,
    required this.sessionName,
    this.initialRombel = 'semua',
    this.rombels = const [],
  });

  final int sessionId;
  final String sessionName;
  final String initialRombel;
  final List<String> rombels;

  @override
  ConsumerState<DeltaCategoryAnalysisScreen> createState() =>
      _DeltaCategoryAnalysisScreenState();
}

class _DeltaCategoryAnalysisScreenState
    extends ConsumerState<DeltaCategoryAnalysisScreen> {
  bool _loading = true;
  String? _error;
  late String _selectedRombel;
  List<String> _daftarRombel = const [];
  List<Map<String, dynamic>> _kategori = const [];
  int _pesertaCount = 0;
  String _tingkatFilter = 'semua'; // semua | kuat | sedang | lemah

  int? _expandedExamId;
  final Map<String, List<Map<String, dynamic>>> _butirCache = {};
  final Set<String> _butirLoading = {};

  int? _expandedQuestionId;
  final Map<String, List<Map<String, dynamic>>> _siswaCache = {};
  final Set<String> _siswaLoading = {};

  @override
  void initState() {
    super.initState();
    _selectedRombel =
        widget.initialRombel.isEmpty ? 'semua' : widget.initialRombel;
    _daftarRombel = widget.rombels;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref.read(deltaRepositoryProvider).fetchAnalisisKategori(
            widget.sessionId,
            rombel: _selectedRombel,
          );
      final rombels = (res['daftar_rombel'] as List?)
              ?.map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList() ??
          _daftarRombel;
      if (!mounted) return;
      setState(() {
        _daftarRombel = rombels;
        _pesertaCount = safeJsonInt(res['peserta']);
        _kategori = safeJsonMapList(res['kategori']);
        _expandedExamId = null;
        _expandedQuestionId = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _toggleExam(int examId) async {
    if (_expandedExamId == examId) {
      setState(() {
        _expandedExamId = null;
        _expandedQuestionId = null;
      });
      return;
    }
    setState(() {
      _expandedExamId = examId;
      _expandedQuestionId = null;
    });
    final key = '$_selectedRombel:$examId';
    if (_butirCache.containsKey(key)) return;
    setState(() => _butirLoading.add(key));
    try {
      final rows = await ref
          .read(deltaRepositoryProvider)
          .fetchAnalisisKategoriDetail(
            widget.sessionId,
            examId,
            rombel: _selectedRombel,
          );
      if (!mounted) return;
      setState(() {
        _butirCache[key] = rows;
        _butirLoading.remove(key);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _butirLoading.remove(key));
    }
  }

  Future<void> _toggleQuestion(int questionId) async {
    if (_expandedQuestionId == questionId) {
      setState(() => _expandedQuestionId = null);
      return;
    }
    setState(() => _expandedQuestionId = questionId);
    final key = '$_selectedRombel:$questionId';
    if (_siswaCache.containsKey(key)) return;
    setState(() => _siswaLoading.add(key));
    try {
      final rows = await ref
          .read(deltaRepositoryProvider)
          .fetchAnalisisSoalSiswa(
            widget.sessionId,
            questionId,
            rombel: _selectedRombel,
          );
      if (!mounted) return;
      setState(() {
        _siswaCache[key] = rows;
        _siswaLoading.remove(key);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _siswaLoading.remove(key));
    }
  }

  Color _tingkatColor(String tingkat) {
    if (tingkat == 'kuat') return AppTheme.emerald;
    if (tingkat == 'lemah') return const Color(0xFFDC2626);
    return AppTheme.accentAmber;
  }

  double _numVal(dynamic raw) {
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '0') ?? 0.0;
  }

  String _fmtNum(dynamic raw) {
    final d = _numVal(raw);
    if (d == d.roundToDouble()) return d.toInt().toString();
    return d.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final kuatCount = _kategori.where((k) => k['tingkat'] == 'kuat').length;
    final sedangCount = _kategori.where((k) => k['tingkat'] == 'sedang').length;
    final lemahCount = _kategori.where((k) => k['tingkat'] == 'lemah').length;
    final avgRasio = _kategori.isEmpty
        ? 0.0
        : _kategori.fold<double>(0, (s, k) => s + _numVal(k['rasio'])) /
            _kategori.length;

    final filtered = _tingkatFilter == 'semua'
        ? _kategori
        : _kategori.where((k) => k['tingkat'] == _tingkatFilter).toList();

    return Scaffold(
      backgroundColor: AppTheme.surface,
      appBar: AuroraGlassAppBar(
        title: 'Analisis Kategori Soal',
        subtitle: widget.sessionName,
        gradient: AppTheme.deltaGradient,
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _load,
                          child: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    children: [
                      _buildSummaryHero(
                        totalKategori: _kategori.length,
                        kuat: kuatCount,
                        sedang: sedangCount,
                        lemah: lemahCount,
                        avgRasio: avgRasio,
                      ),
                      const SizedBox(height: 12),
                      _buildRombelSelector(),
                      const SizedBox(height: 12),
                      if (_kategori.isEmpty)
                        const ModernCard(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 28),
                            child: Center(
                              child: Text(
                                'Belum ada data analisis kategori untuk rombel ini.',
                                style: TextStyle(color: AppTheme.muted),
                              ),
                            ),
                          ),
                        )
                      else ...[
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _filterChip(
                                  'semua', 'Semua (${_kategori.length})'),
                              const SizedBox(width: 8),
                              _filterChip('kuat', 'Kuat ($kuatCount)'),
                              const SizedBox(width: 8),
                              _filterChip('sedang', 'Sedang ($sedangCount)'),
                              const SizedBox(width: 8),
                              _filterChip('lemah', 'Lemah ($lemahCount)'),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        ...filtered.map(_buildCategoryCard),
                      ],
                    ],
                  ),
                ),
    );
  }

  Widget _buildSummaryHero({
    required int totalKategori,
    required int kuat,
    required int sedang,
    required int lemah,
    required double avgRasio,
  }) {
    return HeroAuroraCard(
      gradient: AppTheme.deltaGradient,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kekuatan Kategori Soal',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Ambang: Kuat ≥75% • Sedang ≥50% • Lemah <50%',
                      style: TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$_pesertaCount Peserta',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _kpiBox('Kategori', '$totalKategori'),
              const SizedBox(width: 8),
              _kpiBox('Kuat', '$kuat'),
              const SizedBox(width: 8),
              _kpiBox('Sedang', '$sedang'),
              const SizedBox(width: 8),
              _kpiBox('Lemah', '$lemah'),
              const SizedBox(width: 8),
              _kpiBox('Rata²', '${_fmtNum(avgRasio)}%'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kpiBox(String label, String value) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _buildRombelSelector() {
    final items = ['semua', ..._daftarRombel];
    final current = items.contains(_selectedRombel) ? _selectedRombel : 'semua';
    return DropdownButtonFormField<String>(
      key: ValueKey('analisis_rombel_$current'),
      initialValue: current,
      decoration: InputDecoration(
        labelText: 'Filter Rombel (${_daftarRombel.length})',
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppTheme.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppTheme.cardBorder),
        ),
      ),
      items: items
          .map(
            (r) => DropdownMenuItem<String>(
              value: r,
              child: Text(r == 'semua' ? 'Semua Rombel' : r),
            ),
          )
          .toList(),
      onChanged: (v) {
        if (v == null || v == _selectedRombel) return;
        setState(() => _selectedRombel = v);
        _load();
      },
    );
  }

  Widget _filterChip(String value, String label) {
    final selected = _tingkatFilter == value;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: () => setState(() => _tingkatFilter = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppTheme.primary : AppTheme.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppTheme.ink,
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryCard(Map<String, dynamic> k) {
    final eid = safeJsonInt(k['exam_id']);
    final nama = (k['nama'] ?? k['kategori'] ?? 'Bank soal #$eid').toString();
    final mapel = (k['mapel'] ?? '').toString();
    final soal = safeJsonInt(k['soal']);
    final peserta = safeJsonInt(k['peserta']);
    final rasio = _numVal(k['rasio']);
    final benarPenuh = _fmtNum(k['benar_penuh']);
    final kosong = _fmtNum(k['kosong']);
    final tingkat = (k['tingkat'] ?? 'sedang').toString();
    final dataSedikit = k['data_sedikit'] == true;
    final warna = _tingkatColor(tingkat);

    final isOpen = _expandedExamId == eid;
    final cacheKey = '$_selectedRombel:$eid';
    final butirList = _butirCache[cacheKey] ?? const [];
    final butirBusy = _butirLoading.contains(cacheKey);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ModernCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _toggleExam(eid),
              child: Padding(
                padding: const EdgeInsets.all(14),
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
                              if (mapel.isNotEmpty) ...[
                                Text(
                                  mapel,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.indigo,
                                  ),
                                ),
                                const SizedBox(height: 2),
                              ],
                              Text(
                                nama,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: AppTheme.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: warna.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: warna.withValues(alpha: 0.35)),
                          ),
                          child: Column(
                            children: [
                              Text(
                                '${_fmtNum(rasio)}%',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                  color: warna,
                                ),
                              ),
                              Text(
                                tingkat.toUpperCase(),
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 9,
                                  color: warna,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          isOpen
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: AppTheme.muted,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (rasio / 100).clamp(0.0, 1.0),
                        minHeight: 5,
                        backgroundColor: const Color(0xFFF1F5F9),
                        valueColor: AlwaysStoppedAnimation<Color>(warna),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        Text(
                          '$soal soal • $peserta peserta',
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.ink),
                        ),
                        Text(
                          'Benar penuh $benarPenuh% • Kosong $kosong%',
                          style: const TextStyle(
                              fontSize: 11.5, color: AppTheme.muted),
                        ),
                        if (dataSedikit)
                          const Text(
                            '• Data sedikit (<5)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.accentAmber,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (isOpen) ...[
              const Divider(height: 1, color: AppTheme.cardBorder),
              if (butirBusy)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (butirList.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'Belum ada rincian butir soal untuk kategori ini.',
                    style: TextStyle(fontSize: 12, color: AppTheme.muted),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(
                    children: butirList.asMap().entries.map((entry) {
                      return _buildButirCard(entry.key, entry.value);
                    }).toList(),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildButirCard(int index, Map<String, dynamic> b) {
    final qid = safeJsonInt(b['question_id'] ?? b['id']);
    final qOpen = _expandedQuestionId == qid;
    final qKey = '$_selectedRombel:$qid';
    final siswaList = _siswaCache[qKey] ?? const [];
    final siswaBusy = _siswaLoading.contains(qKey);

    final rasio = _numVal(b['rasio']);
    final tingkat = (b['tingkat'] ?? 'sedang').toString();
    final warna = _tingkatColor(tingkat);
    final opsi = safeJsonMapList(b['opsi']);
    final pertanyaan = (b['pertanyaan'] ?? '').toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _toggleQuestion(qid),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: warna.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Butir #${index + 1} • ${_fmtNum(rasio)}%',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: warna,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Benar ${_fmtNum(b['benar_penuh'])}% • Kosong ${_fmtNum(b['kosong'])}%',
                        style: const TextStyle(
                            fontSize: 10.5, color: AppTheme.muted),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        qOpen
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: AppTheme.muted,
                      ),
                    ],
                  ),
                  if (pertanyaan.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      pertanyaan,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.ink,
                      ),
                    ),
                  ],
                  if (opsi.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ...opsi.map((o) {
                      final kunci = o['kunci'] == true;
                      final persen = _fmtNum(o['persen']);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Icon(
                              kunci
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              size: 13,
                              color: kunci ? AppTheme.emerald : AppTheme.muted,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                (o['teks'] ?? '-').toString(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: kunci
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: kunci
                                      ? AppTheme.emerald
                                      : AppTheme.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '$persen%',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: kunci ? AppTheme.emerald : AppTheme.muted,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
          if (qOpen) ...[
            const Divider(height: 1, color: AppTheme.cardBorder),
            Padding(
              padding: const EdgeInsets.all(10),
              child: siswaBusy
                  ? const Center(child: CircularProgressIndicator())
                  : _buildSiswaDistribution(siswaList),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSiswaDistribution(List<Map<String, dynamic>> siswaList) {
    if (siswaList.isEmpty) {
      return const Text(
        'Belum ada jawaban siswa untuk butir ini.',
        style: TextStyle(fontSize: 11.5, color: AppTheme.muted),
      );
    }

    final groups = <({String label, String status, Color color})>[
      (label: 'Benar', status: 'benar', color: AppTheme.emerald),
      (label: 'Sebagian', status: 'sebagian', color: AppTheme.accentAmber),
      (label: 'Salah', status: 'salah', color: const Color(0xFFDC2626)),
      (label: 'Kosong', status: 'kosong', color: AppTheme.muted),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: groups.map((g) {
        final items =
            siswaList.where((s) => s['status'] == g.status).toList();
        if (items.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${g.label} (${items.length})',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: g.color,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: items
                    .map(
                      (x) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: g.color.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          '${x['nama'] ?? '-'}${x['kelas'] != null ? ' (${x['kelas']})' : ''}',
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppTheme.ink,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
