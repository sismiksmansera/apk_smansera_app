import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/pustaka_repository.dart';

class PustakaRiwayatScreen extends ConsumerStatefulWidget {
  const PustakaRiwayatScreen({super.key});

  @override
  ConsumerState<PustakaRiwayatScreen> createState() => _PustakaRiwayatScreenState();
}

class _PustakaRiwayatScreenState extends ConsumerState<PustakaRiwayatScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref.read(pustakaRepositoryProvider).fetchRiwayat();
  }

  Future<void> _renew(int loanId) async {
    try {
      final res = await ref.read(pustakaRepositoryProvider).renewLoan(loanId);
      setState(_load);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message']?.toString() ?? 'Berhasil diperpanjang')),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(title: 'Riwayat & Pinjaman Pustaka', gradient: AppTheme.pustakaGradient),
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
          final activeLoans = (result.data['active_loans'] as List? ?? const [])
              .whereType<Map<String, dynamic>>()
              .toList();
          final pinjamPribadi = (result.data['pinjam_pribadi'] as List? ?? const [])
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
                const Text('Pinjaman Aktif', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 8),
                if (activeLoans.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Tidak ada pinjaman aktif.'),
                    ),
                  )
                else
                  ...activeLoans.map((l) {
                    final loanId = (l['id'] as num).toInt();
                    final item = l['item'] as Map<String, dynamic>?;
                    final biblio = item?['biblio'] as Map<String, dynamic>?;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(biblio?['judul']?.toString() ?? 'Buku'),
                        subtitle: Text('Jatuh tempo: ${l['jatuh_tempo'] ?? '-'}'),
                        trailing: TextButton(
                          onPressed: () => _renew(loanId),
                          child: const Text('Perpanjang'),
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 16),
                const Text('Riwayat Peminjaman', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 8),
                ...pinjamPribadi.take(25).map((r) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(r['judul']?.toString() ?? '-'),
                        subtitle: Text('Status: ${r['status'] ?? '-'} • ${r['dipinjam_at'] ?? '-'}'),
                      ),
                    )),
              ],
            ),
          );
        },
      ),
    );
  }
}
