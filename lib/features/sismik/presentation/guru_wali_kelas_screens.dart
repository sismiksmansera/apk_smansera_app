import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/sismik_repository.dart';
import 'guru_penilaian_modals.dart';
import 'guru_piket_prestasi_talenta_screens.dart';
import 'guru_tugas_tambahan_widgets.dart';
import '../../../core/utils/app_clock.dart';

/// Halaman Daftar Siswa Rombel Perwalian (Wali Kelas).
class AnggotaRombelScreen extends ConsumerStatefulWidget {
  const AnggotaRombelScreen({
    super.key,
    required this.rombelId,
    required this.rombelNama,
  });

  final int rombelId;
  final String rombelNama;

  @override
  ConsumerState<AnggotaRombelScreen> createState() =>
      _AnggotaRombelScreenState();
}

class _AnggotaRombelScreenState extends ConsumerState<AnggotaRombelScreen> {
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
      final res =
          await ref.read(sismikRepositoryProvider).fetchAnggotaRombel(widget.rombelId);
      if (!mounted) return;
      if (res['success'] != true) {
        setState(() {
          _error = res['message']?.toString() ?? 'Gagal memuat data rombel';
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
        _error = 'Gagal memuat anggota rombel: $e';
        _loading = false;
      });
    }
  }

  Future<void> _openBatchCatatanModal() async {
    final siswaAll = safeJsonMapList(_data['siswa']);
    if (siswaAll.isEmpty) return;

    final selectedIds = <int>{};
    var tanggal = DateFormat('yyyy-MM-dd').format(AppClock.now());
    final catatanCtrl = TextEditingController();
    var saving = false;

    final saved = await showAuroraCenterModal<bool>(
      context: context,
      maxWidth: 460,
      maxHeightFraction: 0.88,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final allSelected = selectedIds.length == siswaAll.length;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 10, 14),
                decoration: const BoxDecoration(
                  gradient: AppTheme.sismikGradient,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.note_add_rounded, color: Colors.white),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Catatan Batch Wali Kelas',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            'Rombel ${_data['rombel'] ?? widget.rombelNama}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Pilih Siswa (${selectedIds.length}/${siswaAll.length})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: AppTheme.ink,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () {
                              setModalState(() {
                                if (allSelected) {
                                  selectedIds.clear();
                                } else {
                                  selectedIds.addAll(
                                    siswaAll.map((s) => safeJsonInt(s['siswa_id'])),
                                  );
                                }
                              });
                            },
                            child: Text(allSelected ? 'Hapus Semua' : 'Pilih Semua'),
                          ),
                        ],
                      ),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 200),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.cardBorder),
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: siswaAll.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 1),
                          itemBuilder: (_, idx) {
                            final s = siswaAll[idx];
                            final sid = safeJsonInt(s['siswa_id']);
                            final checked = selectedIds.contains(sid);
                            return CheckboxListTile(
                              dense: true,
                              value: checked,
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
                                s['nama']?.toString() ?? '-',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                'NISN: ${s['nisn'] ?? '-'}',
                                style: const TextStyle(fontSize: 11),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 14),
                      InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate:
                                DateTime.tryParse(tanggal) ?? AppClock.now(),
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
                            labelText: 'Tanggal Catatan',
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
                      TextField(
                        controller: catatanCtrl,
                        maxLines: 4,
                        decoration: InputDecoration(
                          labelText: 'Isi Catatan Wali Kelas',
                          hintText: 'Tulis catatan pembinaan atau informasi...',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: saving
                        ? null
                        : () async {
                            if (selectedIds.isEmpty ||
                                catatanCtrl.text.trim().isEmpty) {
                              showTugasSnack(
                                ctx,
                                'Pilih minimal 1 siswa dan isi catatan',
                                isError: true,
                              );
                              return;
                            }
                            setModalState(() => saving = true);
                            try {
                              final res = await ref
                                  .read(sismikRepositoryProvider)
                                  .simpanBatchCatatanWaliKelas({
                                'rombel_id': widget.rombelId,
                                'siswa_ids': selectedIds.toList(),
                                'tanggal': tanggal,
                                'catatan': catatanCtrl.text.trim(),
                              });
                              if (!ctx.mounted) return;
                              if (res['success'] == true) {
                                Navigator.of(ctx).pop(true);
                              } else {
                                setModalState(() => saving = false);
                                showTugasSnack(
                                  ctx,
                                  res['message']?.toString() ?? 'Gagal menyimpan',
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
                      backgroundColor: AppTheme.emerald,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.save_rounded),
                    label: Text(saving ? 'Menyimpan...' : 'Simpan Catatan Batch'),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
    catatanCtrl.dispose();
    if (saved == true && mounted) {
      showTugasSnack(context, 'Catatan batch berhasil disimpan');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final siswaAll = safeJsonMapList(_data['siswa']);
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? siswaAll
        : siswaAll
            .where((s) =>
                (s['nama']?.toString().toLowerCase().contains(q) ?? false) ||
                (s['nis']?.toString().toLowerCase().contains(q) ?? false) ||
                (s['nisn']?.toString().toLowerCase().contains(q) ?? false))
            .toList();

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Anggota Rombel ${widget.rombelNama}',
        subtitle: _data.isNotEmpty
            ? '${_data['tahun_pelajaran'] ?? ''} • ${_data['semester'] ?? ''}'
            : null,
        gradient: AppTheme.sismikGradient,
        actions: [
          AuroraGlassIconButton(
            icon: Icons.emoji_events_rounded,
            tooltip: 'Prestasi Rombel',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PrestasiSourceScreen(
                    type: 'rombel',
                    sourceId: widget.rombelId,
                    sourceNama:
                        _data['rombel']?.toString() ?? widget.rombelNama,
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
      floatingActionButton: _loading || siswaAll.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _openBatchCatatanModal,
              backgroundColor: const Color(0xFF7C3AED),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.note_add_rounded),
              label: const Text('Catatan Batch'),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? EmptyModernState(
                  icon: Icons.error_outline_rounded,
                  title: 'Gagal Memuat Rombel',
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
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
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
                              label: 'Total Siswa',
                              value: '${safeJsonInt(_data['total_siswa'])}',
                              icon: Icons.groups_rounded,
                              color: const Color(0xFF059669),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TugasSearchField(
                          controller: _searchCtrl,
                          hintText: 'Cari nama, NIS, atau NISN siswa...',
                          onChanged: (v) => setState(() => _query = v),
                        ),
                        const SizedBox(height: 14),
                        if (filtered.isEmpty)
                          const EmptyModernState(
                            icon: Icons.person_search_rounded,
                            title: 'Tidak Ada Siswa Cocok',
                            subtitle: 'Coba ubah kata kunci pencarian.',
                          )
                        else
                          for (final s in filtered) _buildSiswaCard(s),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildSiswaCard(Map<String, dynamic> s) {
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
                      'NIS ${s['nis'] ?? '-'} • NISN ${s['nisn'] ?? '-'}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.muted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _chipTag(
                          isMale ? 'Laki-laki' : 'Perempuan',
                          isMale
                              ? const Color(0xFF2563EB)
                              : const Color(0xFFDB2777),
                        ),
                        if ((s['agama']?.toString() ?? '').isNotEmpty)
                          _chipTag(
                            s['agama'].toString(),
                            const Color(0xFF0D9488),
                          ),
                        if (jmlCatatan > 0)
                          _chipTag(
                            '$jmlCatatan Catatan',
                            const Color(0xFFD97706),
                          ),
                      ],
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
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => DetailSiswaScreen(siswaId: siswaId),
                      ),
                    );
                  },
                  icon: const Icon(Icons.person_outline_rounded, size: 17),
                  label: const Text('Detail Siswa'),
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
                child: FilledButton.icon(
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CatatanWaliKelasScreen(
                          siswaId: siswaId,
                          rombelId: widget.rombelId,
                          namaSiswa: s['nama']?.toString() ?? 'Siswa',
                        ),
                      ),
                    );
                    if (mounted) _load();
                  },
                  icon: const Icon(Icons.edit_note_rounded, size: 18),
                  label: const Text('Catatan & Rekap'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFD97706),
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

  Widget _chipTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

/// Halaman Catatan Wali Kelas, Presensi Summary, Override Ketidakhadiran & Kenaikan Kelas.
class CatatanWaliKelasScreen extends ConsumerStatefulWidget {
  const CatatanWaliKelasScreen({
    super.key,
    required this.siswaId,
    required this.rombelId,
    required this.namaSiswa,
  });

  final int siswaId;
  final int rombelId;
  final String namaSiswa;

  @override
  ConsumerState<CatatanWaliKelasScreen> createState() =>
      _CatatanWaliKelasScreenState();
}

class _CatatanWaliKelasScreenState
    extends ConsumerState<CatatanWaliKelasScreen> {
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
          .fetchCatatanWaliKelas(
            siswaId: widget.siswaId,
            rombelId: widget.rombelId,
          );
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
        _error = 'Gagal memuat catatan wali kelas: $e';
        _loading = false;
      });
    }
  }

  Future<void> _openTambahCatatanModal() async {
    var tanggal = DateFormat('yyyy-MM-dd').format(AppClock.now());
    final catatanCtrl = TextEditingController();
    var saving = false;

    final saved = await showAuroraCenterModal<bool>(
      context: context,
      maxWidth: 420,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tambah Catatan Wali Kelas',
                style: TextStyle(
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
                    labelText: 'Tanggal',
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
              TextField(
                controller: catatanCtrl,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: 'Catatan Pembinaan',
                  hintText: 'Tulis catatan perkembangan atau informasi siswa...',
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
                              try {
                                final res = await ref
                                    .read(sismikRepositoryProvider)
                                    .simpanCatatanWaliKelas({
                                  'siswa_id': widget.siswaId,
                                  'rombel_id': widget.rombelId,
                                  'tanggal': tanggal,
                                  'catatan': catatanCtrl.text.trim(),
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
                              } catch (e) {
                                if (!ctx.mounted) return;
                                setModalState(() => saving = false);
                                showTugasSnack(ctx, 'Error: $e', isError: true);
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
    catatanCtrl.dispose();
    if (saved == true && mounted) {
      showTugasSnack(context, 'Catatan berhasil disimpan');
      _load();
    }
  }

  Future<void> _openOverrideKetidakhadiranModal() async {
    final rekap = safeJsonMap(_data['rekap_raport']);
    final sCtrl = TextEditingController(text: '${safeJsonInt(rekap['sakit'])}');
    final iCtrl = TextEditingController(text: '${safeJsonInt(rekap['izin'])}');
    final aCtrl = TextEditingController(
        text: '${safeJsonInt(rekap['tanpa_keterangan'])}');
    var saving = false;

    final saved = await showAuroraCenterModal<bool>(
      context: context,
      maxWidth: 400,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sesuaikan Rekap Ketidakhadiran Raport',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Nilai ini yang akan dicetak pada raport siswa.',
                style: TextStyle(fontSize: 12, color: AppTheme.muted),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: sCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Sakit (S)',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: iCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Izin (I)',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: aCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Alpa (A)',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (rekap['has_override'] == true)
                    TextButton(
                      onPressed: saving
                          ? null
                          : () async {
                              setModalState(() => saving = true);
                              await ref
                                  .read(sismikRepositoryProvider)
                                  .resetRekapKetidakhadiran(
                                    siswaId: widget.siswaId,
                                    rombelId: widget.rombelId,
                                  );
                              if (!ctx.mounted) return;
                              Navigator.of(ctx).pop(true);
                            },
                      child: const Text('Reset Otomatis'),
                    ),
                  const Spacer(),
                  OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: saving
                        ? null
                        : () async {
                            setModalState(() => saving = true);
                            await ref
                                .read(sismikRepositoryProvider)
                                .simpanRekapKetidakhadiran({
                              'siswa_id': widget.siswaId,
                              'rombel_id': widget.rombelId,
                              'sakit': int.tryParse(sCtrl.text.trim()) ?? 0,
                              'izin': int.tryParse(iCtrl.text.trim()) ?? 0,
                              'tanpa_keterangan':
                                  int.tryParse(aCtrl.text.trim()) ?? 0,
                            });
                            if (!ctx.mounted) return;
                            Navigator.of(ctx).pop(true);
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                    ),
                    child: Text(saving ? '...' : 'Simpan'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    sCtrl.dispose();
    iCtrl.dispose();
    aCtrl.dispose();
    if (saved == true && mounted) {
      showTugasSnack(context, 'Rekap ketidakhadiran berhasil diperbarui');
      _load();
    }
  }

  Future<void> _openKenaikanModal() async {
    final kenaikan = safeJsonMap(_data['kenaikan_kelas']);
    var status = kenaikan['status']?.toString() ?? 'naik';
    final alasanCtrl =
        TextEditingController(text: kenaikan['catatan']?.toString() ?? '');
    var saving = false;

    final saved = await showAuroraCenterModal<bool>(
      context: context,
      maxWidth: 420,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Status Kenaikan Kelas',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 12),
              AuroraPickerField<String>(
                label: 'Keputusan Kenaikan',
                valueText:
                    status == 'naik' ? 'Naik Kelas' : 'Tinggal Kelas',
                prefixIcon: Icons.school_rounded,
                options: const [
                  AuroraPickerOption(
                    value: 'naik',
                    label: 'Naik Kelas',
                    icon: Icons.check_circle_outline_rounded,
                    accentColor: AppTheme.emerald,
                  ),
                  AuroraPickerOption(
                    value: 'tinggal',
                    label: 'Tinggal Kelas',
                    icon: Icons.cancel_outlined,
                    accentColor: Color(0xFFDC2626),
                  ),
                ],
                currentValue: status,
                onSelected: (v) => setModalState(() => status = v),
              ),
              if (status == 'tinggal') ...[
                const SizedBox(height: 12),
                TextField(
                  controller: alasanCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Catatan / Alasan',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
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
                              setModalState(() => saving = true);
                              await ref
                                  .read(sismikRepositoryProvider)
                                  .simpanKenaikanKelas({
                                'siswa_id': widget.siswaId,
                                'rombel_id': widget.rombelId,
                                'status': status,
                                'catatan_kenaikan': alasanCtrl.text.trim(),
                              });
                              if (!ctx.mounted) return;
                              Navigator.of(ctx).pop(true);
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
    alasanCtrl.dispose();
    if (saved == true && mounted) {
      showTugasSnack(context, 'Status kenaikan kelas tersimpan');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final siswa = safeJsonMap(_data['siswa']);
    final presensi = safeJsonMap(_data['presensi_summary']);
    final rekap = safeJsonMap(_data['rekap_raport']);
    final kenaikan = safeJsonMap(_data['kenaikan_kelas']);
    final catatanList = safeJsonMapList(_data['catatan']);

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Catatan Wali Kelas',
        subtitle: widget.namaSiswa,
        gradient: AppTheme.sismikGradient,
      ),
      floatingActionButton: _loading || _error != null
          ? null
          : FloatingActionButton.extended(
              onPressed: _openTambahCatatanModal,
              backgroundColor: AppTheme.emerald,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_comment_rounded),
              label: const Text('Tambah Catatan'),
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
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            gradient: AppTheme.sismikGradient,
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
                                      'Rombel ${_data['rombel'] ?? '-'} • NISN ${siswa['nisn'] ?? '-'}',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                      ),
                                    ),
                                    Text(
                                      'TP ${_data['tahun_pelajaran'] ?? ''} • ${_data['semester'] ?? ''}',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        const ModernSectionHeader(
                          title: 'Ringkasan Presensi Siswa',
                          subtitle: 'Akumulasi harian berjalan semester ini',
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            _miniStat('H', '${safeJsonInt(presensi['H'])}',
                                const Color(0xFF059669)),
                            const SizedBox(width: 6),
                            _miniStat('S', '${safeJsonInt(presensi['S'])}',
                                const Color(0xFFD97706)),
                            const SizedBox(width: 6),
                            _miniStat('I', '${safeJsonInt(presensi['I'])}',
                                const Color(0xFF2563EB)),
                            const SizedBox(width: 6),
                            _miniStat('A', '${safeJsonInt(presensi['A'])}',
                                const Color(0xFFDC2626)),
                            const SizedBox(width: 6),
                            _miniStat('D', '${safeJsonInt(presensi['D'])}',
                                const Color(0xFF7C3AED)),
                            const SizedBox(width: 6),
                            _miniStat(
                                'Efektif',
                                '${safeJsonInt(presensi['efektif'])}',
                                AppTheme.ink),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppTheme.cardBorder),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Text(
                                          'Ketidakhadiran Raport',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                            color: AppTheme.ink,
                                          ),
                                        ),
                                        if (rekap['has_override'] == true) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFEF3C7),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: const Text(
                                              'Manual',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFFB45309),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Sakit: ${safeJsonInt(rekap['sakit'])}  •  Izin: ${safeJsonInt(rekap['izin'])}  •  Alpa: ${safeJsonInt(rekap['tanpa_keterangan'])}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppTheme.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: _openOverrideKetidakhadiranModal,
                                icon: const Icon(Icons.edit_rounded, size: 16),
                                label: const Text('Edit'),
                              ),
                            ],
                          ),
                        ),
                        if (kenaikan['is_genap'] == true) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppTheme.cardBorder),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Status Kenaikan Kelas (Genap)',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: AppTheme.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        kenaikan['status'] == 'tinggal'
                                            ? 'Tinggal Kelas${(kenaikan['catatan']?.toString() ?? '').isNotEmpty ? ' • ${kenaikan['catatan']}' : ''}'
                                            : 'Naik Kelas',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: kenaikan['status'] == 'tinggal'
                                              ? const Color(0xFFDC2626)
                                              : AppTheme.emerald,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: _openKenaikanModal,
                                  icon: const Icon(Icons.tune_rounded, size: 16),
                                  label: const Text('Ubah'),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        ModernSectionHeader(
                          title: 'Riwayat Catatan Wali Kelas',
                          subtitle: '${catatanList.length} catatan tercatat',
                        ),
                        const SizedBox(height: 10),
                        if (catatanList.isEmpty)
                          const EmptyModernState(
                            icon: Icons.chat_bubble_outline_rounded,
                            title: 'Belum Ada Catatan',
                            subtitle:
                                'Ketuk tombol Tambah Catatan di bawah untuk mencatat.',
                          )
                        else
                          for (final c in catatanList) _buildCatatanCard(c),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _miniStat(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCatatanCard(Map<String, dynamic> c) {
    final id = safeJsonInt(c['id']);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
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
              const Icon(Icons.event_note_rounded,
                  size: 16, color: Color(0xFFD97706)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  c['tanggal']?.toString() ?? '-',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded,
                    color: Color(0xFFDC2626), size: 20),
                tooltip: 'Hapus catatan',
                onPressed: () async {
                  final ok = await showTugasConfirmModal(
                    context: context,
                    title: 'Hapus Catatan?',
                    message: 'Catatan wali kelas ini akan dihapus permanen.',
                  );
                  if (!ok || !mounted) return;
                  await ref
                      .read(sismikRepositoryProvider)
                      .hapusCatatanWaliKelas(id);
                  if (mounted) {
                    showTugasSnack(context, 'Catatan dihapus');
                    _load();
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            c['catatan']?.toString() ?? '',
            style: const TextStyle(
              fontSize: 13.5,
              color: AppTheme.ink,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

/// Halaman Detail Profil, Presensi, Ekstrakurikuler & Prestasi Siswa.
class DetailSiswaScreen extends ConsumerStatefulWidget {
  const DetailSiswaScreen({super.key, required this.siswaId});

  final int siswaId;

  @override
  ConsumerState<DetailSiswaScreen> createState() => _DetailSiswaScreenState();
}

class _DetailSiswaScreenState extends ConsumerState<DetailSiswaScreen> {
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
      final res =
          await ref.read(sismikRepositoryProvider).fetchDetailSiswa(widget.siswaId);
      if (!mounted) return;
      if (res['success'] != true) {
        setState(() {
          _error = res['message']?.toString() ?? 'Siswa tidak ditemukan';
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
        _error = 'Gagal memuat detail siswa: $e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = safeJsonMap(_data['siswa']);
    final prestasi = safeJsonMapList(_data['prestasi']);
    final ekskul = safeJsonMapList(_data['ekstrakurikuler']);
    final presensi = safeJsonMap(_data['presensi_summary']);

    return Scaffold(
      appBar: const AuroraGlassAppBar(
        title: 'Detail Siswa',
        gradient: AppTheme.sismikGradient,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? EmptyModernState(
                  icon: Icons.error_outline_rounded,
                  title: 'Gagal Memuat Detail',
                  subtitle: _error!,
                )
              : ResponsiveBodyFrame(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: AppTheme.sismikGradient,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            PenilaianStudentAvatar(
                              fotoExists: s['foto_exists'] == true,
                              fotoPath: s['foto_path']?.toString() ?? '',
                              initials: s['initials']?.toString() ?? 'S',
                              size: 62,
                              onTap: () => showStudentPhotoPreview(context, s),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s['nama']?.toString() ?? '-',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Rombel ${s['rombel_aktif'] ?? '-'} • Angkatan ${s['angkatan_masuk'] ?? '-'}',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                  Text(
                                    'NIS ${s['nis'] ?? '-'} • NISN ${s['nisn'] ?? '-'}',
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
                      _infoSection('Biodata & Kontak', [
                        ('Jenis Kelamin', s['jk']),
                        ('Agama', s['agama']),
                        (
                          'TTL',
                          '${s['tempat_lahir'] ?? '-'}, ${s['tgl_lahir'] ?? '-'}'
                        ),
                        ('No. HP Siswa', s['nohp_siswa']),
                        ('Email', s['email']),
                        ('Alamat', s['alamat']),
                        ('Asal Sekolah', s['asal_sekolah']),
                        ('Ayah / No. HP',
                            '${s['nama_bapak'] ?? '-'} (${s['nohp_bapak'] ?? '-'})'),
                        ('Ibu / No. HP',
                            '${s['nama_ibu'] ?? '-'} (${s['nohp_ibu'] ?? '-'})'),
                      ]),
                      if (presensi.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        _infoSection('Presensi Semester Ini', [
                          ('Hadir (H)', '${safeJsonInt(presensi['H'])} hari'),
                          ('Sakit (S)', '${safeJsonInt(presensi['S'])} hari'),
                          ('Izin (I)', '${safeJsonInt(presensi['I'])} hari'),
                          ('Tanpa Keterangan (A)',
                              '${safeJsonInt(presensi['A'])} hari'),
                          ('Hari Efektif',
                              '${safeJsonInt(presensi['efektif'])} hari'),
                        ]),
                      ],
                      const SizedBox(height: 14),
                      _listSection(
                        'Ekstrakurikuler Aktif (${ekskul.length})',
                        ekskul
                            .map((e) =>
                                '${e['nama_ekstrakurikuler'] ?? '-'} (Nilai: ${e['nilai'] ?? 'Belum dinilai'})')
                            .toList(),
                        Icons.sports_soccer_rounded,
                        const Color(0xFF059669),
                      ),
                      const SizedBox(height: 14),
                      _listSection(
                        'Prestasi Tercatat (${prestasi.length})',
                        prestasi
                            .map((p) =>
                                '${p['juara'] ?? ''} — ${p['nama_kompetisi'] ?? ''} (${p['jenjang'] ?? ''}, ${p['tanggal_pelaksanaan'] ?? ''})')
                            .toList(),
                        Icons.emoji_events_rounded,
                        const Color(0xFFD97706),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _infoSection(String title, List<(String, dynamic)> rows) {
    return Container(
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
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 10),
          for (final (k, v) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 120,
                    child: Text(
                      k,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.muted,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      (v?.toString().trim().isNotEmpty ?? false)
                          ? v.toString()
                          : '-',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.ink,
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

  Widget _listSection(
    String title,
    List<String> items,
    IconData icon,
    Color color,
  ) {
    return Container(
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
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            const Text(
              'Belum ada data tercatat.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.muted),
            )
          else
            for (final item in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, size: 16, color: color),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.ink,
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
}
