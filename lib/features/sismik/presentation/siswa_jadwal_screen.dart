import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/sismik_repository.dart';

class JadwalPelajaranScreen extends ConsumerStatefulWidget {
  const JadwalPelajaranScreen({
    super.key,
    required this.isTeacher,
  });

  final bool isTeacher;

  @override
  ConsumerState<JadwalPelajaranScreen> createState() =>
      _JadwalPelajaranScreenState();
}

class _JadwalPelajaranScreenState extends ConsumerState<JadwalPelajaranScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref.read(sismikRepositoryProvider).fetchSiswaSection(
          widget.isTeacher ? '/guru/jadwal' : '/siswa/jadwal',
          widget.isTeacher ? 'sismik:guru:jadwal' : 'sismik:siswa:jadwal',
        );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CachedResult<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(title: const Text('Jadwal Pelajaran')),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Jadwal Pelajaran')),
            body: Center(child: Text('${snapshot.error}')),
          );
        }

        final result = snapshot.data!;
        final rawMap = (result.data[widget.isTeacher ? 'jadwal_per_hari' : 'jadwal']
                as Map<String, dynamic>?) ??
            const {};
        final days = rawMap.keys.where((k) => (rawMap[k] as List?)?.isNotEmpty == true).toList();

        if (days.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Jadwal Pelajaran')),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                OfflineSnapshotBanner(
                  fromCache: result.fromCache,
                  cachedAt: result.cachedAt,
                ),
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('Belum ada jadwal pelajaran aktif.'),
                  ),
                ),
              ],
            ),
          );
        }

        return DefaultTabController(
          length: days.length,
          child: Scaffold(
            appBar: AppBar(
              title: Text(
                widget.isTeacher
                    ? 'Jadwal Mengajar'
                    : 'Jadwal ${result.data['rombel'] ?? ''}',
              ),
              bottom: TabBar(
                isScrollable: true,
                tabs: days.map((d) => Tab(text: d)).toList(),
              ),
            ),
            body: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: OfflineSnapshotBanner(
                    fromCache: result.fromCache,
                    cachedAt: result.cachedAt,
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    children: days.map((day) {
                      final items = (rawMap[day] as List? ?? const [])
                          .whereType<Map<String, dynamic>>()
                          .toList();
                      return RefreshIndicator(
                        onRefresh: () async => setState(_load),
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: items.length,
                          itemBuilder: (_, idx) {
                            final item = items[idx];
                            final jamKe = item['jam_ke']?.toString() ?? '-';
                            final mapel = item['nama_mapel']?.toString() ??
                                item['mapel']?.toString() ??
                                '-';
                            final sub = widget.isTeacher
                                ? 'Rombel ${item['nama_rombel'] ?? '-'}'
                                : (item['nama_guru']?.toString() ??
                                    item['guru']?.toString() ??
                                    '-');

                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                leading: Container(
                                  width: 48,
                                  height: 48,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: AppTheme.primary.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    'JP $jamKe',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                      color: AppTheme.primary,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  mapel,
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                subtitle: Text(sub),
                              ),
                            );
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
