import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/sismik_repository.dart';
import 'guru_penilaian_modals.dart';

class GuruPenilaianScreen extends ConsumerStatefulWidget {
  const GuruPenilaianScreen({super.key});

  @override
  ConsumerState<GuruPenilaianScreen> createState() =>
      _GuruPenilaianScreenState();
}

class _GuruPenilaianScreenState extends ConsumerState<GuruPenilaianScreen> {
  List<Map<String, dynamic>> _mapelList = [];
  List<Map<String, dynamic>> _rombelList = [];
  List<Map<String, dynamic>> _siswaData = [];

  Map<String, dynamic>? _selectedMapel;
  Map<String, dynamic>? _selectedRombel;
  String _tahunPelajaran = '';
  String _semester = '';
  String _minDate = '2025-07-01';
  String _maxDate = '2027-06-30';
  String _namaRombel = '';
  int _totalSiswa = 0;
  int _sudahDinilai = 0;
  int _belumDinilai = 0;

  String _searchQuery = '';
  String _statusFilter = 'all'; // all | sudah | belum
  final _searchCtrl = TextEditingController();
  final Set<String> _expandedKeys = {};

  bool _loading = true;
  bool _loadingRombel = false;
  bool _loadingData = false;

  String _studentKey(Map<String, dynamic> siswa) =>
      '${siswa['siswa_id'] ?? siswa['id'] ?? siswa['nisn'] ?? siswa['nama'] ?? ''}';

  @override
  void initState() {
    super.initState();
    _loadMapel();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMapel() async {
    try {
      final res =
          await ref.read(sismikRepositoryProvider).fetchLihatNilaiSelector();
      final list = (res.data['mapel_list'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _mapelList = list;
          _tahunPelajaran = res.data['tahun_pelajaran']?.toString() ?? '';
          _semester = res.data['semester']?.toString() ?? '';
          _minDate = res.data['min_date']?.toString() ?? _minDate;
          _maxDate = res.data['max_date']?.toString() ?? _maxDate;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat mata pelajaran: $e')),
        );
      }
    }
  }

  Future<void> _loadRombel(Map<String, dynamic> mapel) async {
    setState(() {
      _selectedMapel = mapel;
      _selectedRombel = null;
      _rombelList = [];
      _siswaData = [];
      _expandedKeys.clear();
      _loadingRombel = true;
      _totalSiswa = 0;
      _sudahDinilai = 0;
      _belumDinilai = 0;
    });
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .fetchLihatNilaiRombel(mapel['id']);
      final list = (res.data['rombel_list'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _rombelList = list;
          _loadingRombel = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingRombel = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat rombel: $e')),
        );
      }
    }
  }

  Future<void> _loadData() async {
    if (_selectedMapel == null || _selectedRombel == null) return;
    setState(() => _loadingData = true);
    try {
      final idRombel = _selectedRombel!['id'];
      final tipeRombel =
          _selectedRombel!['tipe_rombel']?.toString() ?? 'reguler';
      final mapelName = _selectedMapel!['nama_mapel']?.toString() ?? '';

      final res = await ref.read(sismikRepositoryProvider).fetchLihatNilaiData(
            idRombel: idRombel,
            mapel: mapelName,
            tipeRombel: tipeRombel,
          );
      final list = (res.data['data'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _siswaData = list;
          _namaRombel = res.data['nama_rombel']?.toString() ??
              _selectedRombel!['nama_rombel']?.toString() ??
              '';
          _totalSiswa =
              int.tryParse(res.data['total_siswa']?.toString() ?? '') ??
                  list.length;
          _sudahDinilai =
              int.tryParse(res.data['siswa_sudah_dinilai']?.toString() ?? '') ??
                  0;
          _belumDinilai =
              int.tryParse(res.data['siswa_belum_dinilai']?.toString() ?? '') ??
                  0;
          _tahunPelajaran =
              res.data['tahun_pelajaran']?.toString() ?? _tahunPelajaran;
          _semester = res.data['semester']?.toString() ?? _semester;
          _minDate = res.data['min_date']?.toString() ?? _minDate;
          _maxDate = res.data['max_date']?.toString() ?? _maxDate;
          _loadingData = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingData = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat nilai siswa: $e')),
        );
      }
    }
  }

