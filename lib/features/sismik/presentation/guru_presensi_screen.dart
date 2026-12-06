import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../data/sismik_repository.dart';

class GuruPresensiScreen extends ConsumerStatefulWidget {
  const GuruPresensiScreen({super.key});

  @override
  ConsumerState<GuruPresensiScreen> createState() => _GuruPresensiScreenState();
}

class _GuruPresensiScreenState extends ConsumerState<GuruPresensiScreen> {
  final _mapelCtrl = TextEditingController();
  final _rombelIdCtrl = TextEditingController();
  final _jamKeCtrl = TextEditingController(text: '1,2');
  final String _tanggal = DateFormat('yyyy-MM-dd').format(DateTime.now());
  List<Map<String, dynamic>> _siswaList = [];
  final Map<String, String> _statusByNisn = {};
  bool _loadingSiswa = false;
  bool _saving = false;

  @override
  void dispose() {
    _mapelCtrl.dispose();
    _rombelIdCtrl.dispose();
    _jamKeCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSiswa() async {
    if (_rombelIdCtrl.text.trim().isEmpty) return;
    setState(() => _loadingSiswa = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchGuruSection(
        '/guru/presensi/siswa',
        'sismik:guru:presensi_siswa:${_rombelIdCtrl.text.trim()}',
        query: {'id_rombel': _rombelIdCtrl.text.trim()},
      );
      final raw = (res.data['siswa'] as List?) ?? (res.data['items'] as List?) ?? [];
      setState(() {
        _siswaList = raw.whereType<Map<String, dynamic>>().toList();
        for (final s in _siswaList) {
          final nisn = s['nisn']?.toString() ?? '';
          _statusByNisn.putIfAbsent(nisn, () => 'H');
        }
        _loadingSiswa = false;
      });
    } catch (e) {
      setState(() => _loadingSiswa = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _savePresensi() async {
    if (_siswaList.isEmpty || _mapelCtrl.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      final payloadList = _siswaList.map((s) {
        final nisn = s['nisn']?.toString() ?? '';
        return {
          'siswa_id': s['id'],
          'nisn': nisn,
          'nama_siswa': s['nama'] ?? s['nama_siswa'] ?? '',
          'presensi': _statusByNisn[nisn] ?? 'H',
        };
      }).toList();

      final res = await ref.read(sismikRepositoryProvider).submitPresensi(
            mataPelajaran: _mapelCtrl.text.trim(),
            idRombel: _rombelIdCtrl.text.trim(),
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
                  : 'Offline: presensi disimpan ke antrean sync otomatis.',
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
    return Scaffold(
      appBar: AppBar(title: const Text('Presensi Siswa (Offline-First)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _mapelCtrl,
            decoration: const InputDecoration(labelText: 'Nama Mata Pelajaran'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _rombelIdCtrl,
                  decoration: const InputDecoration(labelText: 'ID Rombel'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _jamKeCtrl,
                  decoration: const InputDecoration(labelText: 'Jam Ke (mis. 1,2)'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _loadingSiswa ? null : _loadSiswa,
            icon: const Icon(Icons.people_outline),
            label: Text(_loadingSiswa ? 'Memuat Siswa...' : 'Muat Daftar Siswa'),
          ),
          const SizedBox(height: 14),
          ..._siswaList.map((s) {
            final nisn = s['nisn']?.toString() ?? '';
            final nama = s['nama']?.toString() ?? '-';
            final current = _statusByNisn[nisn] ?? 'H';
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(nama, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('NISN: $nisn'),
                trailing: DropdownButton<String>(
                  value: current,
                  items: const ['H', 'I', 'S', 'A', 'D', 'B']
                      .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _statusByNisn[nisn] = v);
                  },
                ),
              ),
            );
          }),
          if (_siswaList.isNotEmpty) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _saving ? null : _savePresensi,
              icon: const Icon(Icons.save_outlined),
              label: Text(_saving ? 'Menyimpan...' : 'Simpan Presensi'),
            ),
          ],
        ],
      ),
    );
  }
}
