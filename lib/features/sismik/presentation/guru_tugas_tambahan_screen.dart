import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/sismik_repository.dart';
import 'guru_bimbingan_ekskul_screens.dart';
import 'guru_piket_prestasi_talenta_screens.dart';
import 'guru_wali_kelas_screens.dart';

class GuruTugasTambahanScreen extends ConsumerStatefulWidget {
  const GuruTugasTambahanScreen({super.key});

  @override
  ConsumerState<GuruTugasTambahanScreen> createState() =>
      _GuruTugasTambahanScreenState();
}

class _GuruTugasTambahanScreenState
    extends ConsumerState<GuruTugasTambahanScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .fetchTugasTambahanOverview();
      if (!mounted) return;
      if (res['success'] != true) {
        setState(() {
          _error = res['message']?.toString() ?? 'Gagal memuat ringkasan tugas';
          _loading = false;
        });
        return;
      }
      setState(() {
        _data = res;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat tugas tambahan: $e';
        _loading = false;
      });
    }
  }

  Future<void> _pushAndReload(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final ekskulList = safeJsonMapList(_data['pembina_ekskul']);
    final waliKelasList = safeJsonMapList(_data['wali_kelas']);
    final guruWaliList = safeJsonMapList(_data['guru_wali']);
    final totalBimbingan = safeJsonInt(_data['total_siswa_bimbingan']);
    final piketHariIni = _data['piket_hari_ini'] == true;
    final piketTeam = safeJsonMapList(_data['semua_piket_hari_ini']);
    final piketJadwal = safeJsonMapList(_data['piket_kbm']);
    final ajangList = safeJsonMapList(_data['pembina_ajang_talenta']);
    final lainnyaList = safeJsonMapList(_data['tugas_lainnya']);
    final totalTugas = safeJsonInt(_data['total_tugas']);

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Tugas Tambahan Guru',
        subtitle: _data.isNotEmpty
            ? 'TP ${_data['tahun_pelajaran'] ?? ''} • ${_data['semester'] ?? ''}'
            : null,
        gradient: AppTheme.sismikGradient,
        actions: [
          AuroraGlassIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Muat Ulang',
            onPressed: _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? EmptyModernState(
                  icon: Icons.error_outline_rounded,
                  title: 'Gagal Memuat Tugas Tambahan',
                  subtitle: _error!,
                  action: FilledButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Coba Lagi'),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ResponsiveBodyFrame(
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        _buildHeroHeader(totalTugas),
                        const SizedBox(height: 14),
                        _buildKpiGrid(
                          ekskulList.length,
                          waliKelasList.length,
                          totalBimbingan,
                          lainnyaList.length + ajangList.length,
                        ),
                        const SizedBox(height: 18),
                        if (totalTugas == 0 && piketJadwal.isEmpty)
                          const EmptyModernState(
                            icon: Icons.work_off_outlined,
                            title: 'Belum Ada Tugas Tambahan',
                            subtitle:
                                'Anda belum memiliki penugasan tambahan pada periode aktif ini.',
                          ),
                        if (piketHariIni || piketJadwal.isNotEmpty) ...[
                          _buildPiketSection(
                              piketHariIni, piketTeam, piketJadwal),
                          const SizedBox(height: 18),
                        ],
                        if (ekskulList.isNotEmpty) ...[
                          const ModernSectionHeader(
                            title: 'Pembina Ekstrakurikuler',
                            subtitle:
                                'Kelola anggota, nilai ekstrakurikuler & prestasi',
                          ),
                          const SizedBox(height: 10),
                          for (final e in ekskulList) _buildEkskulCard(e),
                          const SizedBox(height: 10),
                        ],
                        if (waliKelasList.isNotEmpty) ...[
                          const ModernSectionHeader(
                            title: 'Wali Kelas',
                            subtitle:
                                'Anggota rombel, catatan wali, ketidakhadiran & prestasi',
                          ),
                          const SizedBox(height: 10),
                          for (final w in waliKelasList) _buildWaliCard(w),
                          const SizedBox(height: 10),
                        ],
                        if (totalBimbingan > 0) ...[
                          const ModernSectionHeader(
                            title: 'Guru Wali (Siswa Bimbingan)',
                            subtitle: 'Bimbingan akademik, karakter & ibadah',
                          ),
                          const SizedBox(height: 10),
                          _buildGuruWaliCard(guruWaliList, totalBimbingan),
                          const SizedBox(height: 18),
                        ],
                        if (ajangList.isNotEmpty) ...[
                          const ModernSectionHeader(
                            title: 'Pembina Ajang Talenta',
                            subtitle: 'Peserta & catatan prestasi ajang binaan',
                          ),
                          const SizedBox(height: 10),
                          for (final a in ajangList) _buildAjangCard(a),
                          const SizedBox(height: 10),
                        ],
                        if (lainnyaList.isNotEmpty) ...[
                          const ModernSectionHeader(
                            title: 'Tugas Tambahan & Koordinator Lainnya',
                            subtitle:
                                'Penugasan SK dan menu pengelolaan koordinator',
                          ),
                          const SizedBox(height: 10),
                          for (final l in lainnyaList) _buildLainnyaCard(l),
                        ],
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildHeroHeader(int totalTugas) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppTheme.sismikGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.softShadow(AppTheme.emerald),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.workspace_premium_rounded,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Ringkasan Tugas Tambahan',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'TP ${_data['tahun_pelajaran'] ?? '-'} • Semester ${_data['semester'] ?? '-'}',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Text(
                  '$totalTugas',
                  style: const TextStyle(
                    color: AppTheme.emerald,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
                const Text(
                  'Tugas',
                  style: TextStyle(
                    color: AppTheme.muted,
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiGrid(int ekskul, int wali, int bimbingan, int lain) {
    return Column(
      children: [
        Row(
          children: [
            _kpiTile('Pembina Ekskul', '$ekskul',
                Icons.sports_soccer_rounded, const Color(0xFF059669)),
            const SizedBox(width: 10),
            _kpiTile('Wali Kelas', '$wali', Icons.class_rounded,
                const Color(0xFF2563EB)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _kpiTile('Siswa Bimbingan', '$bimbingan',
                Icons.supervisor_account_rounded, const Color(0xFF7C3AED)),
            const SizedBox(width: 10),
            _kpiTile('Ajang & Lainnya', '$lain', Icons.stars_rounded,
                const Color(0xFFD97706)),
          ],
        ),
      ],
    );
  }

  Widget _kpiTile(String label, String val, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.22)),
          boxShadow: AppTheme.softShadow(color),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    val,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.ink,
                    ),
                  ),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.muted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPiketSection(
    bool piketHariIni,
    List<Map<String, dynamic>> team,
    List<Map<String, dynamic>> jadwal,
  ) {
    final hariList = jadwal.map((j) => j['hari']?.toString() ?? '').toList();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: piketHariIni
              ? const [Color(0xFFD97706), Color(0xFFB45309)]
              : const [Color(0xFF475569), Color(0xFF334155)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.softShadow(const Color(0xFFD97706)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.assignment_turned_in_rounded,
                  color: Colors.white, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      piketHariIni
                          ? 'Anda Bertugas Piket KBM Hari Ini'
                          : 'Jadwal Piket KBM Anda',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      piketHariIni
                          ? '${_data['hari_ini'] ?? ''}, ${_data['tanggal_efektif'] ?? ''}'
                          : 'Hari Tugas: ${hariList.join(', ')}',
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (piketHariIni && team.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in team)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: t['is_me'] == true
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${t['nama_guru'] ?? '-'}${t['is_me'] == true ? ' (ANDA)' : (t['tipe_guru'] == 'guru_bk' ? ' • BK' : '')}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: t['is_me'] == true
                            ? const Color(0xFFB45309)
                            : Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (piketHariIni) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _pushAndReload(const CatatanPiketScreen()),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFFB45309),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.edit_note_rounded),
                label: const Text(
                  'Buka Catatan Piket KBM',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEkskulCard(Map<String, dynamic> e) {
    final id = safeJsonInt(e['id']);
    final nama = e['nama']?.toString() ?? '-';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: AppTheme.softShadow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.emerald.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.sports_soccer_rounded,
                    color: AppTheme.emerald),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nama,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${e['posisi'] ?? 'Pembina'} • Semester ${e['semester'] ?? ''}',
                      style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.emerald,
                          fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pushAndReload(
                    AnggotaEkskulScreen(ekstraId: id, ekstraNama: nama),
                  ),
                  icon: const Icon(Icons.groups_rounded, size: 17),
                  label: Text('${safeJsonInt(e['jumlah_anggota'])} Anggota'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _pushAndReload(
                    PrestasiSourceScreen(
                      type: 'ekstra',
                      sourceId: id,
                      sourceNama: nama,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFD97706),
                  ),
                  icon: const Icon(Icons.emoji_events_rounded, size: 17),
                  label: Text('${safeJsonInt(e['jumlah_prestasi'])} Prestasi'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWaliCard(Map<String, dynamic> w) {
    final id = safeJsonInt(w['id']);
    final nama = w['nama']?.toString() ?? '-';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: AppTheme.softShadow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.class_rounded,
                    color: Color(0xFF2563EB)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Rombel $nama',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                        color: AppTheme.ink,
                      ),
                    ),
                    Text(
                      'Tingkat ${w['tingkat'] ?? '-'} • ${safeJsonInt(w['jumlah_siswa'])} Siswa',
                      style: const TextStyle(
                          fontSize: 12.5, color: AppTheme.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: FilledButton.icon(
                  onPressed: () => _pushAndReload(
                    AnggotaRombelScreen(rombelId: id, rombelNama: nama),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                  ),
                  icon: const Icon(Icons.people_alt_rounded, size: 17),
                  label: const Text('Kelola Rombel'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  onPressed: () => _pushAndReload(
                    PrestasiSourceScreen(
                      type: 'rombel',
                      sourceId: id,
                      sourceNama: nama,
                    ),
                  ),
                  icon: const Icon(Icons.emoji_events_rounded,
                      size: 17, color: Color(0xFFD97706)),
                  label: Text('${safeJsonInt(w['jumlah_prestasi'])} Prestasi'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGuruWaliCard(
    List<Map<String, dynamic>> breakdown,
    int totalSiswa,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF7C3AED).withValues(alpha: 0.25)),
        boxShadow: AppTheme.softShadow(const Color(0xFF7C3AED)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.supervisor_account_rounded,
                    color: Color(0xFF7C3AED)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Siswa Bimbingan Guru Wali',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AppTheme.ink,
                      ),
                    ),
                    Text(
                      'Total $totalSiswa siswa perwalian aktif',
                      style:
                          const TextStyle(fontSize: 12, color: AppTheme.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final b in breakdown)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F3FF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Kelas ${b['tingkat']} (Sem ${b['semester']}): ${safeJsonInt(b['jumlah'])} siswa',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF6D28D9),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => _pushAndReload(const SiswaBimbinganScreen()),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF7C3AED),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: const Text('Kelola Siswa & Catatan Bimbingan'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAjangCard(Map<String, dynamic> a) {
    final id = safeJsonInt(a['id']);
    final nama = a['nama']?.toString() ?? '-';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: AppTheme.softShadow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            nama,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15.5,
              color: AppTheme.ink,
            ),
          ),
          Text(
            '${a['jenis'] ?? '-'} • Tahun ${a['tahun'] ?? '-'}',
            style: const TextStyle(fontSize: 12.5, color: AppTheme.muted),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pushAndReload(
                    PesertaAjangScreen(ajangId: id, ajangNama: nama),
                  ),
                  icon: const Icon(Icons.groups_rounded, size: 17),
                  label: Text('${safeJsonInt(a['jumlah_peserta'])} Peserta'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _pushAndReload(
                    PrestasiSourceScreen(
                      type: 'ajang_talenta',
                      sourceId: id,
                      sourceNama: nama,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFD97706),
                  ),
                  icon: const Icon(Icons.emoji_events_rounded, size: 17),
                  label: Text('${safeJsonInt(a['jumlah_prestasi'])} Prestasi'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLainnyaCard(Map<String, dynamic> l) {
    final route = l['route']?.toString() ?? '';
    final nama = l['nama']?.toString() ?? '-';
    final nomorSk = l['nomor_sk']?.toString() ?? '';
    final ket = l['keterangan']?.toString() ?? '';
    final extraCount = l['extra_count'];
    final extraLabel = l['extra_label']?.toString() ?? '';

    Widget? targetScreen;
    if (route == 'koordinator-ekstra') {
      targetScreen = const KoordinatorEkstraScreen();
    } else if (route == 'koordinator-osn') {
      targetScreen = const KoordinatorAjangScreen(
        title: 'Koordinator OSN',
        pathSegment: 'koordinator-osn',
      );
    } else if (route == 'koordinator-fls3n') {
      targetScreen = const KoordinatorAjangScreen(
        title: 'Koordinator FLS3N',
        pathSegment: 'koordinator-fls3n',
      );
    } else if (route == 'koordinator-o2sn') {
      targetScreen = const KoordinatorAjangScreen(
        title: 'Koordinator O2SN',
        pathSegment: 'koordinator-o2sn',
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: AppTheme.softShadow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F4C81).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.assignment_ind_rounded,
                    color: AppTheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nama,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AppTheme.ink,
                      ),
                    ),
                    if (nomorSk.isNotEmpty)
                      Text(
                        'SK: $nomorSk',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              if (extraCount != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD1FAE5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$extraCount $extraLabel',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF065F46),
                    ),
                  ),
                ),
            ],
          ),
          if (ket.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              ket,
              style: const TextStyle(fontSize: 12.5, color: AppTheme.muted),
            ),
          ],
          if (targetScreen != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _pushAndReload(targetScreen!),
                style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
                icon: const Icon(Icons.open_in_new_rounded, size: 17),
                label: Text('Buka Panel $nama'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