  Future<void> _openInputPenilaian() async {
    if (_selectedMapel == null || _selectedRombel == null) return;
    final tipeRombel =
        _selectedRombel!['tipe_rombel']?.toString() ?? 'reguler';
    final mapelName = _selectedMapel!['nama_mapel']?.toString() ?? '';
    final rombelLabel = _namaRombel.isNotEmpty
        ? _namaRombel
        : (_selectedRombel!['nama_rombel']?.toString() ?? '');
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => GuruInputPenilaianPage(
          idRombel: _selectedRombel!['id'],
          namaRombel: rombelLabel,
          tipeRombel: tipeRombel,
          mapel: mapelName,
          minDate: _minDate,
          maxDate: _maxDate,
        ),
      ),
    );
    if (changed == true) {
      await _loadData();
    }
  }

  Future<void> _openSesiManager({required bool isEdit}) async {
    if (_selectedMapel == null || _selectedRombel == null) return;
    final tipeRombel =
        _selectedRombel!['tipe_rombel']?.toString() ?? 'reguler';
    final mapelName = _selectedMapel!['nama_mapel']?.toString() ?? '';
    final rombelLabel = _namaRombel.isNotEmpty
        ? _namaRombel
        : (_selectedRombel!['nama_rombel']?.toString() ?? '');
    await showSesiNilaiSheet(
      context: context,
      ref: ref,
      idRombel: _selectedRombel!['id'],
      namaRombel: rombelLabel,
      tipeRombel: tipeRombel,
      mapel: mapelName,
      minDate: _minDate,
      maxDate: _maxDate,
      isEditMode: isEdit,
      onChanged: () {
        if (mounted) _loadData();
      },
    );
  }

  Future<void> _openTambahEditNilai(
    Map<String, dynamic> siswa, {
    Map<String, dynamic>? existingNilai,
  }) async {
    if (_selectedMapel == null || _selectedRombel == null) return;
    final mapelName = _selectedMapel!['nama_mapel']?.toString() ?? '';
    final rombelLabel = _namaRombel.isNotEmpty
        ? _namaRombel
        : (_selectedRombel!['nama_rombel']?.toString() ?? '');
    final saved = await showTambahEditNilaiSheet(
      context: context,
      ref: ref,
      siswa: siswa,
      mapel: mapelName,
      namaRombel: rombelLabel,
      minDate: _minDate,
      maxDate: _maxDate,
      existingNilai: existingNilai,
    );
    if (saved == true) {
      await _loadData();
    }
  }

  Future<void> _deleteSingleNilai(
    Map<String, dynamic> siswa,
    Map<String, dynamic> nilaiItem,
  ) async {
    final id = int.tryParse(nilaiItem['id']?.toString() ?? '');
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ID nilai tidak ditemukan.')),
      );
      return;
    }

    final nama = siswa['nama']?.toString() ?? 'siswa ini';
    final tgl = nilaiItem['tanggal_formatted']?.toString() ??
        nilaiItem['tanggal']?.toString() ??
        '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Nilai', style: TextStyle(fontSize: 15)),
        content: Text(
          'Yakin ingin menghapus nilai $nama pada tanggal $tgl?',
          style: const TextStyle(fontSize: 12.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await ref.read(sismikRepositoryProvider).deleteNilai(id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nilai berhasil dihapus.')),
        );
      }
      await _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus nilai: $e')),
        );
      }
    }
  }

  void _showPhotoPreview(Map<String, dynamic> siswa) {
    final fotoExists = siswa['foto_exists'] == true;
    final fotoPath = siswa['foto_path']?.toString() ?? '';
    if (!fotoExists || fotoPath.isEmpty) return;

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(
                  fotoPath,
                  height: 240,
                  width: 240,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(
                    height: 160,
                    child: Center(
                      child: Icon(Icons.broken_image_outlined, size: 40),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                siswa['nama']?.toString() ?? '-',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                ),
                textAlign: TextAlign.center,
              ),
              Text(
                'NISN: ${siswa['nisn'] ?? '-'}',
                style: const TextStyle(fontSize: 11, color: AppTheme.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Map<String, dynamic>> get _filteredSiswa {
    final q = _searchQuery.trim().toLowerCase();
    return _siswaData.where((s) {
      final sudah = s['sudah_dinilai'] == true ||
          ((s['nilai'] as List?)?.isNotEmpty ?? false);
      if (_statusFilter == 'sudah' && !sudah) return false;
      if (_statusFilter == 'belum' && sudah) return false;
      if (q.isEmpty) return true;
      final nama = (s['nama'] ?? '').toString().toLowerCase();
      final nisn = (s['nisn'] ?? '').toString().toLowerCase();
      final nis = (s['nis'] ?? '').toString().toLowerCase();
      return nama.contains(q) || nisn.contains(q) || nis.contains(q);
    }).toList();
  }

  Color _scoreBadgeColor(dynamic raw) {
    final val = double.tryParse(raw?.toString() ?? '') ?? 0;
    if (val >= 85) return const Color(0xFF059669);
    if (val >= 75) return const Color(0xFF0284C7);
    return const Color(0xFFD97706);
  }

  @override
  Widget build(BuildContext context) {
    final ready = _selectedMapel != null && _selectedRombel != null;
    final filtered = _filteredSiswa;

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Penilaian Proses Guru',
        subtitle: _tahunPelajaran.isNotEmpty
            ? 'TP $_tahunPelajaran · Semester $_semester'
            : 'Daftar Nilai & Kelola Sesi Kelas',
        gradient: AppTheme.sismikGradient,
        actions: [
          if (ready)
            AuroraGlassIconButton(
              icon: Icons.refresh_rounded,
              tooltip: 'Muat Ulang Nilai',
              onPressed: _loadingData ? null : _loadData,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ResponsiveBodyFrame(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
                children: [
                  _buildSelectorCard(),
                  if (ready) ...[
                    const SizedBox(height: 11),
                    _buildActionButtonsRow(),
                    const SizedBox(height: 14),
                    _buildDaftarHeader(filtered.length),
                    const SizedBox(height: 9),
                    _buildFilterRow(),
                    const SizedBox(height: 12),
                  ],
                  if (_loadingData)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 42),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (!ready)
                    _buildEmptyPrompt()
                  else if (filtered.isEmpty)
                    _buildNoStudentState()
                  else
                    ...filtered.map(_buildStudentAuroraCard),
                ],
              ),
            ),
    );
  }

  Widget _buildSelectorCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF0891B2).withValues(alpha: 0.2)),
        boxShadow: AppTheme.softShadow(const Color(0xFF0891B2)),
      ),
      child: Column(
        children: [
          AuroraPickerField<Map<String, dynamic>>(
            label: 'Mata Pelajaran',
            valueText: _selectedMapel?['nama_mapel']?.toString(),
            placeholder: 'Pilih Mata Pelajaran',
            prefixIcon: Icons.menu_book_rounded,
            accentColor: const Color(0xFF0891B2),
            currentValue: _selectedMapel,
            modalTitle: 'Pilih Mata Pelajaran',
            modalSubtitle: 'Pilih mapel untuk melihat atau menginput penilaian',
            compact: true,
            options: _mapelList
                .map(
                  (m) => AuroraPickerOption<Map<String, dynamic>>(
                    value: m,
                    label: m['nama_mapel']?.toString() ?? '-',
                    icon: Icons.menu_book_rounded,
                    accentColor: const Color(0xFF0891B2),
                  ),
                )
                .toList(),
            onSelected: _loadRombel,
          ),
          const SizedBox(height: 8),
          AuroraPickerField<Map<String, dynamic>>(
            label: _loadingRombel ? 'Memuat Rombel...' : 'Rombel / Kelas',
            valueText: _selectedRombel?['nama_rombel']?.toString(),
            placeholder: 'Pilih Rombel / Kelas',
            prefixIcon: Icons.groups_rounded,
            accentColor: const Color(0xFF059669),
            currentValue: _selectedRombel,
            modalTitle: 'Pilih Rombel / Kelas',
            modalSubtitle: _selectedMapel?['nama_mapel']?.toString(),
            compact: true,
            enabled: !_loadingRombel,
            options: _rombelList
                .map(
                  (r) => AuroraPickerOption<Map<String, dynamic>>(
                    value: r,
                    label: r['nama_rombel']?.toString() ?? '-',
                    icon: Icons.groups_rounded,
                    accentColor: const Color(0xFF059669),
                  ),
                )
                .toList(),
            onSelected: (v) {
              setState(() => _selectedRombel = v);
              _loadData();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtonsRow() {
    return Row(
      children: [
        Expanded(
          child: _ActionPillButton(
            icon: Icons.edit_note_rounded,
            label: 'Input Nilai',
            colors: const [Color(0xFF059669), Color(0xFF0D9488)],
            onTap: _openInputPenilaian,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: _ActionPillButton(
            icon: Icons.tune_rounded,
            label: 'Edit Sesi',
            colors: const [Color(0xFF1D4ED8), Color(0xFF0284C7)],
            onTap: () => _openSesiManager(isEdit: true),
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: _ActionPillButton(
            icon: Icons.delete_sweep_rounded,
            label: 'Hapus Sesi',
            colors: const [Color(0xFFDC2626), Color(0xFFB91C1C)],
            onTap: () => _openSesiManager(isEdit: false),
          ),
        ),
      ],
    );
  }

  Widget _buildDaftarHeader(int shownCount) {
    final allExpanded =
        _siswaData.isNotEmpty && _expandedKeys.length >= _siswaData.length;
    return ModernSectionHeader(
      title: 'Daftar Nilai Siswa',
      subtitle: _namaRombel.isNotEmpty
          ? '$_namaRombel · ${_selectedMapel?['nama_mapel'] ?? ''}'
          : null,
      accentColor: const Color(0xFF0284C7),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_siswaData.isNotEmpty) ...[
            InkWell(
              onTap: () {
                setState(() {
                  if (allExpanded) {
                    _expandedKeys.clear();
                  } else {
                    for (final s in _siswaData) {
                      _expandedKeys.add(_studentKey(s));
                    }
                  }
                });
              },
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.28),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      allExpanded
                          ? Icons.unfold_less_rounded
                          : Icons.unfold_more_rounded,
                      size: 13,
                      color: const Color(0xFF0369A1),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      allExpanded ? 'Tutup' : 'Buka Semua',
                      style: const TextStyle(
                        fontSize: 9.2,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0369A1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFE0F2FE), Color(0xFFCCFBF1)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFF0891B2).withValues(alpha: 0.25),
              ),
            ),
            child: Text(
              '$shownCount Siswa',
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0E7490),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterRow() {
    return Column(
      children: [
        TextField(
          controller: _searchCtrl,
          onChanged: (v) => setState(() => _searchQuery = v),
          decoration: InputDecoration(
            hintText: 'Cari nama, NIS, atau NISN siswa...',
            prefixIcon: const Icon(Icons.search_rounded, size: 17),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear_rounded, size: 16),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _searchQuery = '');
                    },
                  )
                : null,
            isDense: true,
          ),
          style: const TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _FilterChipPill(
              label: 'Semua ($_totalSiswa)',
              active: _statusFilter == 'all',
              activeColor: const Color(0xFF0F4C81),
              onTap: () => setState(() => _statusFilter = 'all'),
            ),
            const SizedBox(width: 6),
            _FilterChipPill(
              label: 'Sudah Dinilai ($_sudahDinilai)',
              active: _statusFilter == 'sudah',
              activeColor: const Color(0xFF0891B2),
              onTap: () => setState(() => _statusFilter = 'sudah'),
            ),
            const SizedBox(width: 6),
            _FilterChipPill(
              label: 'Belum ($_belumDinilai)',
              active: _statusFilter == 'belum',
              activeColor: const Color(0xFFD97706),
              onTap: () => setState(() => _statusFilter = 'belum'),
            ),
          ],
        ),
      ],
    );
  }

  /// Kartu Penilaian Proses tiap siswa bernuansa Aurora Glass (Collapsible per siswa)
  Widget _buildStudentAuroraCard(Map<String, dynamic> siswa) {
    final nilaiList = (siswa['nilai'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final sudahDinilai = siswa['sudah_dinilai'] == true || nilaiList.isNotEmpty;
    final fotoExists = siswa['foto_exists'] == true;
    final fotoPath = siswa['foto_path']?.toString() ?? '';
    final initials = siswa['initials']?.toString() ??
        ((siswa['nama']?.toString() ?? '?').isNotEmpty
            ? siswa['nama'].toString()[0].toUpperCase()
            : '?');
    final key = _studentKey(siswa);
    final isExpanded = _expandedKeys.contains(key);

    final cardTint =
        sudahDinilai ? const Color(0xFF0284C7) : const Color(0xFF475569);
    final headerColors = sudahDinilai
        ? const [Color(0xFF0A2E52), Color(0xFF0F4C81), Color(0xFF0891B2)]
        : const [Color(0xFF1E293B), Color(0xFF334155), Color(0xFF475569)];

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: sudahDinilai
              ? const [Color(0xFFFFFFFF), Color(0xFFF4FAFF)]
              : const [Color(0xFFFFFFFF), Color(0xFFF8FAFC)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: cardTint.withValues(alpha: sudahDinilai ? 0.24 : 0.2),
        ),
        boxShadow: AppTheme.softShadow(cardTint),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Aurora Glass Student Header Banner (tap to collapse/expand)
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                setState(() {
                  if (isExpanded) {
                    _expandedKeys.remove(key);
                  } else {
                    _expandedKeys.add(key);
                  }
                });
              },
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: headerColors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    const Positioned.fill(
                      child: CustomPaint(painter: AuroraBackdropPainter()),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 9,
                      ),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () => _showPhotoPreview(siswa),
                            child: Container(
                              padding: const EdgeInsets.all(1.5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: 0.22),
                              ),
                              child: PenilaianStudentAvatar(
                                fotoExists: fotoExists,
                                fotoPath: fotoPath,
                                initials: initials,
                                size: 33,
                              ),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  siswa['nama']?.toString() ?? '-',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11.4,
                                    letterSpacing: -0.2,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 1.5),
                                Text(
                                  sudahDinilai
                                      ? 'NISN ${siswa['nisn'] ?? '-'} · ${nilaiList.length} sesi · Rata ${formatStatNilai(siswa['avg_nilai'])}'
                                      : 'NISN ${siswa['nisn'] ?? '-'} · Belum ada nilai',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.85),
                                    fontSize: 9.2,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.28),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: sudahDinilai
                                        ? const Color(0xFF6EE7B7)
                                        : const Color(0xFFFCD34D),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  sudahDinilai ? 'Sudah' : 'Belum',
                                  style: const TextStyle(
                                    fontSize: 8.8,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            isExpanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            color: Colors.white.withValues(alpha: 0.9),
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Collapsible Detail Section
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 180),
            crossFadeState: isExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox.shrink(),
            secondChild: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (sudahDinilai)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFF0284C7).withValues(alpha: 0.05),
                          const Color(0xFF0D9488).withValues(alpha: 0.04),
                        ],
                      ),
                      border: Border(
                        bottom: BorderSide(
                          color: const Color(0xFF0284C7).withValues(
                            alpha: 0.12,
                          ),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _AuroraStatTile(
                            icon: Icons.show_chart_rounded,
                            colors: const [
                              Color(0xFF2563EB),
                              Color(0xFF0284C7),
                            ],
                            value: formatStatNilai(siswa['avg_nilai']),
                            label: 'RATA-RATA',
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: _AuroraStatTile(
                            icon: Icons.arrow_upward_rounded,
                            colors: const [
                              Color(0xFF059669),
                              Color(0xFF0D9488),
                            ],
                            value: formatStatNilai(siswa['max_nilai']),
                            label: 'TERTINGGI',
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: _AuroraStatTile(
                            icon: Icons.arrow_downward_rounded,
                            colors: const [
                              Color(0xFFD97706),
                              Color(0xFFF59E0B),
                            ],
                            value: formatStatNilai(siswa['min_nilai']),
                            label: 'TERENDAH',
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF8FAFC),
                      border: Border(
                        bottom: BorderSide(color: AppTheme.cardBorder),
                      ),
                    ),
                    child: const Column(
                      children: [
                        Icon(
                          Icons.bar_chart_rounded,
                          size: 19,
                          color: Color(0xFF94A3B8),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Belum ada sesi penilaian tercatat',
                          style: TextStyle(fontSize: 9.8, color: AppTheme.muted),
                        ),
                      ],
                    ),
                  ),

                // Riwayat Penilaian (N sesi) — Glass Detail Cards
                if (nilaiList.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 9, 10, 3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0284C7).withValues(
                                  alpha: 0.1,
                                ),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Icon(
                                Icons.history_rounded,
                                size: 12,
                                color: Color(0xFF0284C7),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'Riwayat Penilaian',
                                style: TextStyle(
                                  fontSize: 10.6,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.ink,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE0F2FE),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${nilaiList.length} sesi',
                                style: const TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0369A1),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 225),
                          child: Scrollbar(
                            thumbVisibility: nilaiList.length > 2,
                            child: ListView.separated(
                              shrinkWrap: true,
                              physics: nilaiList.length > 2
                                  ? const ClampingScrollPhysics()
                                  : const NeverScrollableScrollPhysics(),
                              itemCount: nilaiList.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 6),
                              itemBuilder: (_, idx) =>
                                  _buildAuroraSessionItem(siswa, nilaiList[idx]),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Footer Button: + Tambah Nilai
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0F4C81), Color(0xFF0891B2)],
                      ),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0891B2).withValues(alpha: 0.22),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _openTambahEditNilai(siswa),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8.5),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_rounded, size: 15, color: Colors.white),
                              SizedBox(width: 4),
                              Text(
                                'Tambah Nilai Siswa',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.8,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAuroraSessionItem(
    Map<String, dynamic> siswa,
    Map<String, dynamic> item,
  ) {
    final tgl = item['tanggal_formatted']?.toString() ??
        item['tanggal']?.toString() ??
        '-';
    final materi = item['materi']?.toString() ?? '';
    final ket = item['keterangan']?.toString() ?? '';
    final dibuat = item['dibuat']?.toString() ?? '';
    final percobaan = item['percobaan_ke'];
    final scoreColor = _scoreBadgeColor(item['nilai']);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF0284C7).withValues(alpha: 0.16),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0284C7).withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [scoreColor, const Color(0xFF0891B2)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _MiniGlassActionBtn(
                          icon: Icons.edit_rounded,
                          color: const Color(0xFFD97706),
                          onTap: () => _openTambahEditNilai(
                            siswa,
                            existingNilai: item,
                          ),
                        ),
                        const SizedBox(width: 5),
                        _MiniGlassActionBtn(
                          icon: Icons.delete_outline_rounded,
                          color: const Color(0xFFDC2626),
                          onTap: () => _deleteSingleNilai(siswa, item),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Wrap(
                            spacing: 5,
                            runSpacing: 3,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                tgl,
                                style: const TextStyle(
                                  fontSize: 10.2,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F4C81),
                                ),
                              ),
                              if (percobaan != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5.5,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE0F2FE),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'Percobaan ke-$percobaan',
                                    style: const TextStyle(
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0369A1),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: scoreColor.withValues(alpha: 0.11),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: scoreColor.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Text(
                            formatDetailNilai(item['nilai']),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: scoreColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (materi.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 1.5),
                            child: Icon(
                              Icons.menu_book_rounded,
                              size: 11,
                              color: Color(0xFF0284C7),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              materi,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.ink,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (ket.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          ket,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.muted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    if (dibuat.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time_rounded,
                            size: 10,
                            color: Color(0xFF94A3B8),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              dibuat,
                              style: const TextStyle(
                                fontSize: 8.6,
                                color: Color(0xFF94A3B8),
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyPrompt() {
    return const Padding(
      padding: EdgeInsets.only(top: 12),
      child: EmptyModernState(
        icon: Icons.fact_check_outlined,
        title: 'Pilih Mata Pelajaran & Rombel',
        subtitle:
            'Daftar nilai siswa dan pengelolaan sesi akan langsung tampil setelah rombel dipilih.',
        color: AppTheme.emerald,
      ),
    );
  }

  Widget _buildNoStudentState() {
    return const Padding(
      padding: EdgeInsets.only(top: 12),
      child: EmptyModernState(
        icon: Icons.person_search_rounded,
        title: 'Tidak Ada Siswa Sesuai Filter',
        subtitle: 'Coba ubah kata kunci pencarian atau filter status penilaian.',
        color: AppTheme.primary,
      ),
    );
  }
}

class _AuroraStatTile extends StatelessWidget {
  const _AuroraStatTile({
    required this.icon,
    required this.colors,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final List<Color> colors;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.first.withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(
            color: colors.first.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: colors),
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: colors.first.withValues(alpha: 0.25),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(icon, size: 14.5, color: Colors.white),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              fontSize: 11.8,
              fontWeight: FontWeight.w800,
              color: AppTheme.ink,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            style: const TextStyle(
              fontSize: 7.8,
              fontWeight: FontWeight.w700,
              color: AppTheme.muted,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniGlassActionBtn extends StatelessWidget {
  const _MiniGlassActionBtn({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: color.withValues(alpha: 0.26)),
        ),
        child: Icon(icon, size: 14, color: color),
      ),
    );
  }
}

class _ActionPillButton extends StatelessWidget {
  const _ActionPillButton({
    required this.icon,
    required this.label,
    required this.colors,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8.5),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(11),
          boxShadow: [
            BoxShadow(
              color: colors.first.withValues(alpha: 0.28),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: Colors.white),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.8,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.active,
    required this.activeColor,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? activeColor : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? activeColor : AppTheme.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }
}
