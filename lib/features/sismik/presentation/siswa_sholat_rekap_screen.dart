import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/sismik_repository.dart';

class SiswaSholatRekapScreen extends ConsumerStatefulWidget {
  const SiswaSholatRekapScreen({super.key});

  @override
  ConsumerState<SiswaSholatRekapScreen> createState() =>
      _SiswaSholatRekapScreenState();
}

class _SiswaSholatRekapScreenState extends ConsumerState<SiswaSholatRekapScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref.read(sismikRepositoryProvider).fetchSiswaSection(
          '/siswa/sholat/rekap',
          'sismik:siswa:sholat_rekap',
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(title: 'Rekap Presensi Sholat', gradient: AppTheme.sismikGradient),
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
          final riwayat = (result.data['riwayat'] as List? ?? const [])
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
                if (result.data['muslim'] == false)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Rekap sholat hanya berlaku untuk siswa muslim.'),
                    ),
                  )
                else ...[
                  ModernSectionHeader(
                    title: 'Riwayat Kehadiran Sholat',
                    subtitle: '${result.data['dari'] ?? ''} s.d. ${result.data['sampai'] ?? ''}',
                  ),
                  const SizedBox(height: 10),
                  if (riwayat.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Belum ada catatan presensi sholat pada rentang ini.'),
                      ),
                    )
                  else
                    ...riwayat.map((row) {
                      final sesiMap = (row['sesi'] as Map<String, dynamic>?) ?? const {};
                      final summary = sesiMap.entries
                          .map((e) => '${e.key}: ${(e.value as Map?)?['s'] ?? '-'}')
                          .join(' • ');
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: const CircleAvatar(child: Icon(Icons.mosque_rounded)),
                          title: Text(
                            row['hari']?.toString() ?? row['tanggal']?.toString() ?? '-',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(summary),
                        ),
                      );
                    }),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
