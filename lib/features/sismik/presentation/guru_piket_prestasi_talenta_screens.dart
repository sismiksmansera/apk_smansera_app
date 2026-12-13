import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/sismik_repository.dart';
import 'guru_penilaian_modals.dart';
import 'guru_tugas_tambahan_widgets.dart';
import '../../../core/utils/app_clock.dart';

/// Halaman Catatan Piket KBM Harian.
class CatatanPiketScreen extends ConsumerStatefulWidget {
  const CatatanPiketScreen({super.key});

  @override
  ConsumerState<CatatanPiketScreen> createState() => _CatatanPiketScreenState();
}

class _CatatanPiketScreenState extends ConsumerState<CatatanPiketScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = const {};
  int _selectedJam = 1;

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
      final res = await ref.read(sismikRepositoryProvider).fetchCatatanPiket();
      if (!mounted) return;
      if (res['success'] != true) {
        setState(() {
          _error = res['message']?.toString() ?? 'Tidak ada jadwal piket hari ini';
          _loading = false;
        });
        return;
      }
      final jadwalPerJam = safeJsonMap(res['jadwal_per_jam']);
      var initialJam = _selectedJam;
      if (jadwalPerJam.isNotEmpty && !jadwalPerJam.containsKey('$initialJam')) {
        final keys = jadwalPerJam.keys
            .map((k) => int.tryParse(k) ?? 99)
            .toList()
          ..sort();
        if (keys.isNotEmpty) initialJam = keys.first;
      }
      setState(() {
        _data = res;
        _selectedJam = initialJam;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Anda belum terjadwal piket KBM hari ini atau terjadi kesalahan ($e).';
        _loading = false;
      });
    }
  }

  Future<void> _openRecordModal({
    required int jamKe,
    required String namaRombel,
    required Map<String, dynamic> entry,
    required Map<String, dynamic>? existing,
  }) async {
    final statusOptions = safeJsonStringList(_data['status_options']);
    final fallbackOpts = const [
      'Hadir Tepat Waktu',
      'Hadir Terlambat',
      'Izin',
      'Tanpa Keterangan',
    ];
    final opts = statusOptions.isNotEmpty ? statusOptions : fallbackOpts;

    var status = existing?['status_kehadiran']?.toString() ?? opts.first;
    final ketCtrl =
        TextEditingController(text: existing?['keterangan']?.toString() ?? '');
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
                'Konfirmasi Kehadiran Guru',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Jam ke-$jamKe • $namaRombel\n${entry['nama_guru']} (${entry['nama_mapel']})',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.muted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              AuroraPickerField<String>(
                label: 'Status Kehadiran',
                valueText: status,
                prefixIcon: Icons.fact_check_rounded,
                accentColor: piketStatusColor(status),
                options: [
                  for (final o in opts)
                    AuroraPickerOption(
                      value: o,
                      label: o,
                      accentColor: piketStatusColor(o),
                    ),
                ],
                currentValue: status,
                onSelected: (v) => setModalState(() => status = v),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ketCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Keterangan (Opsional)',
                  hintText: 'Catatan materi, tugas pengganti, dsb...',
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
                              setModalState(() => saving = true);
                              try {
                                final res = await ref
                                    .read(sismikRepositoryProvider)
                                    .saveCatatanPiketOnline({
                                  'piket_kbm_id': _data['piket_id'],
                                  'tanggal': _data['tanggal'],
                                  'jam_ke': jamKe,
                                  'nama_guru': entry['nama_guru'],
                                  'nama_mapel': entry['nama_mapel'],
                                  'nama_rombel': namaRombel,
                                  'status_kehadiran': status,
                                  'keterangan': ketCtrl.text.trim(),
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
    ketCtrl.dispose();
    if (saved == true && mounted) {
      showTugasSnack(context, 'Catatan piket berhasil disimpan');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxJam = safeJsonInt(_data['max_jam'], 10);
    final jamSetting = safeJsonMap(_data['jam_setting']);
    final jadwalPerJam = safeJsonMap(_data['jadwal_per_jam']);
    final catatanMap = safeJsonMap(_data['catatan']);
    final piketTeam = safeJsonMapList(_data['piket_team']);
    final rombelsAtJam = safeJsonMap(jadwalPerJam['$_selectedJam']);

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Catatan Piket KBM',
        subtitle: _data.isNotEmpty
            ? '${_data['hari'] ?? ''}, ${_data['tanggal'] ?? ''}'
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
                  icon: Icons.event_busy_rounded,
                  title: 'Tidak Bertugas Piket Hari Ini',
                  subtitle: _error!,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ResponsiveBodyFrame(
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (piketTeam.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFB45309), Color(0xFFD97706)],
                              ),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Tim Piket ${_data['hari'] ?? ''} (${_data['tanggal'] ?? ''})',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final m in piketTeam)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: m['is_me'] == true
                                              ? Colors.white
                                              : Colors.white
                                                  .withValues(alpha: 0.18),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          '${m['nama_guru'] ?? '-'}${m['is_me'] == true ? ' (Anda)' : ''}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: m['is_me'] == true
                                                ? const Color(0xFFB45309)
                                                : Colors.white,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (var jam = 1; jam <= maxJam; jam++) ...[
                                ChoiceChip(
                                  label: Text('Jam $jam'),
                                  selected: _selectedJam == jam,
                                  onSelected: (_) =>
                                      setState(() => _selectedJam = jam),
                                ),
                                const SizedBox(width: 8),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (jamSetting.containsKey('$_selectedJam')) ...[
                          Text(
                            'Waktu Jam ke-$_selectedJam: ${safeJsonMap(jamSetting['$_selectedJam'])['mulai'] ?? ''} – ${safeJsonMap(jamSetting['$_selectedJam'])['selesai'] ?? ''}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.muted,
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (rombelsAtJam.isEmpty)
                          EmptyModernState(
                            icon: Icons.schedule_rounded,
                            title: 'Tidak Ada Jadwal di Jam ke-$_selectedJam',
                            subtitle:
                                'Pilih jam pelajaran lain di atas untuk melihat jadwal KBM.',
                          )
                        else
                          for (final rombelName in rombelsAtJam.keys)
                            _buildRombelSlotCard(
                              rombelName,
                              safeJsonMapList(rombelsAtJam[rombelName]),
                              catatanMap,
                            ),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildRombelSlotCard(
    String rombelName,
    List<Map<String, dynamic>> entries,
    Map<String, dynamic> catatanMap,
  ) {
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Kelas $rombelName',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: AppTheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) const Divider(height: 16),
            _buildEntryRow(rombelName, entries[i], catatanMap),
          ],
        ],
      ),
    );
  }

  Widget _buildEntryRow(
    String rombelName,
    Map<String, dynamic> entry,
    Map<String, dynamic> catatanMap,
  ) {
    final key = '$_selectedJam|${entry['nama_guru']}|$rombelName';
    final existing = catatanMap.containsKey(key)
        ? safeJsonMap(catatanMap[key])
        : null;
    final status = existing?['status_kehadiran']?.toString() ?? '';
    final color = piketStatusColor(status);

    return InkWell(
      onTap: () => _openRecordModal(
        jamKe: _selectedJam,
        namaRombel: rombelName,
        entry: entry,
        existing: existing,
      ),
      borderRadius: BorderRadius.circular(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry['nama_guru']?.toString() ?? '-',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: AppTheme.ink,
                  ),
                ),
                Text(
                  '${entry['nama_mapel'] ?? '-'}${(entry['nama_mapel_alternatif']?.toString() ?? '').isNotEmpty ? ' • ${entry['nama_mapel_alternatif']}' : ''}',
                  style: const TextStyle(fontSize: 12.5, color: AppTheme.muted),
                ),
                if ((existing?['keterangan']?.toString() ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    existing!['keterangan'].toString(),
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.ink,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: Text(
              status.isEmpty ? 'Konfirmasi' : status,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Halaman Daftar, Input, Edit & Hapus Prestasi Siswa (`ekstra` | `rombel` | `ajang_talenta`).
class PrestasiSourceScreen extends ConsumerStatefulWidget {
  const PrestasiSourceScreen({
    super.key,
    required this.type,
    required this.sourceId,
    required this.sourceNama,
  });

  final String type;
  final int sourceId;
  final String sourceNama;

  @override
  ConsumerState<PrestasiSourceScreen> createState() =>
      _PrestasiSourceScreenState();
}

class _PrestasiSourceScreenState extends ConsumerState<PrestasiSourceScreen> {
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
      final res = await ref.read(sismikRepositoryProvider).fetchListPrestasi(
            type: widget.type,
            sourceId: widget.sourceId,
          );
      if (!mounted) return;
      setState(() {
        _data = res;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat prestasi: $e';
        _loading = false;
      });
    }
  }

  Future<void> _openFormModal({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final jenjangOpts = safeJsonStringList(_data['jenjang_options']).isNotEmpty
        ? safeJsonStringList(_data['jenjang_options'])
        : const [
            'Sekolah',
            'Kecamatan',
            'Kabupaten',
            'Provinsi',
            'Nasional',
            'Internasional',
            'Lainnya',
          ];

    var siswaOptions = <Map<String, dynamic>>[];
    if (!isEdit) {
      try {
        final res = await ref
            .read(sismikRepositoryProvider)
            .fetchPrestasiSiswaOptions(
              type: widget.type,
              sourceId: widget.sourceId,
            );
        siswaOptions = safeJsonMapList(res['siswa']);
      } catch (_) {}
    }

    if (!mounted) return;

    final kompCtrl = TextEditingController(
      text: existing?['nama_kompetisi']?.toString() ??
          (_data['default_kompetisi']?.toString() ?? ''),
    );
    final juaraCtrl = TextEditingController(
      text: existing?['juara']?.toString() ?? '',
    );
    final penyCtrl = TextEditingController(
      text: existing?['penyelenggara']?.toString() ??
          (_data['default_penyelenggara']?.toString() ?? ''),
    );
    var jenjang = existing?['jenjang']?.toString() ?? jenjangOpts.first;
    var tipe = existing?['tipe_peserta']?.toString() ?? 'Single';
    var tanggal = existing?['tanggal_pelaksanaan']?.toString() ??
        DateFormat('yyyy-MM-dd').format(AppClock.now());
    final selectedSiswa = <int>{};
    var saving = false;

    final saved = await showAuroraCenterModal<bool>(
      context: context,
      maxWidth: 460,
      maxHeightFraction: 0.9,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isEdit ? 'Edit Prestasi Siswa' : 'Catat Prestasi Baru',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: kompCtrl,
                decoration: InputDecoration(
                  labelText: 'Nama Kompetisi / Lomba',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: juaraCtrl,
                decoration: InputDecoration(
                  labelText: 'Peringkat / Juara (mis. Juara 1)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: AuroraPickerField<String>(
                      label: 'Jenjang',
                      valueText: jenjang,
                      prefixIcon: Icons.military_tech_rounded,
                      compact: true,
                      options: [
                        for (final j in jenjangOpts)
                          AuroraPickerOption(value: j, label: j),
                      ],
                      currentValue: jenjang,
                      onSelected: (v) => setModalState(() => jenjang = v),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AuroraPickerField<String>(
                      label: 'Tipe',
                      valueText: tipe,
                      prefixIcon: Icons.group_rounded,
                      compact: true,
                      options: const [
                        AuroraPickerOption(value: 'Single', label: 'Single'),
                        AuroraPickerOption(value: 'Tim', label: 'Tim'),
                      ],
                      currentValue: tipe,
                      onSelected: (v) => setModalState(() => tipe = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: penyCtrl,
                decoration: InputDecoration(
                  labelText: 'Penyelenggara',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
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
                    labelText: 'Tanggal Pelaksanaan',
                    prefixIcon: const Icon(Icons.calendar_today_rounded),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(tanggal),
                ),
              ),
              if (!isEdit) ...[
                const SizedBox(height: 12),
                Text(
                  'Pilih Siswa Berprestasi (${selectedSiswa.length} dipilih)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 6),
                if (siswaOptions.isEmpty)
                  const Text(
                    'Belum ada siswa terdaftar di sumber ini.',
                    style: TextStyle(fontSize: 12, color: AppTheme.muted),
                  )
                else
                  Container(
                    constraints: const BoxConstraints(maxHeight: 170),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: siswaOptions.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, idx) {
                        final s = siswaOptions[idx];
                        final sid = safeJsonInt(s['siswa_id']);
                        return CheckboxListTile(
                          dense: true,
                          value: selectedSiswa.contains(sid),
                          activeColor: const Color(0xFFD97706),
                          onChanged: (v) {
                            setModalState(() {
                              if (v == true) {
                                selectedSiswa.add(sid);
                              } else {
                                selectedSiswa.remove(sid);
                              }
                            });
                          },
                          title: Text(
                            s['nama']?.toString() ?? '-',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${s['rombel_aktif'] ?? '-'} • NIS ${s['nis'] ?? '-'}',
                            style: const TextStyle(fontSize: 11),
                          ),
                        );
                      },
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
                              if (kompCtrl.text.trim().isEmpty ||
                                  juaraCtrl.text.trim().isEmpty ||
                                  penyCtrl.text.trim().isEmpty ||
                                  (!isEdit && selectedSiswa.isEmpty)) {
                                showTugasSnack(
                                  ctx,
                                  'Lengkapi seluruh field dan pilih siswa',
                                  isError: true,
                                );
                                return;
                              }
                              setModalState(() => saving = true);
                              final repo = ref.read(sismikRepositoryProvider);
                              final res = isEdit
                                  ? await repo.updatePrestasiOnline({
                                      'type': widget.type,
                                      'source_id': widget.sourceId,
                                      'orig_nama_kompetisi':
                                          existing['nama_kompetisi'],
                                      'orig_juara': existing['juara'],
                                      'orig_jenjang': existing['jenjang'],
                                      'orig_tanggal':
                                          existing['tanggal_pelaksanaan'],
                                      'nama_kompetisi': kompCtrl.text.trim(),
                                      'juara': juaraCtrl.text.trim(),
                                      'jenjang': jenjang,
                                      'penyelenggara': penyCtrl.text.trim(),
                                      'tanggal_pelaksanaan': tanggal,
                                      'tipe_peserta': tipe,
                                    })
                                  : await repo.inputPrestasiOnline({
                                      'type': widget.type,
                                      'source_id': widget.sourceId,
                                      'siswa_ids': selectedSiswa.toList(),
                                      'nama_kompetisi': kompCtrl.text.trim(),
                                      'juara': juaraCtrl.text.trim(),
                                      'jenjang': jenjang,
                                      'penyelenggara': penyCtrl.text.trim(),
                                      'tanggal_pelaksanaan': tanggal,
                                      'tipe_peserta': tipe,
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
                        backgroundColor: const Color(0xFFD97706),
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
    kompCtrl.dispose();
    juaraCtrl.dispose();
    penyCtrl.dispose();
    if (saved == true && mounted) {
      showTugasSnack(
        context,
        isEdit ? 'Prestasi berhasil diperbarui' : 'Prestasi berhasil dicatat',
      );
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final groups = safeJsonMapList(_data['data']);

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Prestasi ${widget.sourceNama}',
        subtitle: _data.isNotEmpty
            ? '${_data['tahun_pelajaran'] ?? ''} • ${_data['semester'] ?? ''}'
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
      floatingActionButton: _loading
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openFormModal(),
              backgroundColor: const Color(0xFFD97706),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tambah Prestasi'),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? EmptyModernState(
                  icon: Icons.error_outline_rounded,
                  title: 'Gagal Memuat Prestasi',
                  subtitle: _error!,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ResponsiveBodyFrame(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                      children: [
                        if (groups.isEmpty)
                          const EmptyModernState(
                            icon: Icons.emoji_events_outlined,
                            title: 'Belum Ada Prestasi',
                            subtitle:
                                'Ketuk Tambah Prestasi untuk mencatat raihan siswa.',
                          )
                        else
                          for (final g in groups) _buildGroupCard(g),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildGroupCard(Map<String, dynamic> g) {
    final jenjang = g['jenjang']?.toString() ?? 'Lainnya';
    final jColor = jenjangColor(jenjang);
    final siswaList = safeJsonMapList(g['siswa_list']);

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
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: jColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  jenjang,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: jColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  g['juara']?.toString() ?? '-',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFB45309),
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.edit_outlined,
                    size: 19, color: AppTheme.primary),
                onPressed: () => _openFormModal(existing: g),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded,
                    size: 19, color: Color(0xFFDC2626)),
                onPressed: () async {
                  final ok = await showTugasConfirmModal(
                    context: context,
                    title: 'Hapus Prestasi?',
                    message:
                        '${g['nama_kompetisi']} (${g['juara']}) akan dihapus.',
                  );
                  if (!ok || !mounted) return;
                  await ref.read(sismikRepositoryProvider).hapusPrestasiOnline({
                    'type': widget.type,
                    'source_id': widget.sourceId,
                    'nama_kompetisi': g['nama_kompetisi'],
                    'juara': g['juara'],
                    'jenjang': g['jenjang'],
                    'tanggal_pelaksanaan': g['tanggal_pelaksanaan'],
                  });
                  if (mounted) {
                    showTugasSnack(context, 'Prestasi berhasil dihapus');
                    _load();
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            g['nama_kompetisi']?.toString() ?? '-',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${g['penyelenggara'] ?? '-'} • ${g['tanggal_pelaksanaan'] ?? '-'} • ${g['tipe_peserta'] ?? 'Single'}',
            style: const TextStyle(fontSize: 12, color: AppTheme.muted),
          ),
          const Divider(height: 18),
          for (final s in siswaList)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  PenilaianStudentAvatar(
                    fotoExists: s['foto_exists'] == true,
                    fotoPath: s['foto_path']?.toString() ?? '',
                    initials: s['initials']?.toString() ?? 'S',
                    size: 32,
                    backgroundColor:
                        const Color(0xFFD97706).withValues(alpha: 0.14),
                    textColor: const Color(0xFFB45309),
                    onTap: () => showStudentPhotoPreview(context, s),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${s['nama'] ?? '-'} (NIS ${s['nis'] ?? '-'})',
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

/// Halaman Koordinator Ajang Talenta (OSN, FLS3N, O2SN).
class KoordinatorAjangScreen extends ConsumerStatefulWidget {
  const KoordinatorAjangScreen({
    super.key,
    required this.title,
    required this.pathSegment,
  });

  final String title;
  final String pathSegment;

  @override
  ConsumerState<KoordinatorAjangScreen> createState() =>
      _KoordinatorAjangScreenState();
}

class _KoordinatorAjangScreenState
    extends ConsumerState<KoordinatorAjangScreen> {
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
          .fetchKoordinatorAjang(widget.pathSegment);
      if (!mounted) return;
      setState(() {
        _data = res;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat data ajang: $e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = safeJsonMapList(_data['data']);
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: widget.title,
        subtitle: _data['tahun'] != null ? 'Tahun ${_data['tahun']}' : null,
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
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ResponsiveBodyFrame(
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (list.isEmpty)
                          const EmptyModernState(
                            icon: Icons.emoji_events_outlined,
                            title: 'Belum Ada Cabang Ajang Tahun Ini',
                            subtitle: 'Data ajang talenta belum tersedia.',
                          )
                        else
                          for (final a in list) _buildCard(a),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildCard(Map<String, dynamic> a) {
    final id = safeJsonInt(a['id']);
    final nama = a['nama_ajang']?.toString() ?? '-';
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
          const SizedBox(height: 3),
          Text(
            '${a['jenis_ajang'] ?? '-'} • Pembina: ${a['pembina'] ?? '-'}',
            style: const TextStyle(fontSize: 12.5, color: AppTheme.muted),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PesertaAjangScreen(
                          ajangId: id,
                          ajangNama: nama,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.groups_rounded, size: 17),
                  label: Text('${safeJsonInt(a['jumlah_peserta'])} Peserta'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PrestasiSourceScreen(
                          type: 'ajang_talenta',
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
                  label: Text('${safeJsonInt(a['jumlah_prestasi'])} Prestasi'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Halaman Daftar Peserta Ajang Talenta.
class PesertaAjangScreen extends ConsumerStatefulWidget {
  const PesertaAjangScreen({
    super.key,
    required this.ajangId,
    required this.ajangNama,
  });

  final int ajangId;
  final String ajangNama;

  @override
  ConsumerState<PesertaAjangScreen> createState() => _PesertaAjangScreenState();
}

class _PesertaAjangScreenState extends ConsumerState<PesertaAjangScreen> {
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
          await ref.read(sismikRepositoryProvider).fetchPesertaAjang(widget.ajangId);
      if (!mounted) return;
      setState(() {
        _data = res;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat peserta ajang: $e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ajang = safeJsonMap(_data['ajang']);
    final allPeserta = safeJsonMapList(_data['peserta']);
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? allPeserta
        : allPeserta
            .where((p) =>
                (p['nama']?.toString().toLowerCase().contains(q) ?? false) ||
                (p['rombel_aktif']?.toString().toLowerCase().contains(q) ??
                    false))
            .toList();

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Peserta ${widget.ajangNama}',
        subtitle: ajang.isNotEmpty
            ? '${ajang['jenis_ajang'] ?? ''} • Tahun ${ajang['tahun'] ?? ''}'
            : null,
        gradient: AppTheme.sismikGradient,
        actions: [
          AuroraGlassIconButton(
            icon: Icons.emoji_events_rounded,
            tooltip: 'Prestasi Ajang',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PrestasiSourceScreen(
                    type: 'ajang_talenta',
                    sourceId: widget.ajangId,
                    sourceNama:
                        ajang['nama_ajang']?.toString() ?? widget.ajangNama,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? EmptyModernState(
                  icon: Icons.error_outline_rounded,
                  title: 'Gagal Memuat Peserta',
                  subtitle: _error!,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ResponsiveBodyFrame(
                    child: ListView(
                      padding: const EdgeInsets.all(16),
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
                                '${allPeserta.length} Peserta Terdaftar',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: AppTheme.ink,
                                ),
                              ),
                              if ((ajang['pembina']?.toString() ?? '')
                                  .isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Pembina: ${ajang['pembina']}',
                                  style: const TextStyle(
                                      fontSize: 12.5, color: AppTheme.muted),
                                ),
                              ],
                              if ((ajang['penyelenggara']?.toString() ?? '')
                                  .isNotEmpty)
                                Text(
                                  'Penyelenggara: ${ajang['penyelenggara']}',
                                  style: const TextStyle(
                                      fontSize: 12.5, color: AppTheme.muted),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        TugasSearchField(
                          controller: _searchCtrl,
                          hintText: 'Cari nama atau rombel peserta...',
                          onChanged: (v) => setState(() => _query = v),
                        ),
                        const SizedBox(height: 12),
                        if (filtered.isEmpty)
                          const EmptyModernState(
                            icon: Icons.groups_outlined,
                            title: 'Belum Ada Peserta',
                            subtitle:
                                'Belum ada peserta terdaftar pada ajang ini.',
                          )
                        else
                          for (final p in filtered) _buildCard(p),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildCard(Map<String, dynamic> p) {
    final mapelOsn = p['mapel_osn_2026']?.toString() ?? '';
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
            fotoExists: p['foto_exists'] == true,
            fotoPath: p['foto_path']?.toString() ?? '',
            initials: p['initials']?.toString() ?? 'S',
            size: 46,
            backgroundColor: const Color(0xFF0D9488).withValues(alpha: 0.14),
            textColor: const Color(0xFF0D9488),
            onTap: () => showStudentPhotoPreview(context, p),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p['nama']?.toString() ?? '-',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${p['rombel_aktif'] ?? '-'} • NIS ${p['nis'] ?? '-'} • NISN ${p['nisn'] ?? '-'}',
                  style: const TextStyle(fontSize: 12, color: AppTheme.muted),
                ),
                if (mapelOsn.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDBEAFE),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'OSN: $mapelOsn',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
