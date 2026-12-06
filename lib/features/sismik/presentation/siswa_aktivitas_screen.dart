import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/sismik_repository.dart';

class SiswaAktivitasScreen extends ConsumerWidget {
  const SiswaAktivitasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 6,
      child: Scaffold(
        appBar: const AuroraGlassAppBar(
          title: 'Aktivitas & Pembinaan Siswa',
          subtitle: 'Mapel, prestasi, ekskul & BK',
          gradient: AppTheme.sismikGradient,
          bottom: TabBar(
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            indicatorWeight: 2.5,
            dividerColor: Colors.transparent,
            labelStyle: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
            tabs: [
              Tab(text: 'Mapel'),
              Tab(text: 'Prestasi'),
              Tab(text: 'Ekskul'),
              Tab(text: 'Catatan BK'),
              Tab(text: 'Guru Wali'),
              Tab(text: 'Riwayat'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _SimpleApiListTab(
              endpoint: '/siswa/mapel',
              cacheKey: 'sismik:siswa:mapel',
              listKey: 'mapel',
              titleKey: 'mata_pelajaran',
              subtitleKey: 'guru',
              icon: Icons.menu_book_rounded,
            ),
            _SimpleApiListTab(
              endpoint: '/siswa/prestasi',
              cacheKey: 'sismik:siswa:prestasi',
              listKey: 'prestasi',
              titleKey: 'nama_kompetisi',
              subtitleKey: 'juara',
              icon: Icons.emoji_events_rounded,
            ),
            _SimpleApiListTab(
              endpoint: '/siswa/ekstrakurikuler',
              cacheKey: 'sismik:siswa:ekskul',
              listKey: 'ekstrakurikuler',
              titleKey: 'nama_ekstrakurikuler',
              subtitleKey: 'nilai',
              icon: Icons.groups_rounded,
            ),
            _SimpleApiListTab(
              endpoint: '/siswa/catatan-bk',
              cacheKey: 'sismik:siswa:bk',
              listKey: 'catatan',
              titleKey: 'masalah',
              subtitleKey: 'tindak_lanjut',
              icon: Icons.psychology_rounded,
            ),
            _SimpleApiListTab(
              endpoint: '/siswa/catatan-guru-wali',
              cacheKey: 'sismik:siswa:guru_wali',
              listKey: 'catatan',
              titleKey: 'catatan',
              subtitleKey: 'tanggal_pencatatan',
              icon: Icons.support_agent_rounded,
            ),
            _SimpleApiListTab(
              endpoint: '/siswa/riwayat-akademik',
              cacheKey: 'sismik:siswa:riwayat_akademik',
              listKey: 'riwayat',
              titleKey: 'rombel',
              subtitleKey: 'rata_rata',
              icon: Icons.history_edu_rounded,
            ),
          ],
        ),
      ),
    );
  }
}

class _SimpleApiListTab extends ConsumerStatefulWidget {
  const _SimpleApiListTab({
    required this.endpoint,
    required this.cacheKey,
    required this.listKey,
    required this.titleKey,
    required this.subtitleKey,
    required this.icon,
  });

  final String endpoint;
  final String cacheKey;
  final String listKey;
  final String titleKey;
  final String subtitleKey;
  final IconData icon;

  @override
  ConsumerState<_SimpleApiListTab> createState() => _SimpleApiListTabState();
}

class _SimpleApiListTabState extends ConsumerState<_SimpleApiListTab> {
  Future<CachedResult<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref
        .read(sismikRepositoryProvider)
        .fetchSiswaSection(widget.endpoint, widget.cacheKey);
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
        final rawList = (result.data[widget.listKey] as List? ?? const [])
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
              if (rawList.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Belum ada data pada bagian ini.'),
                  ),
                )
              else
                ...rawList.map((item) {
                  final nestedEkskul = item['ekstrakurikuler'] as Map<String, dynamic>?;
                  final title = item[widget.titleKey] ??
                      nestedEkskul?['nama_ekstrakurikuler'] ??
                      item['judul'] ??
                      item['nama'] ??
                      '-';
                  final sub = item[widget.subtitleKey] ??
                      item['tanggal'] ??
                      item['status'] ??
                      '';
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: CircleAvatar(child: Icon(widget.icon)),
                      title: Text('$title', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: sub.toString().isNotEmpty ? Text('$sub') : null,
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
