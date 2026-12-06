import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/sismik_repository.dart';

class GuruCptpRppScreen extends ConsumerWidget {
  const GuruCptpRppScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: const AuroraGlassAppBar(
          title: 'CP - TP & RPP',
          subtitle: 'Capaian, tujuan & rencana ajar',
          gradient: AppTheme.sismikGradient,
          bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            indicatorWeight: 2.5,
            dividerColor: Colors.transparent,
            labelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            tabs: [
              Tab(text: 'Capaian (CP)'),
              Tab(text: 'Tujuan (TP)'),
              Tab(text: 'RPP / Modul'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _GuruListTab(
              endpoint: '/guru/cptp',
              cacheKey: 'sismik:guru:cptp',
              listKey: 'capaian',
              titleKey: 'capaian_pembelajaran',
              subtitleKey: 'elemen',
            ),
            _GuruListTab(
              endpoint: '/guru/cptp',
              cacheKey: 'sismik:guru:cptp',
              listKey: 'tujuan',
              titleKey: 'tujuan_pembelajaran',
              subtitleKey: 'fase',
            ),
            _GuruListTab(
              endpoint: '/guru/rpp',
              cacheKey: 'sismik:guru:rpp',
              listKey: 'rencana',
              titleKey: 'materi_pokok',
              subtitleKey: 'mata_pelajaran',
            ),
          ],
        ),
      ),
    );
  }
}

class _GuruListTab extends ConsumerStatefulWidget {
  const _GuruListTab({
    required this.endpoint,
    required this.cacheKey,
    required this.listKey,
    required this.titleKey,
    required this.subtitleKey,
  });

  final String endpoint;
  final String cacheKey;
  final String listKey;
  final String titleKey;
  final String subtitleKey;

  @override
  ConsumerState<_GuruListTab> createState() => _GuruListTabState();
}

class _GuruListTabState extends ConsumerState<_GuruListTab> {
  Future<CachedResult<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref
        .read(sismikRepositoryProvider)
        .fetchGuruSection(widget.endpoint, widget.cacheKey);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CachedResult<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('${snapshot.error}'));
        }
        final result = snapshot.data!;
        final items = (result.data[widget.listKey] as List? ?? const [])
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
              if (items.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Belum ada data pada tab ini.'),
                  ),
                )
              else
                ...items.map((it) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      title: Text(
                        it[widget.titleKey]?.toString() ?? it['judul']?.toString() ?? '-',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                      ),
                      subtitle: Text(it[widget.subtitleKey]?.toString() ?? '-'),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}
