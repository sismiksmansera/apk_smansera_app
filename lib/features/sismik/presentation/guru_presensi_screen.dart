import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/sismik_repository.dart';

/// Halaman utama Presensi Siswa Guru (menyerupai `/guru/presensi-selector` di web):
/// 1. Pilih Mata Pelajaran & Rombel
/// 2. Lihat rekap presensi yang telah dilakukan + ketuk siswa untuk lihat & ubah riwayat pertemuan
/// 3. Tombol "Buat Presensi Baru" yang membuka halaman input presensi lengkap dengan JP & tanggal
class GuruPresensiScreen extends ConsumerStatefulWidget {
  const GuruPresensiScreen({super.key});

  @override
  ConsumerState<GuruPresensiScreen> createState() => _GuruPresensiScreenState();
}

class _GuruPresensiScreenState extends ConsumerState<GuruPresensiScreen> {
  List<Map<String, dynamic>> _mapelList = [];
  List<Map<String, dynamic>> _rombelList = [];
  List<Map<String, dynamic>> _rekapList = [];

  Map<String, dynamic>? _selectedMapel;
  Map<String, dynamic>? _selectedRombel;
  bool _loadingInit = true;
  bool _loadingRekap = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMapel();
  }

  Future<void> _loadMapel() async {
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchGuruSection(
            '/guru/presensi-selector',
            'sismik:guru:presensi_mapel',
          );
      final list = (res.data['mapel_list'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _mapelList = list;
          _loadingInit = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadingInit = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _loadRombel(Map<String, dynamic> mapel) async {
    setState(() {
      _selectedMapel = mapel;
      _selectedRombel = null;
      _rombelList = [];
      _rekapList = [];
      _error = null;
    });
    try {
      final idMapel = mapel['id'] ?? mapel['id_mapel'];
      final res = await ref.read(sismikRepositoryProvider).fetchGuruSection(
            '/guru/presensi-selector/rombel',
            'sismik:guru:presensi_rombel:$idMapel',
            query: {'id_mapel': idMapel},
          );
      final list = (res.data['rombel_list'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() => _rombelList = list);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _loadRekap() async {
    if (_selectedMapel == null || _selectedRombel == null) return;
    setState(() {
      _loadingRekap = true;
      _error = null;
    });
    try {
      final idRombel = _selectedRombel!['id'];
      final namaMapel =
          _selectedMapel!['nama_mapel']?.toString() ?? _selectedMapel!['mapel']?.toString() ?? '';
      final res = await ref.read(sismikRepositoryProvider).fetchPresensiRekapData(
            idRombel: idRombel,
            mapel: namaMapel,
          );
      final list = (res['data'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _rekapList = list;
          _loadingRekap = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadingRekap = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _openCreatePresensi() async {
    if (_selectedMapel == null || _selectedRombel == null) return;
    final namaMapel =
        _selectedMapel!['nama_mapel']?.toString() ?? _selectedMapel!['mapel']?.toString() ?? '';
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _BuatPresensiScreen(
          idRombel: _selectedRombel!['id'],
          namaRombel: _selectedRombel!['nama_rombel']?.toString() ?? '-',
          mapel: namaMapel,
        ),
      ),
    );
    if (changed == true) {
      _loadRekap();
    }
  }

  Future<void> _openDetailSiswa(Map<String, dynamic> siswa) async {
    if (_selectedMapel == null || _selectedRombel == null) return;
    final namaMapel =
        _selectedMapel!['nama_mapel']?.toString() ?? _selectedMapel!['mapel']?.toString() ?? '';
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _DetailPresensiSiswaScreen(
          siswaId: (siswa['siswa_id'] as num?)?.toInt() ?? (siswa['id'] as num).toInt(),
          namaSiswa: siswa['nama']?.toString() ?? '-',
          idRombel: _selectedRombel!['id'],
          mapel: namaMapel,
        ),
      ),
    );
    if (changed == true) {
      _loadRekap();
    }
  }

  Color _badgeColor(String? warna) {
    switch (warna) {
      case 'success':
        return const Color(0xFF0D9488);
      case 'warning':
        return const Color(0xFFD97706);
      default:
        return Colors.red.shade700;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(
        title: 'Presensi Siswa',
        subtitle: 'Rekap per kelas & input JP mengajar',
        gradient: AppTheme.sismikGradient,
      ),
      floatingActionButton: (_selectedMapel != null && _selectedRombel != null)
          ? FloatingActionButton.extended(
              onPressed: _openCreatePresensi,
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Buat Presensi', style: TextStyle(fontSize: 12.5)),
            )
          : null,
      body: _loadingInit
          ? const Center(child: CircularProgressIndicator())
          : ResponsiveBodyFrame(
              child: RefreshIndicator(
                onRefresh: _loadRekap,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 80),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.cardBorder),
                        boxShadow: AppTheme.softShadow(),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DropdownButtonFormField<Map<String, dynamic>>(
                            initialValue: _selectedMapel,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Mata Pelajaran',
                              prefixIcon: Icon(Icons.menu_book_rounded, size: 17),
                            ),
                            items: _mapelList
                                .map(
                                  (m) => DropdownMenuItem(
                                    value: m,
                                    child: Text(
                                      m['nama_mapel']?.toString() ?? m['mapel']?.toString() ?? '-',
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
                            key: ValueKey('presensi_rombel_${_selectedMapel?['id']}_${_rombelList.length}'),
                            initialValue: _selectedRombel,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Rombel / Kelas',
                              prefixIcon: Icon(Icons.groups_rounded, size: 17),
                            ),
                            items: _rombelList
                                .map(
                                  (r) => DropdownMenuItem(
                                    value: r,
                                    child: Text(
                                      r['nama_rombel']?.toString() ?? '-',
                                      style: const TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              setState(() => _selectedRombel = v);
                              if (v != null) _loadRekap();
                            },
                          ),
                          if (_selectedMapel != null && _selectedRombel != null) ...[
                            const SizedBox(height: 11),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _loadingRekap ? null : _loadRekap,
                                    icon: const Icon(Icons.refresh_rounded, size: 16),
                                    label: const Text('Muat Rekap', style: TextStyle(fontSize: 11.5)),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: _openCreatePresensi,
                                    icon: const Icon(Icons.edit_calendar_rounded, size: 16),
                                    label: const Text('Presensi Baru', style: TextStyle(fontSize: 11.5)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: Color(0xFF991B1B), fontSize: 11.5),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    if (_loadingRekap)
                      const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
                    else if (_rekapList.isNotEmpty) ...[
                      ModernSectionHeader(
                        title: 'Rekap Presensi Siswa',
                        subtitle: 'Ketuk kartu siswa untuk lihat & ubah riwayat pertemuan',
                        accentColor: AppTheme.secondary,
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: AppTheme.secondary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${_rekapList.length} Siswa',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.secondary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ..._rekapList.map((s) {
                        final pct = num.tryParse('${s['persentase'] ?? 0}') ?? 0;
                        final color = _badgeColor(s['warna_kartu']?.toString());
                        return Container(
                          margin: const EdgeInsets.only(bottom: 9),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: AppTheme.cardBorder),
                            boxShadow: AppTheme.softShadow(color),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(15),
                              onTap: () => _openDetailSiswa(s),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 38,
                                          height: 38,
                                          decoration: BoxDecoration(
                                            color: color.withValues(alpha: 0.12),
                                            shape: BoxShape.circle,
                                            border: Border.all(color: color.withValues(alpha: 0.25)),
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            s['initials']?.toString() ?? 'S',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: color,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                s['nama']?.toString() ?? '-',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 12.8,
                                                  color: AppTheme.ink,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              Text(
                                                'Total ${s['total_presensi'] ?? 0}× pertemuan tercatat',
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  color: AppTheme.muted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: color.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            '$pct%',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: color,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 9),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: (pct.clamp(0, 100)) / 100.0,
                                        minHeight: 4.5,
                                        backgroundColor: const Color(0xFFF1F5F9),
                                        color: color,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 5,
                                      runSpacing: 4,
                                      children: [
                                        _PresensiStatusPill(code: 'H', count: s['hadir'] ?? 0, color: const Color(0xFF059669)),
                                        _PresensiStatusPill(code: 'D', count: s['dispen'] ?? 0, color: const Color(0xFF2563EB)),
                                        _PresensiStatusPill(code: 'I', count: s['izin'] ?? 0, color: const Color(0xFF0891B2)),
                                        _PresensiStatusPill(code: 'S', count: s['sakit'] ?? 0, color: const Color(0xFFD97706)),
                                        _PresensiStatusPill(code: 'A', count: s['alfa'] ?? 0, color: const Color(0xFFDC2626)),
                                        _PresensiStatusPill(code: 'B', count: s['bolos'] ?? 0, color: const Color(0xFF7C3AED)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ] else if (_selectedRombel != null)
                      const EmptyModernState(
                        icon: Icons.event_available_rounded,
                        title: 'Belum Ada Rekap Presensi',
                        subtitle: 'Tekan tombol "Presensi Baru" untuk mulai mencatat kehadiran siswa per JP.',
                        color: AppTheme.secondary,
                      )
                    else
                      const EmptyModernState(
                        icon: Icons.fact_check_outlined,
                        title: 'Pilih Mata Pelajaran & Rombel',
                        subtitle: 'Rekap kehadiran dan form input presensi baru akan tersedia setelah rombel dipilih.',
                        color: AppTheme.primary,
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _DetailPresensiSiswaScreen extends ConsumerStatefulWidget {
  const _DetailPresensiSiswaScreen({
    required this.siswaId,
    required this.namaSiswa,
    required this.idRombel,
    required this.mapel,
  });

  final int siswaId;
  final String namaSiswa;
  final dynamic idRombel;
  final String mapel;

  @override
  ConsumerState<_DetailPresensiSiswaScreen> createState() =>
      _DetailPresensiSiswaScreenState();
}

class _DetailPresensiSiswaScreenState
    extends ConsumerState<_DetailPresensiSiswaScreen> {
  bool _loading = true;
  bool _changed = false;
  List<Map<String, dynamic>> _detail = [];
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
      final res = await ref.read(sismikRepositoryProvider).fetchPresensiDetailSiswa(
            siswaId: widget.siswaId,
            idRombel: widget.idRombel,
            mapel: widget.mapel,
          );
      final list = (res['detail'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _detail = list.reversed.toList();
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

  Future<void> _updateStatus(int presensiId, String newStatus) async {
    try {
      await ref.read(sismikRepositoryProvider).updatePresensiStatus(
            presensiId: presensiId,
            status: newStatus,
          );
      _changed = true;
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Status diubah menjadi $newStatus')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: AuroraGlassAppBar(
          title: widget.namaSiswa,
          subtitle: 'Riwayat & Koreksi Kehadiran',
          gradient: AppTheme.sismikGradient,
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : ListView.builder(
                    padding: const EdgeInsets.all(14),
                    itemCount: _detail.length,
                    itemBuilder: (_, idx) {
                      final d = _detail[idx];
                      final isEmpty = d['is_empty'] == true || d['id'] == null;
                      final status = d['presensi']?.toString() ?? '-';
                      final tgl = d['tanggal_presensi']?.toString() ?? '-';
                      final jamStr = d['jam_ke_str']?.toString() ?? '-';

                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(
                            '$tgl • $jamStr',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                          ),
                          subtitle: Text(
                            isEmpty
                                ? 'Belum diisi presensi'
                                : '${d['guru_pengajar'] ?? '-'} • ${d['nama_rombel'] ?? '-'}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: isEmpty
                              ? const Chip(
                                  label: Text('Kosong', style: TextStyle(fontSize: 10.5)),
                                  visualDensity: VisualDensity.compact,
                                )
                              : DropdownButton<String>(
                                  value: ['H', 'D', 'I', 'S', 'A', 'B'].contains(status)
                                      ? status
                                      : 'H',
                                  underline: const SizedBox.shrink(),
                                  items: const ['H', 'D', 'I', 'S', 'A', 'B']
                                      .map(
                                        (s) => DropdownMenuItem(
                                          value: s,
                                          child: Text(
                                            s,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12.5,
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (val) {
                                    if (val != null && val != status) {
                                      _updateStatus((d['id'] as num).toInt(), val);
                                    }
                                  },
                                ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}

class _BuatPresensiScreen extends ConsumerStatefulWidget {
  const _BuatPresensiScreen({
    required this.idRombel,
    required this.namaRombel,
    required this.mapel,
  });

  final dynamic idRombel;
  final String namaRombel;
  final String mapel;

  @override
  ConsumerState<_BuatPresensiScreen> createState() => _BuatPresensiScreenState();
}

class _BuatPresensiScreenState extends ConsumerState<_BuatPresensiScreen> {
  DateTime _selectedDate = DateTime.now();
  List<Map<String, dynamic>> _jpBlocks = [];
  Map<String, dynamic>? _selectedJp;
  final _manualJamCtrl = TextEditingController(text: '1,2');

  List<Map<String, dynamic>> _siswaList = [];
  final Map<String, String> _statusByNisn = {};
  bool _loadingJp = true;
  bool _loadingSiswa = true;
  bool _alreadySaved = false;
  bool _saving = false;

  String get _tanggalStr => DateFormat('yyyy-MM-dd').format(_selectedDate);

  @override
  void initState() {
    super.initState();
    _initData();
  }

  @override
  void dispose() {
    _manualJamCtrl.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    await Future.wait([_loadJpForDate(), _loadSiswa()]);
  }

  Future<void> _loadJpForDate() async {
    setState(() => _loadingJp = true);
    try {
      final blocks = await ref.read(sismikRepositoryProvider).fetchJpUntukTanggal(
            idRombel: widget.idRombel,
            mapel: widget.mapel,
            tanggal: _tanggalStr,
          );
      if (mounted) {
        setState(() {
          _jpBlocks = blocks;
          _selectedJp = blocks.isNotEmpty ? blocks.first : null;
          _loadingJp = false;
        });
        await _checkExistingForDate();
      }
    } catch (_) {
      if (mounted) setState(() => _loadingJp = false);
    }
  }

  String _currentJamKe() {
    if (_selectedJp != null) {
      final list = _selectedJp!['jam_list'] as List?;
      if (list != null && list.isNotEmpty) {
        return list.join(',');
      }
    }
    return _manualJamCtrl.text.trim();
  }

  Future<void> _loadSiswa() async {
    setState(() => _loadingSiswa = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchGuruSection(
        '/guru/presensi/siswa',
        'sismik:guru:presensi_siswa:${widget.idRombel}:${widget.mapel}',
        query: {
          'id_rombel': widget.idRombel,
          'mapel': widget.mapel,
          'tanggal': _tanggalStr,
          'jam_ke': _currentJamKe(),
        },
      );
      final raw = (res.data['siswa'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _siswaList = raw;
          for (final s in raw) {
            final nisn = s['nisn']?.toString() ?? '';
            final ex = (s['existing_presensi'] as Map?)?['presensi']?.toString();
            _statusByNisn[nisn] = ex ?? 'H';
          }
          _loadingSiswa = false;
        });
        await _checkExistingForDate();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingSiswa = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _checkExistingForDate() async {
    final jam = _currentJamKe();
    if (jam.isEmpty) return;
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchDataPresensiTanggal(
            idRombel: widget.idRombel,
            mapel: widget.mapel,
            tanggal: _tanggalStr,
            jam: jam,
          );
      final ada = res['ada'] == true;
      final raw = res['data'];
      if (mounted) {
        setState(() {
          _alreadySaved = ada;
          if (ada && raw is Map) {
            for (final s in _siswaList) {
              final sid = s['id']?.toString() ?? '';
              final nisn = s['nisn']?.toString() ?? '';
              final rec = raw[sid] ?? raw[nisn];
              if (rec is Map && rec['presensi'] != null) {
                _statusByNisn[nisn] = rec['presensi'].toString();
              } else if (rec is String) {
                _statusByNisn[nisn] = rec;
              }
            }
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(DateTime.now().year - 1),
      lastDate: DateTime.now().add(const Duration(days: 7)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
      await _loadJpForDate();
    }
  }

  Future<void> _save() async {
    final jamKe = _currentJamKe();
    if (_siswaList.isEmpty || jamKe.isEmpty) return;
    setState(() => _saving = true);
    try {
      final payloadList = _siswaList.map((s) {
        final nisn = s['nisn']?.toString() ?? '';
        return {
          'siswa_id': s['id'],
          'nisn': nisn,
          'nama_siswa': s['nama'] ?? '',
          'presensi': _statusByNisn[nisn] ?? 'H',
        };
      }).toList();

      final res = await ref.read(sismikRepositoryProvider).submitPresensi(
            mataPelajaran: widget.mapel,
            idRombel: widget.idRombel,
            jamKe: jamKe,
            tanggal: _tanggalStr,
            data: payloadList,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.syncedImmediately
                  ? 'Presensi berhasil disimpan.'
                  : 'Offline: presensi masuk antrean sync otomatis.',
            ),
          ),
        );
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: '${widget.mapel} • ${widget.namaRombel}',
        subtitle: 'Catat Kehadiran Pertemuan Baru',
        gradient: AppTheme.sismikGradient,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: TextButton(
              style: TextButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.16),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                setState(() {
                  for (final s in _siswaList) {
                    _statusByNisn[s['nisn']?.toString() ?? ''] = 'H';
                  }
                });
              },
              child: const Text('Semua H', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
      body: _loadingSiswa
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _pickDate,
                                icon: const Icon(Icons.calendar_today, size: 15),
                                label: Text(_tanggalStr, style: const TextStyle(fontSize: 12)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (_alreadySaved)
                              Chip(
                                label: const Text('Sudah Tersimpan (Edit)', style: TextStyle(fontSize: 10.5)),
                                backgroundColor: Colors.teal.shade50,
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (_loadingJp)
                          const LinearProgressIndicator()
                        else if (_jpBlocks.isNotEmpty)
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: _jpBlocks.map((b) {
                              final selected = _selectedJp == b;
                              return ChoiceChip(
                                label: Text(
                                  'JP ${b['jam_text']} (${b['jam_waktu'] ?? ''})',
                                  style: const TextStyle(fontSize: 11),
                                ),
                                selected: selected,
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) {
                                  setState(() => _selectedJp = b);
                                  _checkExistingForDate();
                                },
                              );
                            }).toList(),
                          )
                        else
                          TextField(
                            controller: _manualJamCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Jam Pelajaran (Manual, mis. 1,2)',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ..._siswaList.map((s) {
                  final nisn = s['nisn']?.toString() ?? '';
                  final nama = s['nama']?.toString() ?? '-';
                  final current = _statusByNisn[nisn] ?? 'H';
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nama,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            children: ['H', 'D', 'I', 'S', 'A', 'B'].map((code) {
                              return ChoiceChip(
                                label: Text(code, style: const TextStyle(fontSize: 11)),
                                selected: current == code,
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) => setState(() => _statusByNisn[nisn] = code),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: Text(
                    _saving ? 'Menyimpan...' : 'Simpan Presensi (${_siswaList.length} Siswa)',
                  ),
                ),
              ],
            ),
    );
  }
}

class _PresensiStatusPill extends StatelessWidget {
  const _PresensiStatusPill({
    required this.code,
    required this.count,
    required this.color,
  });

  final String code;
  final dynamic count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final numVal = int.tryParse(count.toString()) ?? 0;
    final active = numVal > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: active ? color.withValues(alpha: 0.1) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: active ? color.withValues(alpha: 0.28) : AppTheme.cardBorder,
        ),
      ),
      child: Text(
        '$code:$numVal',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: active ? color : const Color(0xFF94A3B8),
        ),
      ),
    );
  }
}
