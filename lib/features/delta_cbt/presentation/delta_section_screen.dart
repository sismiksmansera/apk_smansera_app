import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/delta_repository.dart';

class DeltaSectionScreen extends ConsumerStatefulWidget {
  const DeltaSectionScreen({
    super.key,
    required this.title,
    required this.endpoint,
    required this.cacheKey,
  });

  final String title;
  final String endpoint;
  final String cacheKey;

  @override
  ConsumerState<DeltaSectionScreen> createState() => _DeltaSectionScreenState();
}

class _DeltaSectionScreenState extends ConsumerState<DeltaSectionScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref
        .read(deltaRepositoryProvider)
        .fetchTeacherSection(widget.endpoint, widget.cacheKey);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuroraGlassAppBar(title: widget.title, gradient: AppTheme.deltaGradient),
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
          final listKeys = result.data.entries
              .where((e) => e.value is List)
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
                if (listKeys.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(result.data.toString()),
                    ),
                  )
                else
                  for (final entry in listKeys)
                    ...(entry.value as List).take(50).map((item) {
                      final m = item is Map ? item : {'item': item};
                      final title = m['judul'] ??
                          m['nama_sesi'] ??
                          m['nama'] ??
                          m['title'] ??
                          'Item';
                      final sub = m['mapel'] ??
                          m['kategori'] ??
                          m['status'] ??
                          m['deskripsi'] ??
                          '';
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Text(
                            '$title',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: sub.toString().isNotEmpty
                              ? Text('$sub', maxLines: 2, overflow: TextOverflow.ellipsis)
                              : null,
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
