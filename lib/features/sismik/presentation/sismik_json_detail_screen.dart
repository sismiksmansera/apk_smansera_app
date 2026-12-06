import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/sismik_repository.dart';

class SismikSectionScreen extends ConsumerStatefulWidget {
  const SismikSectionScreen({
    super.key,
    required this.title,
    required this.endpoint,
    required this.cacheKey,
    this.query,
  });

  final String title;
  final String endpoint;
  final String cacheKey;
  final Map<String, dynamic>? query;

  @override
  ConsumerState<SismikSectionScreen> createState() => _SismikSectionScreenState();
}

class _SismikSectionScreenState extends ConsumerState<SismikSectionScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref.read(sismikRepositoryProvider).fetchSiswaSection(
          widget.endpoint,
          widget.cacheKey,
          query: widget.query,
        );
  }

  Future<void> _refresh() async {
    setState(_load);
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuroraGlassAppBar(title: widget.title, gradient: AppTheme.sismikGradient),
      body: FutureBuilder<CachedResult<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 42, color: Colors.red),
                    const SizedBox(height: 12),
                    Text(snapshot.error.toString(), textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: _refresh, child: const Text('Coba Lagi')),
                  ],
                ),
              ),
            );
          }

          final result = snapshot.data!;
          final entries = result.data.entries
              .where((e) => e.key != 'success' && e.key != 'ok')
              .toList();

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                OfflineSnapshotBanner(
                  fromCache: result.fromCache,
                  cachedAt: result.cachedAt,
                ),
                if (entries.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Belum ada data tersedia.'),
                    ),
                  )
                else
                  ...entries.map((entry) => _SectionValueCard(
                        label: entry.key,
                        value: entry.value,
                      )),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SectionValueCard extends StatelessWidget {
  const _SectionValueCard({required this.label, required this.value});

  final String label;
  final dynamic value;

  @override
  Widget build(BuildContext context) {
    final prettyLabel = label.replaceAll('_', ' ').toUpperCase();

    if (value is List) {
      return Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$prettyLabel (${value.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 8),
              if (value.isEmpty)
                const Text('Tidak ada item.', style: TextStyle(color: Colors.grey))
              else
                ...value.take(50).map((item) => _renderListItem(item)),
            ],
          ),
        ),
      );
    }

    if (value is Map) {
      return Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                prettyLabel,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 8),
              ...value.entries.map(
                (e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(
                          e.key.toString().replaceAll('_', ' '),
                          style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                        ),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text(
                          '${e.value ?? '-'}',
                          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        title: Text(prettyLabel, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        subtitle: Text('${value ?? '-'}', style: const TextStyle(fontSize: 14, color: Colors.black87)),
      ),
    );
  }

  Widget _renderListItem(dynamic item) {
    if (item is Map) {
      final pairs = item.entries
          .where((e) => e.value != null && e.value.toString().isNotEmpty)
          .take(5)
          .map((e) => '${e.key}: ${e.value}')
          .join(' • ');
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Text(pairs, style: const TextStyle(fontSize: 12)),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text('• $item', style: const TextStyle(fontSize: 12)),
    );
  }
}
