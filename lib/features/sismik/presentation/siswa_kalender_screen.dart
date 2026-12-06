import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/sismik_repository.dart';

class KalenderPendidikanScreen extends ConsumerStatefulWidget {
  const KalenderPendidikanScreen({super.key, required this.isTeacher});

  final bool isTeacher;

  @override
  ConsumerState<KalenderPendidikanScreen> createState() =>
      _KalenderPendidikanScreenState();
}

class _KalenderPendidikanScreenState
    extends ConsumerState<KalenderPendidikanScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref.read(sismikRepositoryProvider).fetchSiswaSection(
          widget.isTeacher
              ? '/guru/kalender-pendidikan'
              : '/siswa/kalender-pendidikan',
          widget.isTeacher ? 'sismik:guru:kalender' : 'sismik:siswa:kalender',
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(title: 'Kalender Pendidikan', gradient: AppTheme.sismikGradient),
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
          final events = (result.data['events'] as List? ?? const [])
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
                if (events.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Belum ada agenda kalender pada bulan ini.'),
                    ),
                  )
                else
                  ...events.map((ev) {
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.event_rounded, color: AppTheme.primary),
                        ),
                        title: Text(
                          ev['judul']?.toString() ?? ev['keterangan']?.toString() ?? 'Agenda',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${ev['tanggal_mulai'] ?? ''} s.d. ${ev['tanggal_selesai'] ?? ev['tanggal_mulai'] ?? ''}',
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
