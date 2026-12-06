import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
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

  bool _loading = true;
  bool _loadingRombel = false;
  bool _loadingData = false;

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
    final rombelLabel =
        _namaRombel.isNotEmpty ? _namaRombel : (_selectedRombel!['nama_rombel']?.toString() ?? '');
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
    final rombelLabel =
        _namaRombel.isNotEmpty ? _namaRombel : (_selectedRombel!['nama_rombel']?.toString() ?? '');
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
    final rombelLabel =
        _namaRombel.isNotEmpty ? _namaRombel : (_selectedRombel!['nama_rombel']?.toString() ?? '');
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  fotoPath,
                  height: 240,
                  width: 240,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(
                    height: 160,
                    child: Center(child: Icon(Icons.broken_image_outlined, size: 40)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                siswa['nama']?.toString() ?? '-',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                textAlign: TextAlign.center,
              ),
              Text(
                'NISN: ${siswa['nisn'] ?? '-'}',
                style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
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

  @override
  Widget build(BuildContext context) {
    final ready = _selectedMapel != null && _selectedRombel != null;
    final filtered = _filteredSiswa;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Penilaian Proses'),
            if (_tahunPelajaran.isNotEmpty)
              Text(
                '$_tahunPelajaran · Semester $_semester',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF64748B),
                ),
              ),
          ],
        ),
        actions: [
          if (ready)
            IconButton(
              tooltip: 'Muat Ulang Nilai',
              icon: const Icon(Icons.refresh_rounded, size: 20),
              onPressed: _loadingData ? null : _loadData,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
              children: [
                _buildSelectorCard(),
                if (ready) ...[
                  const SizedBox(height: 10),
                  _buildActionButtonsRow(),
                  const SizedBox(height: 12),
                  _buildDaftarHeader(filtered.length),
                  const SizedBox(height: 8),
                  _buildFilterRow(),
                  const SizedBox(height: 10),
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
                  ...filtered.map(_buildStudentCard),
              ],
            ),
    );
  }

  Widget _buildSelectorCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Column(
        children: [
          DropdownButtonFormField<Map<String, dynamic>>(
            initialValue: _selectedMapel,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Mata Pelajaran',
              prefixIcon: Icon(Icons.menu_book_rounded, size: 17),
              isDense: true,
            ),
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A)),
            items: _mapelList
                .map(
                  (m) => DropdownMenuItem(
                    value: m,
                    child: Text(
                      m['nama_mapel']?.toString() ?? '-',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) _loadRombel(v);
            },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<Map<String, dynamic>>(
            key: ValueKey('rombel_${_selectedMapel?['id']}_${_rombelList.length}'),
            initialValue: _selectedRombel,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: _loadingRombel ? 'Memuat Rombel...' : 'Rombel / Kelas',
              prefixIcon: const Icon(Icons.groups_rounded, size: 17),
              isDense: true,
            ),
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A)),
            items: _rombelList
                .map(
                  (r) => DropdownMenuItem(
                    value: r,
                    child: Text(
                      r['nama_rombel']?.toString() ?? '-',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v == null) return;
              setState(() => _selectedRombel = v);
              _loadData();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtonsRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _ActionPillButton(
            icon: Icons.edit_note_rounded,
            label: 'Input Penilaian Kelas',
            colors: const [Color(0xFF22C55E), Color(0xFF16A34A)],
            onTap: _openInputPenilaian,
          ),
          const SizedBox(width: 8),
          _ActionPillButton(
            icon: Icons.tune_rounded,
            label: 'Edit Sesi Nilai',
            colors: const [Color(0xFF3B82F6), Color(0xFF2563EB)],
            onTap: () => _openSesiManager(isEdit: true),
          ),
          const SizedBox(width: 8),
          _ActionPillButton(
            icon: Icons.delete_sweep_rounded,
            label: 'Hapus Sesi Nilai',
            colors: const [Color(0xFFEF4444), Color(0xFFDC2626)],
            onTap: () => _openSesiManager(isEdit: false),
          ),
        ],
      ),
    );
  }

  Widget _buildDaftarHeader(int shownCount) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFF059669).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(
            Icons.school_rounded,
            size: 18,
            color: Color(0xFF059669),
          ),
        ),
        const SizedBox(width: 8),
        const Expanded(
          child: Text(
            'Daftar Nilai Siswa',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
              letterSpacing: -0.2,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFD1FAE5),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '$shownCount Siswa',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Color(0xFF059669),
            ),
          ),
        ),
      ],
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
              activeColor: AppTheme.primary,
              onTap: () => setState(() => _statusFilter = 'all'),
            ),
            const SizedBox(width: 6),
            _FilterChipPill(
              label: 'Sudah Dinilai ($_sudahDinilai)',
              active: _statusFilter == 'sudah',
              activeColor: const Color(0xFF059669),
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

  Widget _buildStudentCard(Map<String, dynamic> siswa) {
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

    final headerGradient = sudahDinilai
        ? const [Color(0xFF059669), Color(0xFF047857)]
        : const [Color(0xFF475569), Color(0xFF334155)];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Card (Hijau bila Sudah Dinilai, Abu gelap bila Belum Dinilai)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: headerGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _showPhotoPreview(siswa),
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
                        siswa['nama']?.toString() ?? '-',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'NISN: ${siswa['nisn'] ?? '-'}',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: sudahDinilai
                        ? const Color(0xFFD1FAE5)
                        : const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        sudahDinilai
                            ? Icons.check_circle_rounded
                            : Icons.schedule_rounded,
                        size: 12,
                        color: sudahDinilai
                            ? const Color(0xFF059669)
                            : const Color(0xFFD97706),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        sudahDinilai ? 'Sudah Dinilai' : 'Belum Dinilai',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: sudahDinilai
                              ? const Color(0xFF059669)
                              : const Color(0xFFD97706),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 3 Kotak Statistik (Rata-rata, Tertinggi, Terendah)
          if (sudahDinilai)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: const BoxDecoration(
                color: Color(0xFFF8FAFC),
                border: Border(
                  bottom: BorderSide(color: Color(0xFFE2E8F0)),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _StatMiniTile(
                      icon: Icons.show_chart_rounded,
                      iconColors: const [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
                      value: formatStatNilai(siswa['avg_nilai']),
                      label: 'RATA-RATA',
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: _StatMiniTile(
                      icon: Icons.arrow_upward_rounded,
                      iconColors: const [Color(0xFF10B981), Color(0xFF059669)],
                      value: formatStatNilai(siswa['max_nilai']),
                      label: 'TERTINGGI',
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: _StatMiniTile(
                      icon: Icons.arrow_downward_rounded,
                      iconColors: const [Color(0xFFF59E0B), Color(0xFFD97706)],
                      value: formatStatNilai(siswa['min_nilai']),
                      label: 'TERENDAH',
                    ),
                  ),
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(vertical: 16),
              color: const Color(0xFFF8FAFC),
              child: const Column(
                children: [
                  Icon(Icons.bar_chart_rounded, size: 22, color: Color(0xFF94A3B8)),
                  SizedBox(height: 4),
                  Text(
                    'Belum ada data nilai',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
                  ),
                ],
              ),
            ),

          // Riwayat Penilaian (N sesi)
          if (nilaiList.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.history_rounded,
                        size: 15,
                        color: Color(0xFF374151),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Riwayat Penilaian (${nilaiList.length} sesi)',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF374151),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 230),
                    child: Scrollbar(
                      thumbVisibility: nilaiList.length > 2,
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: nilaiList.length > 2
                            ? const ClampingScrollPhysics()
                            : const NeverScrollableScrollPhysics(),
                        itemCount: nilaiList.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 7),
                        itemBuilder: (_, idx) =>
                            _buildNilaiItemRow(siswa, nilaiList[idx]),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Tombol Footer: + Tambah Nilai
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: InkWell(
              onTap: () => _openTambahEditNilai(siswa),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_rounded, size: 16, color: Colors.white),
                    SizedBox(width: 5),
                    Text(
                      'Tambah Nilai',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNilaiItemRow(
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

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 3.5, color: const Color(0xFF10B981)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        InkWell(
                          onTap: () => _openTambahEditNilai(
                            siswa,
                            existingNilai: item,
                          ),
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF59E0B),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Icon(
                              Icons.edit_note_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        InkWell(
                          onTap: () => _deleteSingleNilai(siswa, item),
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Icon(
                              Icons.delete_outline_rounded,
                              size: 15,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Wrap(
                            spacing: 5,
                            runSpacing: 2,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                tgl,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF059669),
                                ),
                              ),
                              if (percobaan != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE0F2FE),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: const Color(0xFFBAE6FD),
                                    ),
                                  ),
                                  child: Text(
                                    'Percobaan ke-$percobaan',
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0369A1),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        RichText(
                          text: TextSpan(
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF6B7280),
                            ),
                            children: [
                              const TextSpan(text: 'Nilai: '),
                              TextSpan(
                                text: formatDetailNilai(item['nilai']),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF1F2937),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (materi.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        'Materi: $materi',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF475569),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (ket.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Ket: $ket',
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: Color(0xFF64748B),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (dibuat.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time_rounded,
                            size: 11.5,
                            color: Color(0xFF94A3B8),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              dibuat,
                              style: const TextStyle(
                                fontSize: 10,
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
    return Container(
      margin: const EdgeInsets.only(top: 18),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: const Column(
        children: [
          Icon(Icons.fact_check_outlined, size: 38, color: Color(0xFF94A3B8)),
          SizedBox(height: 10),
          Text(
            'Pilih Mata Pelajaran & Rombel',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF334155),
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Daftar nilai siswa dan pengelolaan sesi akan langsung tampil setelah rombel dipilih.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
          ),
        ],
      ),
    );
  }

  Widget _buildNoStudentState() {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: const Column(
        children: [
          Icon(Icons.person_search_rounded, size: 34, color: Color(0xFF94A3B8)),
          SizedBox(height: 8),
          Text(
            'Tidak ada siswa yang sesuai filter',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF475569),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatMiniTile extends StatelessWidget {
  const _StatMiniTile({
    required this.icon,
    required this.iconColors,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final List<Color> iconColors;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: iconColors),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(icon, size: 15, color: Colors.white),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            style: const TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
              letterSpacing: 0.3,
            ),
          ),
        ],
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
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(10),
          boxShadow: [
            BoxShadow(
              color: colors.first.withValues(alpha: 0.28),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: Colors.white),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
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
      child: Container(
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
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }
}
