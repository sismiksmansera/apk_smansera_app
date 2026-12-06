import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/sismik_repository.dart';

class SiswaPresensiScreen extends ConsumerStatefulWidget {
  const SiswaPresensiScreen({super.key});

  @override
  ConsumerState<SiswaPresensiScreen> createState() =>
      _SiswaPresensiScreenState();
}

class _SiswaPresensiScreenState extends ConsumerState<SiswaPresensiScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref.read(sismikRepositoryProvider).fetchSiswaSection(
          '/siswa/presensi',
          'sismik:siswa:presensi',
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(title: 'Presensi KBM Siswa', gradient: AppTheme.sismikGradient),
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
          final summary =
              (result.data['summary'] as Map<String, dynamic>?) ?? const {};
          final perMapel = (result.data['per_mapel'] as List? ?? const [])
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
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 2.2,
                  children: [
                    StatSummaryTile(
                      label: 'Hadir',
                      value: '${summary['hadir'] ?? 0}',
                      icon: Icons.check_circle_outline,
                      color: const Color(0xFF0D9488),
                    ),
                    StatSummaryTile(
                      label: 'Izin / Sakit',
                      value:
                          '${((summary['izin'] as num?) ?? 0) + ((summary['sakit'] as num?) ?? 0)}',
                      icon: Icons.medical_information_outlined,
                      color: const Color(0xFFD97706),
                    ),
                    StatSummaryTile(
                      label: 'Alfa / Bolos',
                      value:
                          '${((summary['alfa'] as num?) ?? 0) + ((summary['bolos'] as num?) ?? 0)}',
                      icon: Icons.cancel_outlined,
                      color: Colors.red.shade700,
                    ),
                    StatSummaryTile(
                      label: 'Total Pertemuan',
                      value: '${summary['total'] ?? 0}',
                      icon: Icons.fact_check_outlined,
                      color: const Color(0xFF0F4C81),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const ModernSectionHeader(title: 'Rekap per Mata Pelajaran'),
                const SizedBox(height: 10),
                if (perMapel.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Belum ada data presensi per mapel.'),
                    ),
                  )
                else
                  ...perMapel.map((m) {
                    final mapel = m['mata_pelajaran']?.toString() ??
                        m['mapel']?.toString() ??
                        '-';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        title: Text(
                          mapel,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          'Hadir: ${m['hadir'] ?? 0} • Izin: ${m['izin'] ?? 0} • Sakit: ${m['sakit'] ?? 0} • Alfa: ${m['alfa'] ?? 0}',
                        ),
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
