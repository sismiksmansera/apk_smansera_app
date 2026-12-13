import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/sismik_repository.dart';
import 'guru_penilaian_modals.dart';
import 'guru_piket_prestasi_talenta_screens.dart';
import 'guru_tugas_tambahan_widgets.dart';
import 'guru_wali_kelas_screens.dart';
import '../../../core/utils/app_clock.dart';

/// Halaman Daftar Siswa Bimbingan (Guru Wali).
class SiswaBimbinganScreen extends ConsumerStatefulWidget {
  const SiswaBimbinganScreen({super.key});

  @override
  ConsumerState<SiswaBimbinganScreen> createState() =>
      _SiswaBimbinganScreenState();
}

class _SiswaBimbinganScreenState extends ConsumerState<SiswaBimbinganScreen> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = const {};
  String _tingkatFilter = 'Semua';
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchSiswaBimbingan();
      if (!mounted) return;
      if (res['success'] != true) {
        setState(() {
          _error = res['message']?.toString() ?? 'Gagal memuat data';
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
        _error = 'Gagal memuat siswa bimbingan: $e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final allSiswa = safeJsonMapList(_data['siswa']);
    final tingkats = <String>{
      'Semua',
      ...allSiswa.map((s) => s['tingkat']?.toString() ?? '').where((t) => t.isNotEmpty),
    }.toList();

    final q = _query.trim().toLowerCase();
    final filtered = allSiswa.where((s) {
      if (_tingkatFilter != 'Semua' &&
          s['tingkat']?.toString() != _tingkatFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return (s['nama']?.toString().toLowerCase().contains(q) ?? false) ||
          (s['rombel']?.toString().toLowerCase().contains(q) ?? false) ||
          (s['nis']?.toString().toLowerCase().contains(q) ?? false);
    }).toList();

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Siswa Bimbingan',
        subtitle: _data.isNotEmpty
            ? '${_data['tahun_pelajaran'] ?? ''} • ${_data['semester'] ?? ''}'
            : 'Perwalian Guru Wali',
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
                  title: 'Gagal Memuat Data',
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
                        TugasKpiStrip(
                          items: [
                            (
                              label: 'Laki-laki',
                              value: '${safeJsonInt(_data['total_laki'])}',
                              icon: Icons.male_rounded,
                              color: const Color(0xFF2563EB),
                            ),
                            (
                              label: 'Perempuan',
                              value: '${safeJsonInt(_data['total_perempuan'])}',
                              icon: Icons.female_rounded,
                              color: const Color(0xFFDB2777),
                            ),
                            (
                              label: 'Total',
                              value: '${safeJsonInt(_data['total_siswa'])}',
                              icon: Icons.supervisor_account_rounded,
                              color: const Color(0xFF7C3AED),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (tingkats.length > 2) ...[
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final t in tingkats) ...[
                                  ChoiceChip(
                                    label: Text(
                                        t == 'Semua' ? 'Semua Tingkat' : 'Kelas $t'),
                                    selected: _tingkatFilter == t,
                                    onSelected: (_) =>
                                        setState(() => _tingkatFilter = t),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        TugasSearchField(
                          controller: _searchCtrl,
                          hintText: 'Cari nama, rombel, atau NIS...',
                          onChanged: (v) => setState(() => _query = v),
                        ),
                        const SizedBox(height: 14),
                        if (filtered.isEmpty)
                          const EmptyModernState(
                            icon: Icons.supervisor_account_outlined,
                            title: 'Belum Ada Siswa Bimbingan',
                            subtitle:
                                'Tidak ada siswa bimbingan yang sesuai filter.',
                          )
                        else
                          for (final s in filtered) _buildCard(s),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildCard(Map<String, dynamic> s) {
    final siswaId = safeJsonInt(s['siswa_id']);
    final isMale = s['jk']?.toString() == 'Laki-laki';
    final jmlCatatan = safeJsonInt(s['jumlah_catatan']);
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
        children: [
          Row(
            children: [
              PenilaianStudentAvatar(
                fotoExists: s['foto_exists'] == true,
                fotoPath: s['foto_path']?.toString() ?? '',
                initials: s['initials']?.toString() ?? 'S',
                size: 48,
                backgroundColor: isMale
                    ? const Color(0xFF2563EB).withValues(alpha: 0.14)
                    : const Color(0xFFDB2777).withValues(alpha: 0.14),
                textColor:
                    isMale ? const Color(0xFF2563EB) : const Color(0xFFDB2777),
                borderColor:
                    (isMale ? const Color(0xFF2563EB) : const Color(0xFFDB2777))
                        .withValues(alpha: 0.3),
                onTap: () => showStudentPhotoPreview(context, s),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s['nama']?.toString() ?? '-',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Tingkat ${s['tingkat'] ?? '-'} • Rombel ${s['rombel'] ?? '-'} • NIS ${s['nis'] ?? '-'}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.muted,
                      ),
                    ),
                    if (jmlCatatan > 0) ...[
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF7C3AED).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '$jmlCatatan Catatan Bimbingan',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF7C3AED),
                          ),
                        ),
                      ),
                    ],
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
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => DetailSiswaScreen(siswaId: siswaId),
                      ),
                    );
                  },
                  icon: const Icon(Icons.person_outline_rounded, size: 17),
                  label: const Text('Detail'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CatatanGuruWaliScreen(
                          siswaId: siswaId,
                          namaSiswa: s['nama']?.toString() ?? 'Siswa',
                        ),
                      ),
                    );
                    if (mounted) _load();
                  },
                  icon: const Icon(Icons.assignment_ind_rounded, size: 17),
                  label: const Text('Catatan Guru Wali'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF7C3AED),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Halaman Catatan Guru Wali per Siswa (CRUD lengkap termasuk Bimbingan Ibadah).
class CatatanGuruWaliScreen extends ConsumerStatefulWidget {
  const CatatanGuruWaliScreen({
    super.key,
    required this.siswaId,
    required this.namaSiswa,
  });

  final int siswaId;
  final String namaSiswa;

  @override
  ConsumerState<CatatanGuruWaliScreen> createState() =>
      _CatatanGuruWaliScreenState();
}

class _CatatanGuruWaliScreenState extends ConsumerState<CatatanGuruWaliScreen> {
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
          .fetchCatatanGuruWali(widget.siswaId);
      if (!mounted) return;
      if (res['success'] != true) {
        setState(() {
          _error = res['message']?.toString() ?? 'Gagal memuat data';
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
        _error = 'Gagal memuat catatan guru wali: $e';
        _loading = false;
      });
    }
  }

  Future<void> _openFormModal({Map<String, dynamic>? existing}) async {
    final jenisOpts = safeJsonStringList(_data['jenis_bimbingan_options']);
    final perkOpts = safeJsonStringList(_data['perkembangan_options']);
    final ibadahOpts = safeJsonStringList(_data['nilai_praktik_ibadah_options']);

    var tanggal = existing?['tanggal_pencatatan']?.toString() ??
        DateFormat('yyyy-MM-dd').format(AppClock.now());
    var jenis = existing?['jenis_bimbingan']?.toString() ??
        (jenisOpts.isNotEmpty ? jenisOpts.first : 'Bimbingan Akademik');
    var perkembangan = existing?['perkembangan']?.toString() ?? '';
    var nilaiIbadah = existing?['nilai_praktik_ibadah']?.toString() ?? '';
    final catatanCtrl =
        TextEditingController(text: existing?['catatan']?.toString() ?? '');
    var saving = false;

    final saved = await showAuroraCenterModal<bool>(
      context: context,
      maxWidth: 440,
      maxHeightFraction: 0.88,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                existing == null
                    ? 'Tambah Catatan Guru Wali'
                    : 'Edit Catatan Guru Wali',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: DateTime.tryParse(tanggal) ?? AppClock.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (picked != null) {
                    setModalState(() {
                      tanggal = DateFormat('yyyy-MM-dd').format(picked);
                    });
                  }
                },
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Tanggal Pencatatan',
                    prefixIcon: const Icon(Icons.calendar_today_rounded),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                  child: Text(tanggal),
                ),
              ),
              const SizedBox(height: 12),
              AuroraPickerField<String>(
                label: 'Jenis Bimbingan',
                valueText: jenis,
                prefixIcon: Icons.category_rounded,
                accentColor: const Color(0xFF7C3AED),
                options: [
                  for (final o in jenisOpts)
                    AuroraPickerOption(value: o, label: o),
                ],
                currentValue: jenis,
                onSelected: (v) {
                  setModalState(() {
                    jenis = v;
                    if (v != 'Bimbingan Ibadah') nilaiIbadah = '';
                  });
                },
              ),
              if (jenis == 'Bimbingan Ibadah') ...[
                const SizedBox(height: 12),
                AuroraPickerField<String>(
                  label: 'Nilai Praktik Ibadah',
                  valueText: nilaiIbadah.isEmpty ? null : 'Predikat $nilaiIbadah',
                  placeholder: 'Pilih nilai A / B / C (opsional)',
                  prefixIcon: Icons.mosque_rounded,
                  accentColor: AppTheme.emerald,
                  options: [
                    for (final o in ibadahOpts)
                      AuroraPickerOption(value: o, label: 'Predikat $o'),
                  ],
                  currentValue: nilaiIbadah.isEmpty ? null : nilaiIbadah,
                  onSelected: (v) => setModalState(() => nilaiIbadah = v),
                ),
              ],
              const SizedBox(height: 12),
              AuroraPickerField<String>(
                label: 'Perkembangan Siswa',
                valueText: perkembangan.isEmpty ? null : perkembangan,
                placeholder: 'Pilih capaian perkembangan (opsional)',
                prefixIcon: Icons.trending_up_rounded,
                accentColor: AppTheme.primary,
                options: [
                  for (final o in perkOpts)
                    AuroraPickerOption(value: o, label: o),
                ],
                currentValue: perkembangan.isEmpty ? null : perkembangan,
                onSelected: (v) => setModalState(() => perkembangan = v),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: catatanCtrl,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: 'Isi Catatan Bimbingan',
                  hintText: 'Tulis catatan bimbingan atau tindak lanjut...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: saving
                          ? null
                          : () async {
                              if (catatanCtrl.text.trim().isEmpty) {
                                showTugasSnack(
                                  ctx,
                                  'Isi catatan wajib diisi',
                                  isError: true,
                                );
                                return;
                              }
                              setModalState(() => saving = true);
                              final payload = {
                                'siswa_id': widget.siswaId,
                                'tanggal_pencatatan': tanggal,
                                'jenis_bimbingan': jenis,
                                'catatan': catatanCtrl.text.trim(),
                                if (perkembangan.isNotEmpty)
                                  'perkembangan': perkembangan,
                                if (jenis == 'Bimbingan Ibadah' &&
                                    nilaiIbadah.isNotEmpty)
                                  'nilai_praktik_ibadah': nilaiIbadah,
                              };
                              try {
                                final repo = ref.read(sismikRepositoryProvider);
                                final res = existing == null
                                    ? await repo.storeCatatanGuruWali(payload)
                                    : await repo.updateCatatanGuruWali(
                                        safeJsonInt(existing['id']),
                                        payload,
                                      );
                                if (!ctx.mounted) return;
                                if (res['success'] == true) {
                                  Navigator.of(ctx).pop(true);
                                } else {
                                  setModalState(() => saving = false);
                                  showTugasSnack(
                                    ctx,
                                    res['message']?.toString() ?? 'Gagal',
                                    isError: true,
                                  );
                                }
                              } catch (e) {
                                if (!ctx.mounted) return;
                                setModalState(() => saving = false);
                                showTugasSnack(ctx, 'Error: $e', isError: true);
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                      ),
                      child: Text(saving ? 'Menyimpan...' : 'Simpan'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    catatanCtrl.dispose();
    if (saved == true && mounted) {
      showTugasSnack(
        context,
        existing == null
            ? 'Catatan guru wali berhasil disimpan'
            : 'Catatan guru wali berhasil diperbarui',
      );
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final siswa = safeJsonMap(_data['siswa']);
    final catatanList = safeJsonMapList(_data['catatan']);

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Catatan Guru Wali',
        subtitle: widget.namaSiswa,
        gradient: AppTheme.sismikGradient,
      ),
      floatingActionButton: _loading || _error != null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openFormModal(),
              backgroundColor: const Color(0xFF7C3AED),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tambah Bimbingan'),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? EmptyModernState(
                  icon: Icons.error_outline_rounded,
                  title: 'Gagal Memuat Data',
                  subtitle: _error!,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ResponsiveBodyFrame(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF4C1D95), Color(0xFF7C3AED)],
                            ),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            children: [
                              PenilaianStudentAvatar(
                                fotoExists: siswa['foto_exists'] == true,
                                fotoPath: siswa['foto_path']?.toString() ?? '',
                                initials: siswa['initials']?.toString() ?? 'S',
                                size: 52,
                                onTap: () =>
                                    showStudentPhotoPreview(context, siswa),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      siswa['nama']?.toString() ??
                                          widget.namaSiswa,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Rombel ${siswa['rombel_aktif'] ?? '-'} • NIS ${siswa['nis'] ?? '-'}',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        ModernSectionHeader(
                          title: 'Riwayat Bimbingan',
                          subtitle: '${catatanList.length} catatan tercatat',
                        ),
                        const SizedBox(height: 10),
                        if (catatanList.isEmpty)
                          const EmptyModernState(
                            icon: Icons.history_edu_rounded,
                            title: 'Belum Ada Catatan Bimbingan',
                            subtitle:
                                'Ketuk Tambah Bimbingan untuk mulai mencatat.',
                          )
                        else
                          for (final c in catatanList) _buildCard(c),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildCard(Map<String, dynamic> c) {
    final id = safeJsonInt(c['id']);
    final nilaiIbadah = c['nilai_praktik_ibadah']?.toString() ?? '';
    final perkembangan = c['perkembangan']?.toString() ?? '';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  c['jenis_bimbingan']?.toString() ?? '-',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF6D28D9),
                  ),
                ),
              ),
              const Spacer(),
              Text(
                c['tanggal_pencatatan']?.toString() ?? '-',
                style: const TextStyle(fontSize: 12, color: AppTheme.muted),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined,
                    size: 19, color: AppTheme.primary),
                onPressed: () => _openFormModal(existing: c),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded,
                    size: 19, color: Color(0xFFDC2626)),
                onPressed: () async {
                  final ok = await showTugasConfirmModal(
                    context: context,
                    title: 'Hapus Catatan Bimbingan?',
                    message: 'Catatan ini akan dihapus permanen.',
                  );
                  if (!ok || !mounted) return;
                  await ref
                      .read(sismikRepositoryProvider)
                      .deleteCatatanGuruWali(id);
                  if (mounted) {
                    showTugasSnack(context, 'Catatan berhasil dihapus');
                    _load();
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            c['catatan']?.toString() ?? '',
            style: const TextStyle(
              fontSize: 13.5,
              color: AppTheme.ink,
              height: 1.45,
            ),
          ),
          if (perkembangan.isNotEmpty || nilaiIbadah.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (perkembangan.isNotEmpty)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      perkembangan,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                if (nilaiIbadah.isNotEmpty)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: const Color(0xFFD1FAE5),
                    label: Text(
                      'Praktik Ibadah: $nilaiIbadah',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF065F46),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Halaman Anggota Ekstrakurikuler (Lihat, Nilai A-E, Tambah Anggota, Hapus Anggota).
class AnggotaEkskulScreen extends ConsumerStatefulWidget {
  const AnggotaEkskulScreen({
    super.key,
    required this.ekstraId,
    required this.ekstraNama,
  });

  final int ekstraId;
  final String ekstraNama;

  @override
  ConsumerState<AnggotaEkskulScreen> createState() =>
      _AnggotaEkskulScreenState();
}

class _AnggotaEkskulScreenState extends ConsumerState<AnggotaEkskulScreen> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = const {};
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .fetchAnggotaEkskul(widget.ekstraId);
      if (!mounted) return;
      if (res['success'] != true) {
        setState(() {
          _error = res['message']?.toString() ?? 'Gagal memuat anggota ekskul';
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
        _error = 'Gagal memuat anggota ekskul: $e';
        _loading = false;
      });
    }
  }

  Future<void> _pickNilai(Map<String, dynamic> anggota) async {
    final current = anggota['nilai']?.toString() ?? '';
    final chosen = await showAuroraOptionPickerModal<String>(
      context: context,
      title: 'Nilai Ekstrakurikuler',
      subtitle: anggota['nama']?.toString(),
      accentColor: AppTheme.emerald,
      options: const [
        AuroraPickerOption(value: 'A', label: 'A — Sangat Baik', badge: 'A'),
        AuroraPickerOption(value: 'B', label: 'B — Baik', badge: 'B'),
        AuroraPickerOption(value: 'C', label: 'C — Cukup', badge: 'C'),
        AuroraPickerOption(value: 'D', label: 'D — Kurang', badge: 'D'),
        AuroraPickerOption(value: 'E', label: 'E — Sangat Kurang', badge: 'E'),
        AuroraPickerOption(value: '', label: 'Kosongkan Nilai', badge: '-'),
      ],
      currentValue: current,
    );
    if (chosen == null || !mounted) return;
    await ref.read(sismikRepositoryProvider).updateNilaiEkskul(
          anggotaId: safeJsonInt(anggota['anggota_id']),
          nilai: chosen.isEmpty ? null : chosen,
        );
    if (mounted) {
      showTugasSnack(context, 'Nilai ekstrakurikuler disimpan');
      _load();
    }
  }

  Future<void> _openTambahAnggotaModal() async {
    final cariCtrl = TextEditingController();
    var candidates = <Map<String, dynamic>>[];
    final selectedIds = <int>{};
    var searching = true;
    var saving = false;

    Future<void> doSearch(StateSetter setModalState, String q) async {
      setModalState(() => searching = true);
      try {
        final res = await ref
            .read(sismikRepositoryProvider)
            .cariSiswaEkskul(ekstraId: widget.ekstraId, search: q);
        candidates = safeJsonMapList(res['siswa']);
      } finally {
        setModalState(() => searching = false);
      }
    }

    var initialized = false;
    final added = await showAuroraCenterModal<bool>(
      context: context,
      maxWidth: 460,
      maxHeightFraction: 0.88,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          if (!initialized) {
            initialized = true;
            Future.microtask(() => doSearch(setModalState, ''));
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
                decoration: const BoxDecoration(gradient: AppTheme.sismikGradient),
                child: Row(
                  children: [
                    const Icon(Icons.person_add_alt_1_rounded,
                        color: Colors.white),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Tambah Anggota ${widget.ekstraNama}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: cariCtrl,
                        onSubmitted: (v) => doSearch(setModalState, v),
                        decoration: InputDecoration(
                          hintText: 'Cari nama / NIS siswa...',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => doSearch(setModalState, cariCtrl.text),
                      child: const Text('Cari'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: searching
                    ? const Center(child: CircularProgressIndicator())
                    : candidates.isEmpty
                        ? const Center(
                            child: Text(
                              'Tidak ada siswa tersedia',
                              style: TextStyle(color: AppTheme.muted),
                            ),
                          )
                        : ListView.separated(
                            itemCount: candidates.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (_, idx) {
                              final c = candidates[idx];
                              final sid = safeJsonInt(c['siswa_id']);
                              return CheckboxListTile(
                                dense: true,
                                value: selectedIds.contains(sid),
                                activeColor: AppTheme.emerald,
                                onChanged: (v) {
                                  setModalState(() {
                                    if (v == true) {
                                      selectedIds.add(sid);
                                    } else {
                                      selectedIds.remove(sid);
                                    }
                                  });
                                },
                                title: Text(
                                  c['nama']?.toString() ?? '-',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                  ),
                                ),
                                subtitle: Text(
                                  'Rombel ${c['rombel_aktif'] ?? '-'} • NIS ${c['nis'] ?? '-'}',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                              );
                            },
                          ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: saving || selectedIds.isEmpty
                        ? null
                        : () async {
                            setModalState(() => saving = true);
                            final res = await ref
                                .read(sismikRepositoryProvider)
                                .tambahAnggotaEkskul(
                                  ekstraId: widget.ekstraId,
                                  siswaIds: selectedIds.toList(),
                                );
                            if (!ctx.mounted) return;
                            if (res['success'] == true) {
                              Navigator.of(ctx).pop(true);
                            } else {
                              setModalState(() => saving = false);
                              showTugasSnack(
                                ctx,
                                res['message']?.toString() ?? 'Gagal',
                                isError: true,
                              );
                            }
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.emerald,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    icon: const Icon(Icons.check_rounded),
                    label: Text(
                      'Tambahkan (${selectedIds.length} Siswa)',
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
    cariCtrl.dispose();
    if (added == true && mounted) {
      showTugasSnack(context, 'Anggota ekstrakurikuler ditambahkan');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ekstra = safeJsonMap(_data['ekstra']);
    final allAnggota = safeJsonMapList(_data['anggota']);
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? allAnggota
        : allAnggota
            .where((a) =>
                (a['nama']?.toString().toLowerCase().contains(q) ?? false) ||
                (a['rombel_aktif']?.toString().toLowerCase().contains(q) ??
                    false))
            .toList();

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: widget.ekstraNama,
        subtitle: ekstra.isNotEmpty
            ? '${ekstra['tahun_pelajaran'] ?? ''} • ${ekstra['semester'] ?? ''}'
            : 'Anggota Ekstrakurikuler',
        gradient: AppTheme.sismikGradient,
        actions: [
          AuroraGlassIconButton(
            icon: Icons.emoji_events_rounded,
            tooltip: 'Prestasi Ekstrakurikuler',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PrestasiSourceScreen(
                    type: 'ekstra',
                    sourceId: widget.ekstraId,
                    sourceNama:
                        ekstra['nama']?.toString() ?? widget.ekstraNama,
                  ),
                ),
              );
            },
          ),
          AuroraGlassIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Muat Ulang',
            onPressed: _load,
          ),
        ],
      ),
      floatingActionButton: _loading || _error != null
          ? null
          : FloatingActionButton.extended(
              onPressed: _openTambahAnggotaModal,
              backgroundColor: AppTheme.emerald,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.person_add_rounded),
              label: const Text('Tambah Anggota'),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? EmptyModernState(
                  icon: Icons.error_outline_rounded,
                  title: 'Gagal Memuat Anggota',
                  subtitle: _error!,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ResponsiveBodyFrame(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppTheme.cardBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Total Anggota: ${allAnggota.length} Siswa',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: AppTheme.ink,
                                ),
                              ),
                              const SizedBox(height: 6),
                              for (final label in [
                                if ((ekstra['pembina_1']?.toString() ?? '')
                                    .isNotEmpty)
                                  'Pembina 1: ${ekstra['pembina_1']}',
                                if ((ekstra['pembina_2']?.toString() ?? '')
                                    .isNotEmpty)
                                  'Pembina 2: ${ekstra['pembina_2']}',
                                if ((ekstra['pembina_3']?.toString() ?? '')
                                    .isNotEmpty)
                                  'Pembina 3: ${ekstra['pembina_3']}',
                              ])
                                Text(
                                  label,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppTheme.muted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        TugasSearchField(
                          controller: _searchCtrl,
                          hintText: 'Cari anggota atau rombel...',
                          onChanged: (v) => setState(() => _query = v),
                        ),
                        const SizedBox(height: 12),
                        if (filtered.isEmpty)
                          const EmptyModernState(
                            icon: Icons.groups_outlined,
                            title: 'Belum Ada Anggota',
                            subtitle:
                                'Ketuk Tambah Anggota untuk mendaftarkan siswa.',
                          )
                        else
                          for (final a in filtered) _buildAnggotaCard(a),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildAnggotaCard(Map<String, dynamic> a) {
    final nilai = a['nilai']?.toString() ?? '';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Row(
        children: [
          PenilaianStudentAvatar(
            fotoExists: a['foto_exists'] == true,
            fotoPath: a['foto_path']?.toString() ?? '',
            initials: a['initials']?.toString() ?? 'S',
            size: 46,
            backgroundColor: AppTheme.emerald.withValues(alpha: 0.14),
            textColor: AppTheme.emerald,
            borderColor: AppTheme.emerald.withValues(alpha: 0.3),
            onTap: () => showStudentPhotoPreview(context, a),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a['nama']?.toString() ?? '-',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${a['rombel_aktif'] ?? '-'} • NIS ${a['nis'] ?? '-'}',
                  style: const TextStyle(fontSize: 12, color: AppTheme.muted),
                ),
              ],
            ),
          ),
          InkWell(
            onTap: () => _pickNilai(a),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: nilai.isNotEmpty
                    ? AppTheme.emerald.withValues(alpha: 0.12)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: nilai.isNotEmpty
                      ? AppTheme.emerald.withValues(alpha: 0.35)
                      : AppTheme.cardBorder,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    nilai.isNotEmpty ? 'Nilai $nilai' : 'Nilai -',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      color:
                          nilai.isNotEmpty ? AppTheme.emerald : AppTheme.muted,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.edit_rounded, size: 14),
                ],
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.person_remove_outlined,
                color: Color(0xFFDC2626), size: 20),
            tooltip: 'Keluarkan anggota',
            onPressed: () async {
              final ok = await showTugasConfirmModal(
                context: context,
                title: 'Keluarkan Anggota?',
                message:
                    '${a['nama']} akan dihapus dari ${widget.ekstraNama}.',
                confirmLabel: 'Keluarkan',
              );
              if (!ok || !mounted) return;
              await ref
                  .read(sismikRepositoryProvider)
                  .hapusAnggotaEkskul(safeJsonInt(a['anggota_id']));
              if (mounted) {
                showTugasSnack(context, 'Anggota berhasil dihapus');
                _load();
              }
            },
          ),
        ],
      ),
    );
  }
}

