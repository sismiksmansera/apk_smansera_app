import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/sismik_repository.dart';

class SiswaPengaduanScreen extends ConsumerStatefulWidget {
  const SiswaPengaduanScreen({super.key});

  @override
  ConsumerState<SiswaPengaduanScreen> createState() => _SiswaPengaduanScreenState();
}

class _SiswaPengaduanScreenState extends ConsumerState<SiswaPengaduanScreen> {
  final _subjekCtrl = TextEditingController();
  final _deskripsiCtrl = TextEditingController();
  String _kategori = 'Fasilitas';
  bool _submitting = false;

  @override
  void dispose() {
    _subjekCtrl.dispose();
    _deskripsiCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_subjekCtrl.text.trim().isEmpty || _deskripsiCtrl.text.trim().isEmpty) return;
    setState(() => _submitting = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).submitPengaduan(
            kategori: _kategori,
            subjek: _subjekCtrl.text.trim(),
            deskripsi: _deskripsiCtrl.text.trim(),
          );
      if (mounted) {
        _subjekCtrl.clear();
        _deskripsiCtrl.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.syncedImmediately
                  ? 'Pengaduan berhasil dikirim.'
                  : 'Offline: pengaduan masuk antrean sync otomatis.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaduan Siswa')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            initialValue: _kategori,
            decoration: const InputDecoration(labelText: 'Kategori'),
            items: const ['Fasilitas', 'Akademik', 'Pembelajaran', 'Lainnya']
                .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                .toList(),
            onChanged: (v) => setState(() => _kategori = v ?? 'Fasilitas'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _subjekCtrl,
            decoration: const InputDecoration(labelText: 'Subjek'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _deskripsiCtrl,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Deskripsi Pengaduan'),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _submitting ? null : _submit,
            icon: const Icon(Icons.send),
            label: Text(_submitting ? 'Mengirim...' : 'Kirim Pengaduan'),
          ),
        ],
      ),
    );
  }
}
