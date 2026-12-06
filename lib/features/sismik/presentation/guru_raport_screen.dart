import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../data/sismik_repository.dart';

class GuruRaportScreen extends ConsumerStatefulWidget {
  const GuruRaportScreen({super.key});

  @override
  ConsumerState<GuruRaportScreen> createState() => _GuruRaportScreenState();
}

class _GuruRaportScreenState extends ConsumerState<GuruRaportScreen> {
  List<String> _mapelList = [];
  List<Map<String, dynamic>> _rombelList = [];
  List<Map<String, dynamic>> _students = [];

  String? _selectedMapel;
  String? _selectedRombel;
  bool _loading = true;
  bool _calculating = false;

  @override
  void initState() {
    super.initState();
    _loadMapel();
  }

  Future<void> _loadMapel() async {
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchGuruSection(
            '/guru/nilai-raport',
            'sismik:guru:raport_mapel',
          );
      final raw = (res.data['mapel_list'] as List? ?? const [])
          .map((e) => e is Map ? (e['nama_mapel']?.toString() ?? '') : e.toString())
          .where((s) => s.isNotEmpty)
          .toList();
      if (mounted) {
        setState(() {
          _mapelList = raw;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadRombel(String mapel) async {
    setState(() {
      _selectedMapel = mapel;
      _selectedRombel = null;
      _rombelList = [];
      _students = [];
    });
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchGuruSection(
            '/guru/nilai-raport/rombel',
            'sismik:guru:raport_rombel:$mapel',
            query: {'mapel': mapel},
          );
      final list = (res.data['rombel_list'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) setState(() => _rombelList = list);
    } catch (_) {}
  }

  Future<void> _calculate() async {
    if (_selectedMapel == null || _selectedRombel == null) return;
    setState(() => _calculating = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchGuruSection(
            '/guru/nilai-raport/calculate',
            'sismik:guru:raport_calc:$_selectedMapel:$_selectedRombel',
            query: {'mapel': _selectedMapel, 'rombel': _selectedRombel},
          );
      final list = (res.data['students'] as List? ?? res.data['data'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _students = list;
          _calculating = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _calculating = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nilai Raport Guru')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _selectedMapel,
                  decoration: const InputDecoration(labelText: 'Pilih Mata Pelajaran'),
                  items: _mapelList
                      .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) _loadRombel(v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _selectedRombel,
                  decoration: const InputDecoration(labelText: 'Pilih Rombel'),
                  items: _rombelList
                      .map((r) {
                        final name = r['nama_rombel']?.toString() ?? '-';
                        return DropdownMenuItem(value: name, child: Text(name));
                      })
                      .toList(),
                  onChanged: (v) => setState(() => _selectedRombel = v),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: (_selectedRombel == null || _calculating) ? null : _calculate,
                  icon: const Icon(Icons.calculate_outlined),
                  label: Text(_calculating ? 'Menghitung...' : 'Hitung Nilai Raport'),
                ),
                const SizedBox(height: 14),
                ..._students.map((st) {
                  final nama = st['nama'] ?? st['nama_siswa'] ?? '-';
                  final nilai = st['nilai_akhir'] ?? st['nilai_raport'] ?? st['nilai'] ?? '-';
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text('$nama', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('NISN: ${st['nisn'] ?? '-'}'),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$nilai',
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