/// Halaman Koordinator Ekstrakurikuler (Kelola Semua Ekstrakurikuler).
class KoordinatorEkstraScreen extends ConsumerStatefulWidget {
  const KoordinatorEkstraScreen({super.key});

  @override
  ConsumerState<KoordinatorEkstraScreen> createState() =>
      _KoordinatorEkstraScreenState();
}

class _KoordinatorEkstraScreenState
    extends ConsumerState<KoordinatorEkstraScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = const {};
  String _tahunFilter = '';
  String _semesterFilter = '';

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
      final res =
          await ref.read(sismikRepositoryProvider).fetchKoordinatorEkstra(
                tahun: _tahunFilter.isEmpty ? null : _tahunFilter,
                semester: _semesterFilter.isEmpty ? null : _semesterFilter,
              );
      if (!mounted) return;
      setState(() {
        _data = res;
        if (_tahunFilter.isEmpty) {
          _tahunFilter = res['active_tahun']?.toString() ?? '';
        }
        if (_semesterFilter.isEmpty) {
          _semesterFilter = res['active_semester']?.toString() ?? '';
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat koordinator ekskul: $e';
        _loading = false;
      });
    }
  }

  Future<void> _openEkstraFormModal({Map<String, dynamic>? existing}) async {
    final pembinaList = safeJsonStringList(_data['pembina_list']);
    final namaCtrl = TextEditingController(
      text: existing?['nama_ekstrakurikuler']?.toString() ?? '',
    );
    final deskCtrl = TextEditingController(
      text: existing?['deskripsi']?.toString() ?? '',
    );
    var p1 = existing?['pembina_1']?.toString() ??
        (pembinaList.isNotEmpty ? pembinaList.first : '');
    var p2 = existing?['pembina_2']?.toString() ?? '';
    var p3 = existing?['pembina_3']?.toString() ?? '';
    final tahun = existing?['tahun_pelajaran']?.toString() ??
        (_data['active_tahun']?.toString() ?? '');
    final semester = existing?['semester']?.toString() ??
        (_data['active_semester']?.toString() ?? 'Ganjil');
    var saving = false;

    final saved = await showAuroraCenterModal<bool>(
      context: context,
      maxWidth: 440,
      maxHeightFraction: 0.88,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                existing == null
                    ? 'Tambah Ekstrakurikuler'
                    : 'Edit Ekstrakurikuler',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: namaCtrl,
                decoration: InputDecoration(
                  labelText: 'Nama Ekstrakurikuler',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              AuroraPickerField<String>(
                label: 'Pembina Utama',
                valueText: p1.isEmpty ? null : p1,
                prefixIcon: Icons.person_rounded,
                searchable: true,
                options: [
                  for (final n in pembinaList)
                    AuroraPickerOption(value: n, label: n),
                ],
                currentValue: p1,
                onSelected: (v) => setModalState(() => p1 = v),
              ),
              const SizedBox(height: 10),
              AuroraPickerField<String>(
                label: 'Pembina Kedua (Opsional)',
                valueText: p2.isEmpty ? null : p2,
                placeholder: 'Tidak ada',
                prefixIcon: Icons.person_outline_rounded,
                searchable: true,
                options: [
                  const AuroraPickerOption(value: '', label: '— Tidak ada —'),
                  for (final n in pembinaList)
                    AuroraPickerOption(value: n, label: n),
                ],
                currentValue: p2,
                onSelected: (v) => setModalState(() => p2 = v),
              ),
              const SizedBox(height: 10),
              AuroraPickerField<String>(
                label: 'Pembina Ketiga (Opsional)',
                valueText: p3.isEmpty ? null : p3,
                placeholder: 'Tidak ada',
                prefixIcon: Icons.person_outline_rounded,
                searchable: true,
                options: [
                  const AuroraPickerOption(value: '', label: '— Tidak ada —'),
                  for (final n in pembinaList)
                    AuroraPickerOption(value: n, label: n),
                ],
                currentValue: p3,
                onSelected: (v) => setModalState(() => p3 = v),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: deskCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Deskripsi',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: saving
                          ? null
                          : () async {
                              if (namaCtrl.text.trim().isEmpty || p1.isEmpty) {
                                showTugasSnack(
                                  ctx,
                                  'Nama ekskul & pembina utama wajib diisi',
                                  isError: true,
                                );
                                return;
                              }
                              setModalState(() => saving = true);
                              final repo = ref.read(sismikRepositoryProvider);
                              final res = existing == null
                                  ? await repo.storeKoordinatorEkstra({
                                      'nama_ekstrakurikuler':
                                          namaCtrl.text.trim(),
                                      'tahun_pelajaran': tahun,
                                      'semester': semester,
                                      'pembina_1': p1,
                                      'pembina_2': p2,
                                      'pembina_3': p3,
                                      'deskripsi': deskCtrl.text.trim(),
                                    })
                                  : await repo.updateKoordinatorEkstra({
                                      'id': safeJsonInt(existing['id']),
                                      'nama_ekstrakurikuler':
                                          namaCtrl.text.trim(),
                                      'pembina_1': p1,
                                      'pembina_2': p2,
                                      'pembina_3': p3,
                                      'deskripsi': deskCtrl.text.trim(),
                                    });
                              if (!ctx.mounted) return;
                              if (res['success'] == true) {
                                Navigator.of(ctx).pop(true);
                              } else {
                                setModalState(() => saving = false);
                                showTugasSnack(
                                  ctx,
                                  res['message']?.toString() ?? 'Gagal',
                                  isError: true,
                                );
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.emerald,
                      ),
                      child: Text(saving ? 'Menyimpan...' : 'Simpan'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    namaCtrl.dispose();
    deskCtrl.dispose();
    if (saved == true && mounted) {
      showTugasSnack(context, 'Data ekstrakurikuler tersimpan');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = safeJsonMapList(_data['data']);
    final tahunList = safeJsonStringList(_data['tahun_list']);
    final totalAnggota = list.fold<int>(
      0,
      (sum, e) => sum + safeJsonInt(e['jumlah_anggota']),
    );

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Koordinator Ekstrakurikuler',
        subtitle: '$_tahunFilter • $_semesterFilter',
        gradient: AppTheme.sismikGradient,
        actions: [
          AuroraGlassIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Muat Ulang',
            onPressed: _load,
          ),
        ],
      ),
      floatingActionButton: _loading
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openEkstraFormModal(),
              backgroundColor: AppTheme.emerald,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tambah Ekskul'),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? EmptyModernState(
                  icon: Icons.error_outline_rounded,
                  title: 'Gagal Memuat Data',
                  subtitle: _error!,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ResponsiveBodyFrame(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: AuroraPickerField<String>(
                                label: 'Tahun Pelajaran',
                                valueText: _tahunFilter,
                                prefixIcon: Icons.calendar_month_rounded,
                                compact: true,
                                options: [
                                  for (final t in tahunList)
                                    AuroraPickerOption(value: t, label: t),
                                ],
                                currentValue: _tahunFilter,
                                onSelected: (v) {
                                  setState(() => _tahunFilter = v);
                                  _load();
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: AuroraPickerField<String>(
                                label: 'Semester',
                                valueText: _semesterFilter,
                                prefixIcon: Icons.layers_rounded,
                                compact: true,
                                options: const [
                                  AuroraPickerOption(
                                      value: 'Ganjil', label: 'Ganjil'),
                                  AuroraPickerOption(
                                      value: 'Genap', label: 'Genap'),
                                ],
                                currentValue: _semesterFilter,
                                onSelected: (v) {
                                  setState(() => _semesterFilter = v);
                                  _load();
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TugasKpiStrip(
                          items: [
                            (
                              label: 'Ekskul',
                              value: '${list.length}',
                              icon: Icons.sports_handball_rounded,
                              color: AppTheme.emerald,
                            ),
                            (
                              label: 'Total Anggota',
                              value: '$totalAnggota',
                              icon: Icons.groups_rounded,
                              color: AppTheme.primary,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (list.isEmpty)
                          const EmptyModernState(
                            icon: Icons.sports_outlined,
                            title: 'Belum Ada Ekstrakurikuler',
                            subtitle:
                                'Tambahkan ekstrakurikuler untuk periode ini.',
                          )
                        else
                          for (final e in list) _buildEkstraCard(e),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildEkstraCard(Map<String, dynamic> e) {
    final id = safeJsonInt(e['id']);
    final nama = e['nama_ekstrakurikuler']?.toString() ?? '-';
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
              Expanded(
                child: Text(
                  nama,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15.5,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined,
                    size: 19, color: AppTheme.primary),
                onPressed: () => _openEkstraFormModal(existing: e),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded,
                    size: 19, color: Color(0xFFDC2626)),
                onPressed: () async {
                  final ok = await showTugasConfirmModal(
                    context: context,
                    title: 'Hapus Ekstrakurikuler?',
                    message:
                        '$nama beserta seluruh anggotanya di periode ini akan dihapus.',
                  );
                  if (!ok || !mounted) return;
                  await ref
                      .read(sismikRepositoryProvider)
                      .hapusKoordinatorEkstra(id);
                  if (mounted) {
                    showTugasSnack(context, 'Ekstrakurikuler dihapus');
                    _load();
                  }
                },
              ),
            ],
          ),
          Text(
            'Pembina: ${[
              e['pembina_1'],
              e['pembina_2'],
              e['pembina_3'],
            ].where((v) => (v?.toString().trim().isNotEmpty ?? false)).join(', ')}',
            style: const TextStyle(fontSize: 12.5, color: AppTheme.muted),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AnggotaEkskulScreen(
                          ekstraId: id,
                          ekstraNama: nama,
                        ),
                      ),
                    );
                    if (mounted) _load();
                  },
                  icon: const Icon(Icons.groups_rounded, size: 17),
                  label: Text('${safeJsonInt(e['jumlah_anggota'])} Anggota'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PrestasiSourceScreen(
                          type: 'ekstra',
                          sourceId: id,
                          sourceNama: nama,
                        ),
                      ),
                    );
                    if (mounted) _load();
                  },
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
}
