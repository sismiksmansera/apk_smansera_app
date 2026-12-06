import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/pustaka_repository.dart';

class PustakaLiterasiScreen extends ConsumerStatefulWidget {
  const PustakaLiterasiScreen({super.key});

  @override
  ConsumerState<PustakaLiterasiScreen> createState() =>
      _PustakaLiterasiScreenState();
}

class _PustakaLiterasiScreenState extends ConsumerState<PustakaLiterasiScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref.read(pustakaRepositoryProvider).fetchLiterasi();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(title: 'Literasi & Poin Baca', gradient: AppTheme.pustakaGradient),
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
          final poin = result.data['my_poin'] ?? 0;
          final badge = result.data['badge']?.toString() ?? 'Pemula';
          final leaderboard = (result.data['leaderboard'] as List? ?? const [])
              .whereType<Map<String, dynamic>>()
              .toList();

          return RefreshIndicator(
            onRefresh: () async => setState(_load),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                OfflineSnapshotBanner(
                  fromCache: result.fromCache,
                  cachedAt: result.cachedAt,
                ),
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.stars)),
                    title: Text('Poin Literasi: $poin'),
                    subtitle: Text('Lencana: $badge'),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Leaderboard Siswa', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ...leaderboard.asMap().entries.map((entry) {
                  final idx = entry.key + 1;
                  final row = entry.value;
                  final total = ((row['poin_jurnal'] as num?) ?? 0) +
                      (((row['jml_pinjam'] as num?) ?? 0) * 5) +
                      (((row['jml_baca'] as num?) ?? 0) * 5);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(child: Text('$idx')),
                      title: Text(row['nama_snapshot']?.toString() ?? '-'),
                      subtitle: Text(row['kelas_snapshot']?.toString() ?? '-'),
                      trailing: Text('$total pts', style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  );
                }),
              ],
            ),
          );
        },
      ),
    );
  }
}
