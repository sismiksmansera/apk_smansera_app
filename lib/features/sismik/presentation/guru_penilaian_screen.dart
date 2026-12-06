import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../data/sismik_repository.dart';

class GuruPenilaianScreen extends ConsumerStatefulWidget {
  const GuruPenilaianScreen({super.key});

  @override
  ConsumerState<GuruPenilaianScreen> createState() => _GuruPenilaianScreenState();
}

class _GuruPenilaianScreenState extends ConsumerState<GuruPenilaianScreen> {
  List<Map<String, dynamic>> _mapelList = [];
  List<Map<String, dynamic>> _rombelList = [];
  List<Map<String, dynamic>> _siswaData = [];

  Map<String, dynamic>? _selectedMapel;
  Map<String, dynamic>? _selectedRombel;
  bool _loading = true;
  bool _loadingData = false;

  @override
  void initState() {
    super.initState();
    _loadMapel();
  }

  Future<void> _loadMapel() async {
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchGuruSection(
            '/guru/lihat-nilai-selector',
            'sismik:guru:nilai_mapel',
          );
      final list = (res.data['mapel_list'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _mapelList = list;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadRombel(Map<String, dynamic> mapel) async {
    setState(() {
      _selectedMapel = mapel;
      _selectedRombel = null;
      _rombelList = [];
      _siswaData = [];
    });
    try {
      final idMapel = mapel['id'];
      final res = await ref.read(sismikRepositoryProvider).fetchGuruSection(
            '/guru/lihat-nilai-selector/rombel',
            'sismik:guru:nilai_rombel:$idMapel',
            query: {'id_mapel': idMapel},
          );
      final list = (res.data['rombel_list'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) setState(() => _rombelList = list);
    } catch (_) {}
  }

  Future<void> _loadData() async {
    if (_selectedMapel == null || _selectedRombel == null) return;
    setState(() => _loadingData = true);
    try {
      final idRombel = _selectedRombel!['id'];
      final mapelName = _selectedMapel!['nama_mapel']?.toString() ?? '';
      final res = await ref.read(sismikRepositoryProvider).fetchGuruSection(
            '/guru/lihat-nilai-data',
            'sismik:guru:nilai_data:$idRombel:$mapelName',
            query: {'id_rombel': idRombel, 'mapel': mapelName},
          );
      final list = (res.data['data'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _siswaData = list;
          _loadingData = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingData = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _openInputDialog() async {
    if (_selectedMapel == null || _selectedRombel == null || _siswaData.isEmpty) return;
    final materiCtrl = TextEditingController();
    final controllers = <String, TextEditingController>{};
    for (final s in _siswaData) {
      controllers[s['nisn']?.toString() ?? ''] = TextEditingController();
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Input Nilai Proses'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              TextField(
                controller: materiCtrl,
                decoration: const InputDecoration(labelText: 'Materi / KD'),
              ),
              const SizedBox(height: 12),
              ..._siswaData.map((s) {
                final nisn = s['nisn']?.toString() ?? '';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(
                          s['nama']?.toString() ?? '-',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: controllers[nisn],
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(hintText: '0-100'),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );

    if (ok == true && materiCtrl.text.trim().isNotEmpty) {
      final nilaiData = _siswaData.map((s) {
        final nisn = s['nisn']?.toString() ?? '';
        return {
          'siswa_id': s['siswa_id'],
          'nisn': nisn,
          'nis': s['nis'] ?? '',
          'nama_siswa': s['nama'] ?? '',
          'nilai': controllers[nisn]?.text.trim(),
        };
      }).toList();

      final res = await ref.read(sismikRepositoryProvider).submitPenilaian(
        payload: {
          'jenis_penilaian': 'individu',
          'tanggal_penilaian': DateFormat('yyyy-MM-dd').format(DateTime.now()),
          'materi': materiCtrl.text.trim(),
          'nama_rombel': _selectedRombel!['nama_rombel'],
          'mapel': _selectedMapel!['nama_mapel'],
          'nilai_data': nilaiData,
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.syncedImmediately
                  ? 'Nilai berhasil disimpan.'
                  : 'Offline: nilai masuk antrean sync.',
            ),
          ),
        );
        _loadData();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Penilaian Proses Guru'),
        actions: [
          if (_siswaData.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              tooltip: 'Input Nilai Baru',
              onPressed: _openInputDialog,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                DropdownButtonFormField<Map<String, dynamic>>(
                  initialValue: _selectedMapel,
                  decoration: const InputDecoration(labelText: 'Pilih Mata Pelajaran'),
                  items: _mapelList
                      .map((m) => DropdownMenuItem(
                            value: m,
                            child: Text(m['nama_mapel']?.toString() ?? '-'),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) _loadRombel(v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<Map<String, dynamic>>(
                  initialValue: _selectedRombel,
                  decoration: const InputDecoration(labelText: 'Pilih Rombel'),
                  items: _rombelList
                      .map((r) => DropdownMenuItem(
                            value: r,
                            child: Text(r['nama_rombel']?.toString() ?? '-'),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => _selectedRombel = v),
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: (_selectedRombel == null || _loadingData) ? null : _loadData,
                  icon: const Icon(Icons.search),
                  label: Text(_loadingData ? 'Memuat...' : 'Tampilkan Nilai Siswa'),
                ),
                const SizedBox(height: 14),
                ..._siswaData.map((s) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(
                        s['nama']?.toString() ?? '-',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'Jumlah nilai: ${(s['nilai'] as List?)?.length ?? 0} • NISN: ${s['nisn'] ?? '-'}',
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Rata: ${s['avg_nilai'] ?? 0}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primary,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
    );
  }
}
