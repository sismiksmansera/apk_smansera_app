import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/sismik_repository.dart';

class SiswaTkaScreen extends ConsumerStatefulWidget {
  const SiswaTkaScreen({super.key});

  @override
  ConsumerState<SiswaTkaScreen> createState() => _SiswaTkaScreenState();
}

class _SiswaTkaScreenState extends ConsumerState<SiswaTkaScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;
  String? _mapel1;
  String? _mapel2;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref.read(sismikRepositoryProvider).fetchSiswaSection(
          '/siswa/tka',
          'sismik:siswa:tka',
        );
  }

  Future<void> _saveMapel() async {
    if (_mapel1 == null || _mapel2 == null || _mapel1 == _mapel2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih 2 mata pelajaran TKA yang berbeda.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).submitTkaMapel(
            mapel1: _mapel1!,
            mapel2: _mapel2!,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.syncedImmediately
                  ? 'Pilihan mapel TKA disimpan.'
                  : 'Offline: pilihan TKA masuk antrean sync.',
            ),
          ),
        );
        setState(_load);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pemilihan Mapel TKA & PT')),
      body: FutureBuilder<CachedResult<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('${snapshot.error}'));
          }

          final result = snapshot.data!;
          final mapelList = (result.data['mapel_list'] as List? ?? const [])
              .map((e) => e.toString())
              .toList();
          final pilihan = result.data['pilihan'] as Map<String, dynamic>?;
          final pilihanPt = result.data['pilihan_pt'] as Map<String, dynamic>?;

          _mapel1 ??= pilihan?['mapel_pilihan_1']?.toString();
          _mapel2 ??= pilihan?['mapel_pilihan_2']?.toString();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              OfflineSnapshotBanner(
                fromCache: result.fromCache,
                cachedAt: result.cachedAt,
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Kelas ${result.data['kelas_level'] ?? '-'} • ${result.data['nama_rombel'] ?? '-'}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        initialValue: mapelList.contains(_mapel1) ? _mapel1 : null,
                        decoration: const InputDecoration(labelText: 'Mapel Pilihan 1'),
                        items: mapelList
                            .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                            .toList(),
                        onChanged: (v) => setState(() => _mapel1 = v),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: mapelList.contains(_mapel2) ? _mapel2 : null,
                        decoration: const InputDecoration(labelText: 'Mapel Pilihan 2'),
                        items: mapelList
                            .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                            .toList(),
                        onChanged: (v) => setState(() => _mapel2 = v),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _saving ? null : _saveMapel,
                        icon: const Icon(Icons.save_outlined),
                        label: Text(_saving ? 'Menyimpan...' : 'Simpan Pilihan TKA'),
                      ),
                    ],
                  ),
                ),
              ),
              if (pilihanPt != null) ...[
                const SizedBox(height: 14),
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.account_balance)),
                    title: Text(pilihanPt['perguruan_tinggi']?.toString() ?? '-'),
                    subtitle: Text(
                      '${pilihanPt['program_studi'] ?? '-'} (${pilihanPt['jenjang'] ?? '-'})',
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
