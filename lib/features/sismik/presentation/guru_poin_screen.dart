import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../data/sismik_repository.dart';

class GuruPoinScreen extends ConsumerStatefulWidget {
  const GuruPoinScreen({super.key});

  @override
  ConsumerState<GuruPoinScreen> createState() => _GuruPoinScreenState();
}

class _GuruPoinScreenState extends ConsumerState<GuruPoinScreen> {
  final _siswaIdCtrl = TextEditingController();
  final _butirIdCtrl = TextEditingController();
  final _ketCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _siswaIdCtrl.dispose();
    _butirIdCtrl.dispose();
    _ketCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final siswaId = int.tryParse(_siswaIdCtrl.text.trim());
    final butirId = int.tryParse(_butirIdCtrl.text.trim());
    if (siswaId == null || butirId == null) return;

    setState(() => _saving = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).submitPoinIndisipliner(
            siswaIds: [siswaId],
            butirIds: [butirId],
            tanggal: DateFormat('yyyy-MM-dd').format(DateTime.now()),
            keterangan: _ketCtrl.text.trim(),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.syncedImmediately
                  ? 'Catatan poin berhasil disimpan.'
                  : 'Offline: catatan poin masuk antrean sync.',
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
      appBar: AppBar(title: const Text('Catat Poin Indisipliner')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _siswaIdCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'ID Siswa'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _butirIdCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'ID Butir Pelanggaran / Apresiasi'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ketCtrl,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Keterangan (opsional)'),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _saving ? null : _submit,
            icon: const Icon(Icons.save_outlined),
            label: Text(_saving ? 'Menyimpan...' : 'Simpan Catatan Poin'),
          ),
        ],
      ),
    );
  }
}
