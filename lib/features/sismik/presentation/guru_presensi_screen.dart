import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/sismik_repository.dart';

class GuruPresensiScreen extends ConsumerStatefulWidget {
  const GuruPresensiScreen({super.key});

  @override
  ConsumerState<GuruPresensiScreen> createState() => _GuruPresensiScreenState();
}

class _GuruPresensiScreenState extends ConsumerState<GuruPresensiScreen> {
  final _jamKeCtrl = TextEditingController(text: '1,2');
  final String _tanggal = DateFormat('yyyy-MM-dd').format(DateTime.now());

  List<Map<String, dynamic>> _mapelList = [];
  List<Map<String, dynamic>> _rombelList = [];
  List<Map<String, dynamic>> _siswaList = [];

  Map<String, dynamic>? _selectedMapel;
  Map<String, dynamic>? _selectedRombel;
  final Map<String, String> _statusByNisn = {};

  bool _loadingInit = true;
  bool _loadingSiswa = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadMapel();
  }

  @override
  void dispose() {
    _jamKeCtrl.dispose();
    super.dispose();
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
        setState(() => _loadingInit = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _loadRombel(Map<String, dynamic> mapel) async {
    setState(() {
      _selectedMapel = mapel;
      _selectedRombel = null;
      _rombelList = [];
      _siswaList = [];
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _loadSiswa() async {
    if (_selectedMapel == null || _selectedRombel == null) return;
    setState(() => _loadingSiswa = true);
    try {
      final idRombel = _selectedRombel!['id'];
      final namaMapel =
          _selectedMapel!['nama_mapel']?.toString() ?? _selectedMapel!['mapel']?.toString() ?? '';
      final res = await ref.read(sismikRepositoryProvider).fetchGuruSection(
        '/guru/presensi/siswa',
        'sismik:guru:presensi_siswa:$idRombel:$namaMapel',
        query: {
          'id_rombel': idRombel,
          'mapel': namaMapel,
          'tanggal': _tanggal,
          'jam_ke': _jamKeCtrl.text.trim(),
        },
      );
      final raw = (res.data['siswa'] as List?) ?? const [];
      setState(() {
        _siswaList = raw.whereType<Map<String, dynamic>>().toList();
        _statusByNisn.clear();
        for (final s in _siswaList) {
          final nisn = s['nisn']?.toString() ?? '';
          final existing =
              (s['existing_presensi'] as Map<String, dynamic>?)?['presensi']?.toString();
          _statusByNisn[nisn] = existing ?? 'H';
        }
        _loadingSiswa = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loadingSiswa = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _savePresensi() async {
    if (_siswaList.isEmpty || _selectedMapel == null || _selectedRombel == null) return;
    setState(() => _saving = true);
    try {
      final namaMapel =
          _selectedMapel!['nama_mapel']?.toString() ?? _selectedMapel!['mapel']?.toString() ?? '';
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
            mataPelajaran: namaMapel,
            idRombel: _selectedRombel!['id'],
            jamKe: _jamKeCtrl.text.trim(),
            tanggal: _tanggal,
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
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(authControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Presensi Siswa per JP')),
      body: _loadingInit
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                DropdownButtonFormField<Map<String, dynamic>>(
                  initialValue: _selectedMapel,
                  decoration: const InputDecoration(labelText: 'Pilih Mata Pelajaran'),
                  items: _mapelList
                      .map(
                        (m) => DropdownMenuItem(
                          value: m,
                          child: Text(m['nama_mapel']?.toString() ?? m['mapel']?.toString() ?? '-'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) _loadRombel(v);
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<Map<String, dynamic>>(
                        initialValue: _selectedRombel,
                        decoration: const InputDecoration(labelText: 'Pilih Rombel'),
                        items: _rombelList
                            .map(
                              (r) => DropdownMenuItem(
                                value: r,
                                child: Text(r['nama_rombel']?.toString() ?? '-'),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => _selectedRombel = v),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _jamKeCtrl,
                        decoration: const InputDecoration(labelText: 'Jam Ke'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: (_selectedRombel == null || _loadingSiswa) ? null : _loadSiswa,
                  icon: const Icon(Icons.people_outline),
                  label: Text(_loadingSiswa ? 'Memuat Siswa...' : 'Tampilkan Daftar Siswa'),
                ),
                const SizedBox(height: 14),
                ..._siswaList.map((s) {
                  final nisn = s['nisn']?.toString() ?? '';
                  final nama = s['nama']?.toString() ?? '-';
                  final current = _statusByNisn[nisn] ?? 'H';
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(nama, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text('NISN $nisn', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            children: ['H', 'I', 'S', 'A', 'D', 'B'].map((code) {
                              final selected = current == code;
                              return ChoiceChip(
                                label: Text(code),
                                selected: selected,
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
                if (_siswaList.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _saving ? null : _savePresensi,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(_saving ? 'Menyimpan...' : 'Simpan Presensi (${_siswaList.length} Siswa)'),
                  ),
                ],
              ],
            ),
    );
  }
}
