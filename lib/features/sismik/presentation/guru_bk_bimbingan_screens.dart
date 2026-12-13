import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/sismik_repository.dart';
import 'guru_bk_akademik_screens.dart';
import 'guru_bk_widgets.dart';
import 'guru_penilaian_modals.dart';
import '../../../core/utils/app_clock.dart';

// ==================== SISWA BIMBINGAN ====================

class BkSiswaBimbinganScreen extends ConsumerStatefulWidget {
  const BkSiswaBimbinganScreen({super.key});

  @override
  ConsumerState<BkSiswaBimbinganScreen> createState() =>
      _BkSiswaBimbinganScreenState();
}

class _BkSiswaBimbinganScreenState
    extends ConsumerState<BkSiswaBimbinganScreen> {
  final _searchCtrl = TextEditingController();
  String _tingkat = '';
  List<Map<String, dynamic>> _siswa = [];
  bool _loading = true;
  String? _error;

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
      final res = await ref.read(sismikRepositoryProvider).fetchBkSiswaBimbingan(
            search: _searchCtrl.text.trim(),
            tingkat: _tingkat,
          );
      if (mounted) {
        setState(() {
          _siswa = safeJsonMapList(res['siswa']);
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(
        title: 'Siswa Bimbingan',
        subtitle: 'Daftar siswa asuh Guru BK',
        gradient: AppTheme.sismikGradient,
      ),
      body: ResponsiveBodyFrame(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onSubmitted: (_) => _load(),
                      decoration: InputDecoration(
                        hintText: 'Cari nama, NISN, atau rombel...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  _load();
                                },
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 116,
                    child: BkDatePickerField(
                      label: 'Tingkat',
                      compact: true,
                      valueText: _tingkat.isEmpty ? 'Semua' : _tingkat,
                      onTap: () async {
                        final picked = await showAuroraOptionPickerModal<String>(
                          context: context,
                          title: 'Filter Tingkat',
                          options: const [
                            AuroraPickerOption(value: '', label: 'Semua Tingkat'),
                            AuroraPickerOption(value: 'X', label: 'Kelas X'),
                            AuroraPickerOption(value: 'XI', label: 'Kelas XI'),
                            AuroraPickerOption(value: 'XII', label: 'Kelas XII'),
                          ],
                          currentValue: _tingkat,
                        );
                        if (picked != null && mounted) {
                          setState(() => _tingkat = picked);
                          _load();
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? EmptyModernState(
                          icon: Icons.error_outline_rounded,
                          title: 'Gagal memuat data',
                          subtitle: _error!,
                          action: FilledButton(
                            onPressed: _load,
                            child: const Text('Muat Ulang'),
                          ),
                        )
                      : _siswa.isEmpty
                          ? const EmptyModernState(
                              icon: Icons.groups_outlined,
                              title: 'Belum ada siswa bimbingan',
                              subtitle: 'Coba ubah kata kunci atau filter tingkat.',
                            )
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                                itemCount: _siswa.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final s = _siswa[index];
                                  final nama = (s['nama'] ?? '-').toString();
                                  final nisn = (s['nisn'] ?? '-').toString();
                                  final rombel =
                                      (s['rombel_aktif'] ?? '-').toString();
                                  final jmlCatatan =
                                      safeJsonInt(
                                          s['jumlah_catatan']);
                                  final fotoPath = s['foto_path']?.toString();
                                  final fotoExists = s['foto_exists'] == true;
                                  final initials =
                                      (s['initials'] ?? 'S').toString();

                                  return ModernCard(
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            BkCatatanBimbinganScreen(
                                          nisn: nisn,
                                          namaSiswa: nama,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        GestureDetector(
                                          onTap: () => showStudentPhotoPreview(context, s),
                                          child: PenilaianStudentAvatar(
                                            backgroundColor: AppTheme.primary,
                                            fotoPath: fotoPath ?? '',
                                            fotoExists: fotoExists,
                                            initials: initials,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                nama,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 14,
                                                  color: AppTheme.ink,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '$rombel • NISN $nisn',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: AppTheme.muted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                  horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: AppTheme.primary
                                                    .withValues(alpha: 0.12),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                '$jmlCatatan catatan',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppTheme.primaryDark,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            InkWell(
                                              onTap: () =>
                                                  Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      BkRiwayatAkademikScreen(
                                                          initialNisn: nisn),
                                                ),
                                              ),
                                              child: const Text(
                                                'Riwayat >',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppTheme.primary,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== CATATAN BIMBINGAN ====================

class BkCatatanBimbinganScreen extends ConsumerStatefulWidget {
  const BkCatatanBimbinganScreen({
    super.key,
    this.initialStatus,
    this.nisn,
    this.namaSiswa,
  });

  final String? initialStatus;
  final String? nisn;
  final String? namaSiswa;

  @override
  ConsumerState<BkCatatanBimbinganScreen> createState() =>
      _BkCatatanBimbinganScreenState();
}

class _BkCatatanBimbinganScreenState
    extends ConsumerState<BkCatatanBimbinganScreen> {
  final _searchCtrl = TextEditingController();
  late String _statusFilter;
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _statusFilter = widget.initialStatus ?? 'Semua';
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
      final repo = ref.read(sismikRepositoryProvider);
      final Map<String, dynamic> res;
      if (widget.nisn != null && widget.nisn!.isNotEmpty) {
        res = await repo.fetchBkCatatanBimbingan(nisn: widget.nisn);
      } else {
        res = await repo.fetchBkSemuaCatatan(
          status: _statusFilter,
          search: _searchCtrl.text.trim(),
        );
      }
      if (mounted) {
        setState(() {
          _items = safeJsonMapList(res['catatan']);
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Color _statusColor(String status) {
    final s = status.toLowerCase();
    if (s.contains('selesai')) return AppTheme.emerald;
    if (s.contains('proses')) return AppTheme.accentAmber;
    return const Color(0xFFDC2626);
  }

  Future<void> _openForm({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final masalahCtrl =
        TextEditingController(text: (existing?['masalah'] ?? '').toString());
    final penyelesaianCtrl = TextEditingController(
        text: (existing?['penyelesaian'] ?? '').toString());
    final tindakCtrl = TextEditingController(
        text: (existing?['tindak_lanjut'] ?? '').toString());
    String tanggal = (existing?['tanggal'] ??
            DateFormat('yyyy-MM-dd').format(AppClock.now()))
        .toString();
    String jenis = (existing?['jenis_bimbingan'] ?? 'Pribadi').toString();
    String status = (existing?['status'] ?? 'Dalam Proses').toString();

    final searchSiswaCtrl = TextEditingController();
    List<Map<String, dynamic>> searchResults = [];
    final List<Map<String, dynamic>> selectedSiswa = [];
    if (!isEdit && widget.nisn != null && widget.nisn!.isNotEmpty) {
      selectedSiswa.add({
        'nisn': widget.nisn,
        'nama': widget.namaSiswa ?? widget.nisn,
      });
    }

    final saved = await showBkFormModal<bool>(
      context: context,
      title: isEdit ? 'Edit Catatan Bimbingan' : 'Tambah Catatan Bimbingan',
      subtitle: isEdit
          ? (existing['nama_siswa'] ?? '-').toString()
          : 'Pilih satu atau beberapa siswa',
      child: StatefulBuilder(
        builder: (ctx, setModal) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!isEdit && (widget.nisn == null || widget.nisn!.isEmpty)) ...[
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: searchSiswaCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Cari nama / NISN siswa...',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () async {
                        final q = searchSiswaCtrl.text.trim();
                        if (q.length < 2) return;
                        final res = await ref
                            .read(sismikRepositoryProvider)
                            .searchBkSiswa(q);
                        setModal(() {
                          searchResults =
                              safeJsonMapList(res['siswa']);
                        });
                      },
                      child: const Text('Cari'),
                    ),
                  ],
                ),
                if (searchResults.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: searchResults.take(8).map((s) {
                      final sid = safeJsonInt(s['id']);
                      final already = selectedSiswa.any(
                          (x) => safeJsonInt(x['id']) == sid);
                      return FilterChip(
                        selected: already,
                        label: Text(
                          '${s['nama']} (${s['nisn']})',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        onSelected: (val) {
                          setModal(() {
                            if (val && !already) {
                              selectedSiswa.add(s);
                            } else if (!val) {
                              selectedSiswa.removeWhere((x) =>
                                  safeJsonInt(x['id']) == sid);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],
                if (selectedSiswa.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Dipilih: ${selectedSiswa.map((e) => e['nama']).join(', ')}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primaryDark,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
              ],
              BkDatePickerField(
                label: 'Tanggal Bimbingan',
                valueText: tanggal,
                icon: Icons.calendar_today_rounded,
                onTap: () async {
                  final dt = await showDatePicker(
                    context: ctx,
                    initialDate: DateTime.tryParse(tanggal) ?? AppClock.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (dt != null) {
                    setModal(() => tanggal = DateFormat('yyyy-MM-dd').format(dt));
                  }
                },
              ),
              const SizedBox(height: 10),
              BkDatePickerField(
                label: 'Jenis Bimbingan',
                valueText: jenis,
                onTap: () async {
                  final picked = await showAuroraOptionPickerModal<String>(
                    context: ctx,
                    title: 'Jenis Bimbingan',
                    options: const [
                      AuroraPickerOption(value: 'Pribadi', label: 'Pribadi'),
                      AuroraPickerOption(value: 'Sosial', label: 'Sosial'),
                      AuroraPickerOption(value: 'Belajar', label: 'Belajar'),
                      AuroraPickerOption(value: 'Karir', label: 'Karir'),
                      AuroraPickerOption(value: 'Lainnya', label: 'Lainnya'),
                    ],
                    currentValue: jenis,
                  );
                  if (picked != null) setModal(() => jenis = picked);
                },
              ),
              const SizedBox(height: 10),
              BkDatePickerField(
                label: 'Status Penanganan',
                valueText: status,
                onTap: () async {
                  final picked = await showAuroraOptionPickerModal<String>(
                    context: ctx,
                    title: 'Status Penanganan',
                    options: const [
                      AuroraPickerOption(
                          value: 'Belum Ditangani', label: 'Belum Ditangani'),
                      AuroraPickerOption(
                          value: 'Dalam Proses', label: 'Dalam Proses'),
                      AuroraPickerOption(value: 'Selesai', label: 'Selesai'),
                    ],
                    currentValue: status,
                  );
                  if (picked != null) setModal(() => status = picked);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: masalahCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Masalah / Permasalahan *',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: penyelesaianCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Penyelesaian / Layanan BK *',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: tindakCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Tindak Lanjut',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  if (masalahCtrl.text.trim().isEmpty ||
                      penyelesaianCtrl.text.trim().isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                          content: Text('Masalah dan penyelesaian wajib diisi.')),
                    );
                    return;
                  }
                  final repo = ref.read(sismikRepositoryProvider);
                  if (isEdit) {
                    await repo.updateBkCatatan(
                      safeJsonInt(existing['id']),
                      {
                        'tanggal': tanggal,
                        'jenis_bimbingan': jenis,
                        'status': status,
                        'masalah': masalahCtrl.text.trim(),
                        'penyelesaian': penyelesaianCtrl.text.trim(),
                        'tindak_lanjut': tindakCtrl.text.trim(),
                      },
                    );
                  } else {
                    if (selectedSiswa.isEmpty) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text('Pilih minimal 1 siswa.')),
                      );
                      return;
                    }
                    final ids = selectedSiswa
                        .map((e) => safeJsonInt(e['id']))
                        .where((id) => id > 0)
                        .toList();
                    if (ids.length > 1) {
                      await repo.storeBkCatatanMulti({
                        'siswa_ids': ids,
                        'tanggal': tanggal,
                        'jenis_bimbingan': jenis,
                        'status': status,
                        'masalah': masalahCtrl.text.trim(),
                        'penyelesaian': penyelesaianCtrl.text.trim(),
                        'tindak_lanjut': tindakCtrl.text.trim(),
                      });
                    } else {
                      await repo.storeBkCatatan({
                        'nisn': (selectedSiswa.first['nisn'] ?? '').toString(),
                        'tanggal': tanggal,
                        'jenis_bimbingan': jenis,
                        'status': status,
                        'masalah': masalahCtrl.text.trim(),
                        'penyelesaian': penyelesaianCtrl.text.trim(),
                        'tindak_lanjut': tindakCtrl.text.trim(),
                      });
                    }
                  }
                  if (ctx.mounted) Navigator.of(ctx).pop(true);
                },
                child: Text(isEdit ? 'Simpan Perubahan' : 'Simpan Catatan'),
              ),
            ],
          );
        },
      ),
    );

    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final isStudentScoped = widget.nisn != null && widget.nisn!.isNotEmpty;
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: isStudentScoped
            ? 'Bimbingan ${widget.namaSiswa ?? ''}'
            : 'Catatan Bimbingan',
        subtitle: isStudentScoped ? 'NISN ${widget.nisn}' : 'Semua catatan BK',
        gradient: AppTheme.sismikGradient,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        backgroundColor: AppTheme.primaryDark,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Catat Bimbingan'),
      ),
      body: ResponsiveBodyFrame(
        child: Column(
          children: [
            if (!isStudentScoped)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  children: [
                    TextField(
                      controller: _searchCtrl,
                      onSubmitted: (_) => _load(),
                      decoration: InputDecoration(
                        hintText: 'Cari nama siswa atau masalah...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.arrow_forward_rounded),
                          onPressed: _load,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          'Semua',
                          'Belum Ditangani',
                          'Dalam Proses',
                          'Selesai',
                        ].map((st) {
                          final active = _statusFilter == st;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              selected: active,
                              label: Text(st),
                              onSelected: (_) {
                                setState(() => _statusFilter = st);
                                _load();
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? EmptyModernState(
                          icon: Icons.error_outline_rounded,
                          title: 'Gagal memuat catatan',
                          subtitle: _error!,
                        )
                      : _items.isEmpty
                          ? const EmptyModernState(
                              icon: Icons.note_alt_outlined,
                              title: 'Belum ada catatan bimbingan',
                              subtitle: 'Ketuk tombol + untuk menambah catatan.',
                            )
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 8, 16, 84),
                                itemCount: _items.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final c = _items[index];
                                  final status =
                                      (c['status'] ?? '-').toString();
                                  final color = _statusColor(status);
                                  final nama =
                                      (c['nama_siswa'] ?? widget.namaSiswa ?? '-')
                                          .toString();

                                  return ModernCard(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            PenilaianStudentAvatar(
                                              backgroundColor: AppTheme.primary,
                                              fotoPath: (c['foto_path'] ?? '').toString(),
                                              fotoExists:
                                                  c['foto_exists'] == true,
                                              initials: (c['initials'] ?? 'S')
                                                  .toString(),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    nama,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                  Text(
                                                    '${formatBkDate(c['tanggal'])} • ${c['jenis_bimbingan'] ?? '-'}',
                                                    style: const TextStyle(
                                                      fontSize: 11.5,
                                                      color: AppTheme.muted,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 3),
                                              decoration: BoxDecoration(
                                                color:
                                                    color.withValues(alpha: 0.12),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                status,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: color,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          'Masalah: ${c['masalah'] ?? '-'}',
                                          style: const TextStyle(
                                              fontSize: 13,
                                              color: AppTheme.ink),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Penyelesaian: ${c['penyelesaian'] ?? '-'}',
                                          style: const TextStyle(
                                              fontSize: 12.5,
                                              color: AppTheme.muted),
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.end,
                                          children: [
                                            TextButton.icon(
                                              onPressed: () =>
                                                  _openForm(existing: c),
                                              icon: const Icon(
                                                  Icons.edit_rounded,
                                                  size: 16),
                                              label: const Text('Edit'),
                                            ),
                                            TextButton.icon(
                                              onPressed: () async {
                                                await ref
                                                    .read(
                                                        sismikRepositoryProvider)
                                                    .deleteBkCatatan(
                                                        safeJsonInt(
                                                                c['id']));
                                                _load();
                                              },
                                              icon: const Icon(
                                                  Icons.delete_outline_rounded,
                                                  size: 16,
                                                  color: Color(0xFFDC2626)),
                                              label: const Text(
                                                'Hapus',
                                                style: TextStyle(
                                                    color: Color(0xFFDC2626)),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== PANGGILAN ORTU ====================

class BkPanggilanOrtuScreen extends ConsumerStatefulWidget {
  const BkPanggilanOrtuScreen({super.key});

  @override
  ConsumerState<BkPanggilanOrtuScreen> createState() =>
      _BkPanggilanOrtuScreenState();
}

class _BkPanggilanOrtuScreenState extends ConsumerState<BkPanggilanOrtuScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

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
          await ref.read(sismikRepositoryProvider).fetchBkPanggilanOrtu();
      if (mounted) {
        setState(() {
          _items = safeJsonMapList(res['panggilan']);
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _openForm({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final perihalCtrl =
        TextEditingController(text: (existing?['perihal'] ?? '').toString());
    final alasanCtrl =
        TextEditingController(text: (existing?['alasan'] ?? '').toString());
    final jamCtrl = TextEditingController(
        text: (existing?['jam_panggilan'] ?? '08:00').toString());
    final tempatCtrl = TextEditingController(
        text: (existing?['tempat'] ?? 'Ruang BK').toString());
    String tanggal = (existing?['tanggal_panggilan'] ??
            DateFormat('yyyy-MM-dd').format(AppClock.now()))
        .toString();
    String status = (existing?['status'] ?? 'Menunggu').toString();

    final searchCtrl = TextEditingController();
    List<Map<String, dynamic>> results = [];
    Map<String, dynamic>? pickedSiswa;

    final saved = await showBkFormModal<bool>(
      context: context,
      title: isEdit ? 'Edit Panggilan Ortu' : 'Buat Panggilan Ortu',
      child: StatefulBuilder(
        builder: (ctx, setModal) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!isEdit) ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: searchCtrl,
                      decoration: const InputDecoration(
                          hintText: 'Cari nama / NISN siswa...'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      final q = searchCtrl.text.trim();
                      if (q.length < 2) return;
                      final res = await ref
                          .read(sismikRepositoryProvider)
                          .searchBkSiswa(q);
                      setModal(() => results =
                          safeJsonMapList(res['siswa']));
                    },
                    child: const Text('Cari'),
                  ),
                ],
              ),
              if (results.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: results.take(6).map((s) {
                    final sel = pickedSiswa?['id'] == s['id'];
                    return ChoiceChip(
                      selected: sel,
                      label: Text('${s['nama']}'),
                      onSelected: (_) => setModal(() => pickedSiswa = s),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 10),
            ],
            TextField(
              controller: perihalCtrl,
              decoration: const InputDecoration(labelText: 'Perihal *'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: alasanCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Alasan Panggilan *'),
            ),
            const SizedBox(height: 10),
            BkDatePickerField(
              label: 'Tanggal Panggilan',
              valueText: tanggal,
              icon: Icons.calendar_today_rounded,
              onTap: () async {
                final dt = await showDatePicker(
                  context: ctx,
                  initialDate: DateTime.tryParse(tanggal) ?? AppClock.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2035),
                );
                if (dt != null) {
                  setModal(() => tanggal = DateFormat('yyyy-MM-dd').format(dt));
                }
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: jamCtrl,
                    decoration: const InputDecoration(labelText: 'Jam'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: tempatCtrl,
                    decoration: const InputDecoration(labelText: 'Tempat'),
                  ),
                ),
              ],
            ),
            if (isEdit) ...[
              const SizedBox(height: 10),
              BkDatePickerField(
                label: 'Status',
                valueText: status,
                onTap: () async {
                  final p = await showAuroraOptionPickerModal<String>(
                    context: ctx,
                    title: 'Status Panggilan',
                    options: const [
                      AuroraPickerOption(value: 'Menunggu', label: 'Menunggu'),
                      AuroraPickerOption(value: 'Hadir', label: 'Hadir'),
                      AuroraPickerOption(
                          value: 'Tidak Hadir', label: 'Tidak Hadir'),
                      AuroraPickerOption(value: 'Selesai', label: 'Selesai'),
                    ],
                    currentValue: status,
                  );
                  if (p != null) setModal(() => status = p);
                },
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                if (perihalCtrl.text.trim().isEmpty ||
                    alasanCtrl.text.trim().isEmpty) {
                  return;
                }
                final repo = ref.read(sismikRepositoryProvider);
                if (isEdit) {
                  await repo.updateBkPanggilanOrtu(
                    safeJsonInt(existing['id']),
                    {
                      'perihal': perihalCtrl.text.trim(),
                      'alasan': alasanCtrl.text.trim(),
                      'tanggal_panggilan': tanggal,
                      'jam_panggilan': jamCtrl.text.trim(),
                      'tempat': tempatCtrl.text.trim(),
                      'status': status,
                    },
                  );
                } else {
                  if (pickedSiswa == null) return;
                  await repo.storeBkPanggilanOrtu({
                    'nisn': (pickedSiswa!['nisn'] ?? '').toString(),
                    'perihal': perihalCtrl.text.trim(),
                    'alasan': alasanCtrl.text.trim(),
                    'tanggal_panggilan': tanggal,
                    'jam_panggilan': jamCtrl.text.trim(),
                    'tempat': tempatCtrl.text.trim(),
                  });
                }
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              },
              child: Text(isEdit ? 'Simpan Perubahan' : 'Buat Panggilan'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(
        title: 'Panggilan Orang Tua',
        subtitle: 'Surat & jadwal pemanggilan wali murid',
        gradient: AppTheme.sismikGradient,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        backgroundColor: AppTheme.primaryDark,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Panggil Ortu'),
      ),
      body: ResponsiveBodyFrame(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? EmptyModernState(
                    icon: Icons.error_outline_rounded,
                    title: 'Gagal memuat data',
                    subtitle: _error!,
                  )
                : _items.isEmpty
                    ? const EmptyModernState(
                        icon: Icons.mark_email_read_outlined,
                        title: 'Belum ada panggilan orang tua',
                        subtitle: 'Ketuk + untuk membuat surat panggilan.',
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 84),
                          itemCount: _items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final p = _items[index];
                            final st = (p['status'] ?? 'Menunggu').toString();
                            final color = st == 'Hadir' || st == 'Selesai'
                                ? AppTheme.emerald
                                : AppTheme.accentAmber;
                            return ModernCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      PenilaianStudentAvatar(
                                        backgroundColor: AppTheme.primary,
                                        fotoPath: (p['foto_path'] ?? '').toString(),
                                        fotoExists: p['foto_exists'] == true,
                                        initials:
                                            (p['initials'] ?? 'S').toString(),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              (p['nama_siswa'] ?? '-')
                                                  .toString(),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 14,
                                              ),
                                            ),
                                            Text(
                                              '${formatBkDate(p['tanggal_panggilan'])} • ${p['jam_panggilan'] ?? '-'} • ${p['tempat'] ?? '-'}',
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                color: AppTheme.muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: color.withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          st,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: color,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Perihal: ${p['perihal'] ?? '-'}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13),
                                  ),
                                  Text(
                                    'Alasan: ${p['alasan'] ?? '-'}',
                                    style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppTheme.muted),
                                  ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      TextButton(
                                        onPressed: () => _openForm(existing: p),
                                        child: const Text('Edit'),
                                      ),
                                      TextButton(
                                        onPressed: () async {
                                          await ref
                                              .read(sismikRepositoryProvider)
                                              .deleteBkPanggilanOrtu(
                                                  safeJsonInt(
                                                      p['id']));
                                          _load();
                                        },
                                        child: const Text('Hapus',
                                            style:
                                                TextStyle(color: Color(0xFFDC2626))),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
      ),
    );
  }
}

// ==================== PELANGGARAN SISWA ====================

class BkPelanggaranScreen extends ConsumerStatefulWidget {
  const BkPelanggaranScreen({super.key});

  @override
  ConsumerState<BkPelanggaranScreen> createState() => _BkPelanggaranScreenState();
}

class _BkPelanggaranScreenState extends ConsumerState<BkPelanggaranScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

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
          await ref.read(sismikRepositoryProvider).fetchBkPelanggaran();
      if (mounted) {
        setState(() {
          _items = safeJsonMapList(res['pelanggaran']);
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _openForm({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    String tanggal = (existing?['tanggal'] ??
            DateFormat('yyyy-MM-dd').format(AppClock.now()))
        .toString();
    String jenis =
        (existing?['jenis_pelanggaran'] ?? 'Keterlambatan').toString();
    final deskCtrl =
        TextEditingController(text: (existing?['deskripsi'] ?? '').toString());
    final sanksiCtrl =
        TextEditingController(text: (existing?['sanksi'] ?? '').toString());

    final searchCtrl = TextEditingController();
    List<Map<String, dynamic>> searchResults = [];
    final List<Map<String, dynamic>> selectedSiswa = [];

    final saved = await showBkFormModal<bool>(
      context: context,
      title: isEdit ? 'Edit Pelanggaran' : 'Catat Pelanggaran Siswa',
      child: StatefulBuilder(
        builder: (ctx, setModal) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!isEdit) ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: searchCtrl,
                      decoration: const InputDecoration(
                          hintText: 'Cari nama / NISN siswa...'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      final q = searchCtrl.text.trim();
                      if (q.length < 2) return;
                      final res = await ref
                          .read(sismikRepositoryProvider)
                          .searchBkSiswa(q);
                      setModal(() => searchResults =
                          safeJsonMapList(res['siswa']));
                    },
                    child: const Text('Cari'),
                  ),
                ],
              ),
              if (searchResults.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: searchResults.take(8).map((s) {
                    final sid = safeJsonInt(s['id']);
                    final already = selectedSiswa.any(
                        (x) => safeJsonInt(x['id']) == sid);
                    return FilterChip(
                      selected: already,
                      label: Text('${s['nama']}'),
                      onSelected: (v) {
                        setModal(() {
                          if (v && !already) {
                            selectedSiswa.add(s);
                          } else if (!v) {
                            selectedSiswa.removeWhere((x) =>
                                safeJsonInt(x['id']) == sid);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 10),
            ],
            BkDatePickerField(
              label: 'Tanggal',
              valueText: tanggal,
              icon: Icons.calendar_today_rounded,
              onTap: () async {
                final dt = await showDatePicker(
                  context: ctx,
                  initialDate: DateTime.tryParse(tanggal) ?? AppClock.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2035),
                );
                if (dt != null) {
                  setModal(() => tanggal = DateFormat('yyyy-MM-dd').format(dt));
                }
              },
            ),
            const SizedBox(height: 10),
            BkDatePickerField(
              label: 'Jenis Pelanggaran',
              valueText: jenis,
              onTap: () async {
                final p = await showAuroraOptionPickerModal<String>(
                  context: ctx,
                  title: 'Jenis Pelanggaran',
                  options: const [
                    AuroraPickerOption(
                        value: 'Keterlambatan', label: 'Keterlambatan'),
                    AuroraPickerOption(
                        value: 'Perusakan Fasilitas Sekolah',
                        label: 'Perusakan Fasilitas Sekolah'),
                    AuroraPickerOption(
                        value: 'Penyebaran Konten Hoax',
                        label: 'Penyebaran Konten Hoax'),
                    AuroraPickerOption(
                        value: 'Penyebaran Konten Asusila',
                        label: 'Penyebaran Konten Asusila'),
                    AuroraPickerOption(value: 'Kriminal', label: 'Kriminal'),
                    AuroraPickerOption(value: 'Lainnya', label: 'Lainnya'),
                  ],
                  currentValue: jenis,
                );
                if (p != null) setModal(() => jenis = p);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: deskCtrl,
              maxLines: 3,
              decoration:
                  const InputDecoration(labelText: 'Deskripsi Pelanggaran *'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: sanksiCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Sanksi / Pembinaan'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                if (deskCtrl.text.trim().isEmpty) return;
                final repo = ref.read(sismikRepositoryProvider);
                if (isEdit) {
                  await repo.updateBkPelanggaran(
                    safeJsonInt(existing['id']),
                    {
                      'tanggal': tanggal,
                      'jenis_pelanggaran': jenis,
                      'deskripsi': deskCtrl.text.trim(),
                      'sanksi': sanksiCtrl.text.trim(),
                    },
                  );
                } else {
                  final ids = selectedSiswa
                      .map((e) => safeJsonInt(e['id']))
                      .where((id) => id > 0)
                      .toList();
                  if (ids.isEmpty) return;
                  await repo.storeBkPelanggaran({
                    'siswa_ids': ids,
                    'tanggal': tanggal,
                    'jenis_pelanggaran': jenis,
                    'deskripsi': deskCtrl.text.trim(),
                    'sanksi': sanksiCtrl.text.trim(),
                  });
                }
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              },
              child: Text(isEdit ? 'Simpan Perubahan' : 'Simpan Pelanggaran'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(
        title: 'Pelanggaran Siswa',
        subtitle: 'Catatan pelanggaran & pembinaan',
        gradient: AppTheme.sismikGradient,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        backgroundColor: const Color(0xFFDC2626),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Catat Pelanggaran'),
      ),
      body: ResponsiveBodyFrame(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? EmptyModernState(
                    icon: Icons.error_outline_rounded,
                    title: 'Gagal memuat pelanggaran',
                    subtitle: _error!,
                  )
                : _items.isEmpty
                    ? const EmptyModernState(
                        icon: Icons.verified_user_outlined,
                        title: 'Belum ada catatan pelanggaran',
                        subtitle: 'Ketuk + untuk mencatat pelanggaran siswa.',
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 84),
                          itemCount: _items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final p = _items[index];
                            final siswaList = safeJsonMapList(
                                p['siswa_list']);
                            return ModernCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFDC2626)
                                              .withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          (p['jenis_pelanggaran'] ?? '-')
                                              .toString(),
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFFDC2626),
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        formatBkDate(p['tanggal']),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  if (siswaList.isNotEmpty)
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        ...siswaList.take(3).map((s) {
                                          return Chip(
                                            avatar: PenilaianStudentAvatar(
                                              backgroundColor: AppTheme.primary,
                                              fotoPath: (s['foto_path'] ?? '').toString(),
                                              fotoExists: s['foto_exists'] == true,
                                              initials: (s['initials'] ?? 'S').toString(),
                                              size: 24,
                                            ),
                                            label: Text(
                                              '${s['nama'] ?? '-'}',
                                              style: const TextStyle(fontSize: 11.5),
                                            ),
                                          );
                                        }),
                                        if (siswaList.length > 3)
                                          ActionChip(
                                            label: Text(
                                              '+${siswaList.length - 3} siswa lainnya',
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: AppTheme.primaryDark,
                                              ),
                                            ),
                                            onPressed: () {
                                              showBkFormModal<void>(
                                                context: context,
                                                title: 'Daftar Siswa Pelanggaran',
                                                subtitle: '${siswaList.length} siswa tercatat',
                                                child: Column(
                                                  children: siswaList.map((s) {
                                                    return ListTile(
                                                      dense: true,
                                                      leading: PenilaianStudentAvatar(
                                                        backgroundColor: AppTheme.primary,
                                                        fotoPath: (s['foto_path'] ?? '').toString(),
                                                        fotoExists: s['foto_exists'] == true,
                                                        initials: (s['initials'] ?? 'S').toString(),
                                                        size: 32,
                                                      ),
                                                      title: Text((s['nama'] ?? '-').toString()),
                                                      subtitle: Text('${s['rombel'] ?? '-'} • ${s['nisn'] ?? '-'}'),
                                                    );
                                                  }).toList(),
                                                ),
                                              );
                                            },
                                          ),
                                      ],
                                    ),
                                  const SizedBox(height: 6),
                                  Text(
                                    (p['deskripsi'] ?? '-').toString(),
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                  if ((p['sanksi'] ?? '')
                                      .toString()
                                      .trim()
                                      .isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Sanksi: ${p['sanksi']}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.muted,
                                      ),
                                    ),
                                  ],
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      TextButton(
                                        onPressed: () => _openForm(existing: p),
                                        child: const Text('Edit'),
                                      ),
                                      TextButton(
                                        onPressed: () async {
                                          await ref
                                              .read(sismikRepositoryProvider)
                                              .deleteBkPelanggaran(
                                                  safeJsonInt(
                                                      p['id']));
                                          _load();
                                        },
                                        child: const Text('Hapus',
                                            style:
                                                TextStyle(color: Color(0xFFDC2626))),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
      ),
    );
  }
}

// ==================== JURNAL HARIAN & MANUAL ====================

class BkJurnalScreen extends ConsumerStatefulWidget {
  const BkJurnalScreen({super.key});

  @override
  ConsumerState<BkJurnalScreen> createState() => _BkJurnalScreenState();
}

class _BkJurnalScreenState extends ConsumerState<BkJurnalScreen> {
  List<Map<String, dynamic>> _harian = [];
  List<Map<String, dynamic>> _manual = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final repo = ref.read(sismikRepositoryProvider);
      final h = await repo.fetchBkJurnalHarian();
      final m = await repo.fetchBkJurnalManual();
      if (mounted) {
        setState(() {
          _harian = safeJsonMapList(h['jurnal']);
          _manual = safeJsonMapList(m['jurnal']);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openManualForm({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    String tanggal = (existing?['tanggal'] ??
            DateFormat('yyyy-MM-dd').format(AppClock.now()))
        .toString();
    String jenisAktivitas = (existing?['jenis_aktivitas'] ?? 'Rapat/Koordinasi').toString();
    String tipeSubyek = (existing?['tipe_subyek'] ?? 'Lainnya').toString();
    final namaCtrl = TextEditingController(
        text: (existing?['subyek_manual'] ?? existing?['nama_subyek'] ?? '').toString());
    final uraianCtrl = TextEditingController(
        text: (existing?['deskripsi'] ?? '').toString());
    final ketCtrl = TextEditingController(
        text: (existing?['keterangan'] ?? '').toString());

    final saved = await showBkFormModal<bool>(
      context: context,
      title: isEdit ? 'Edit Jurnal Manual' : 'Tambah Jurnal Manual',
      child: StatefulBuilder(
        builder: (ctx, setModal) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BkDatePickerField(
              label: 'Tanggal',
              valueText: tanggal,
              icon: Icons.calendar_today_rounded,
              onTap: () async {
                final dt = await showDatePicker(
                  context: ctx,
                  initialDate: DateTime.tryParse(tanggal) ?? AppClock.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2035),
                );
                if (dt != null) {
                  setModal(() => tanggal = DateFormat('yyyy-MM-dd').format(dt));
                }
              },
            ),
            const SizedBox(height: 10),
            BkDatePickerField(
              label: 'Jenis Aktivitas',
              valueText: jenisAktivitas,
              onTap: () async {
                final p = await showAuroraOptionPickerModal<String>(
                  context: ctx,
                  title: 'Jenis Aktivitas',
                  options: const [
                    AuroraPickerOption(value: 'Konseling Individu', label: 'Konseling Individu'),
                    AuroraPickerOption(value: 'Konseling Kelompok', label: 'Konseling Kelompok'),
                    AuroraPickerOption(value: 'Bimbingan Klasikal', label: 'Bimbingan Klasikal'),
                    AuroraPickerOption(value: 'Home Visit', label: 'Home Visit'),
                    AuroraPickerOption(value: 'Konferensi Kasus', label: 'Konferensi Kasus'),
                    AuroraPickerOption(value: 'Rapat/Koordinasi', label: 'Rapat/Koordinasi'),
                    AuroraPickerOption(value: 'Konsultasi Ortu', label: 'Konsultasi Ortu'),
                    AuroraPickerOption(value: 'Lainnya', label: 'Lainnya'),
                  ],
                  currentValue: jenisAktivitas,
                );
                if (p != null) setModal(() => jenisAktivitas = p);
              },
            ),
            const SizedBox(height: 10),
            BkDatePickerField(
              label: 'Tipe Subyek',
              valueText: tipeSubyek,
              onTap: () async {
                final p = await showAuroraOptionPickerModal<String>(
                  context: ctx,
                  title: 'Tipe Subyek',
                  options: const [
                    AuroraPickerOption(value: 'Siswa', label: 'Siswa'),
                    AuroraPickerOption(value: 'Orang Tua', label: 'Orang Tua'),
                    AuroraPickerOption(value: 'Guru/Staf', label: 'Guru / Staf'),
                    AuroraPickerOption(value: 'Lainnya', label: 'Lainnya'),
                  ],
                  currentValue: tipeSubyek,
                );
                if (p != null) setModal(() => tipeSubyek = p);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: namaCtrl,
              decoration:
                  const InputDecoration(labelText: 'Subyek / Pihak Terkait'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: uraianCtrl,
              maxLines: 3,
              decoration:
                  const InputDecoration(labelText: 'Deskripsi Kegiatan BK *'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ketCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Keterangan'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                if (uraianCtrl.text.trim().isEmpty) return;
                final repo = ref.read(sismikRepositoryProvider);
                final payload = {
                  'tanggal': tanggal,
                  'jenis_aktivitas': jenisAktivitas,
                  'tipe_subyek': tipeSubyek,
                  'subyek_manual': namaCtrl.text.trim(),
                  'deskripsi': uraianCtrl.text.trim(),
                  'keterangan': ketCtrl.text.trim(),
                };
                if (isEdit) {
                  await repo.updateBkJurnalManual(
                      safeJsonInt(existing['id']), payload);
                } else {
                  await repo.storeBkJurnalManual(payload);
                }
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              },
              child: Text(isEdit ? 'Simpan Perubahan' : 'Simpan Jurnal'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: const AuroraGlassAppBar(
          title: 'Jurnal BK',
          subtitle: 'Jurnal harian otomatis & jurnal manual',
          gradient: AppTheme.sismikGradient,
          bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: 'Jurnal Harian'),
              Tab(text: 'Jurnal Manual'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _openManualForm(),
          backgroundColor: AppTheme.primaryDark,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Jurnal Manual'),
        ),
        body: ResponsiveBodyFrame(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : TabBarView(
                  children: [
                    _harian.isEmpty
                        ? const EmptyModernState(
                            icon: Icons.menu_book_outlined,
                            title: 'Belum ada aktivitas jurnal bulan ini',
                            subtitle:
                                'Aktivitas bimbingan, panggilan ortu, dan pelanggaran muncul otomatis di sini.',
                          )
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 16, 16, 84),
                              itemCount: _harian.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (_, i) {
                                final e = _harian[i];
                                return ModernCard(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: AppTheme.primary
                                                  .withValues(alpha: 0.12),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              (e['jenis'] ?? '-').toString(),
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: AppTheme.primaryDark,
                                              ),
                                            ),
                                          ),
                                          const Spacer(),
                                          Text(
                                            formatBkDate(e['tanggal']),
                                            style: const TextStyle(
                                                fontSize: 12,
                                                color: AppTheme.muted),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        (e['nama_siswa'] ?? '-').toString(),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        (e['uraian'] ?? '-').toString(),
                                        style: const TextStyle(
                                            fontSize: 12.5,
                                            color: AppTheme.muted),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                    _manual.isEmpty
                        ? const EmptyModernState(
                            icon: Icons.edit_note_rounded,
                            title: 'Belum ada jurnal manual',
                            subtitle: 'Ketuk + untuk mencatat kegiatan BK manual.',
                          )
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 16, 16, 84),
                              itemCount: _manual.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (_, i) {
                                final m = _manual[i];
                                return ModernCard(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${m['jenis_aktivitas'] ?? '-'} • ${m['nama_subyek'] ?? '-'}',
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 13.5),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            formatBkDate(m['tanggal']),
                                            style: const TextStyle(
                                                fontSize: 12,
                                                color: AppTheme.muted),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text((m['deskripsi'] ?? '-').toString()),
                                      if ((m['keterangan'] ?? '').toString().trim().isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          'Ket: ${m['keterangan']}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppTheme.muted,
                                          ),
                                        ),
                                      ],
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          TextButton(
                                            onPressed: () =>
                                                _openManualForm(existing: m),
                                            child: const Text('Edit'),
                                          ),
                                          TextButton(
                                            onPressed: () async {
                                              await ref
                                                  .read(
                                                      sismikRepositoryProvider)
                                                  .deleteBkJurnalManual(
                                                      safeJsonInt(
                                                              m['id']));
                                              _load();
                                            },
                                            child: const Text('Hapus',
                                                style: TextStyle(
                                                    color: Color(0xFFDC2626))),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                  ],
                ),
        ),
      ),
    );
  }
}
