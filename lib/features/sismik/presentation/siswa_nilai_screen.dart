import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/sismik_repository.dart';

class SiswaNilaiScreen extends ConsumerStatefulWidget {
  const SiswaNilaiScreen({super.key});

  @override
  ConsumerState<SiswaNilaiScreen> createState() => _SiswaNilaiScreenState();
}

class _SiswaNilaiScreenState extends ConsumerState<SiswaNilaiScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref.read(sismikRepositoryProvider).fetchSiswaSection(
          '/siswa/nilai',
          'sismik:siswa:nilai',
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(title: 'Nilai & Capaian Siswa', gradient: AppTheme.sismikGradient),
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
          final lists = result.data.entries.where((e) => e.value is List).toList();

          return RefreshIndicator(
            onRefresh: () async => setState(_load),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                OfflineSnapshotBanner(
                  fromCache: result.fromCache,
                  cachedAt: result.cachedAt,
                ),
                if (lists.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Belum ada data nilai untuk periode aktif.'),
                    ),
                  )
                else
                  for (final entry in lists) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8, top: 6),
                      child: Text(
                        entry.key.replaceAll('_', ' ').toUpperCase(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ),
                    ...(entry.value as List).whereType<Map<String, dynamic>>().map((item) {
                      final title = item['nama_mapel'] ??
                          item['mapel'] ??
                          item['materi'] ??
                          item['judul'] ??
                          '-';
                      final nilai = item['nilai'] ??
                          item['nilai_akhir'] ??
                          item['rata_rata'] ??
                          '-';
                      final sub = item['nama_guru'] ??
                          item['jenis_penilaian'] ??
                          item['tanggal_penilaian'] ??
                          '';

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Text(
                            '$title',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: sub.toString().isNotEmpty ? Text('$sub') : null,
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$nilai',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: AppTheme.primary,
                              ),
                            ),
                          ),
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
