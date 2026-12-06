import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/pustaka_repository.dart';
import 'ebook_reader_screen.dart';

class BiblioDetailScreen extends ConsumerStatefulWidget {
  const BiblioDetailScreen({
    super.key,
    required this.biblioId,
    required this.title,
  });

  final int biblioId;
  final String title;

  @override
  ConsumerState<BiblioDetailScreen> createState() => _BiblioDetailScreenState();
}

class _BiblioDetailScreenState extends ConsumerState<BiblioDetailScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref.read(pustakaRepositoryProvider).fetchBiblioDetail(widget.biblioId);
  }

  Future<void> _toggleFav() async {
    try {
      final res = await ref.read(pustakaRepositoryProvider).toggleFavorite(widget.biblioId);
      setState(_load);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message']?.toString() ?? 'Favorit diperbarui')),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _reserve() async {
    try {
      final res = await ref.read(pustakaRepositoryProvider).reserveBiblio(widget.biblioId);
      setState(_load);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message']?.toString() ?? 'Reservasi diproses')),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuroraGlassAppBar(title: widget.title, gradient: AppTheme.pustakaGradient),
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
          final biblio = (result.data['biblio'] as Map<String, dynamic>?) ?? const {};
          final isFav = result.data['is_favorited'] == true;
          final assets = (biblio['digital_assets'] as List? ?? const [])
              .whereType<Map<String, dynamic>>()
              .toList();
          final items = (biblio['items'] as List? ?? const [])
              .whereType<Map<String, dynamic>>()
              .toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              OfflineSnapshotBanner(
                fromCache: result.fromCache,
                cachedAt: result.cachedAt,
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        biblio['judul']?.toString() ?? widget.title,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Text('Pengarang: ${biblio['pengarang'] ?? '-'}'),
                      Text('Penerbit: ${biblio['penerbit'] ?? '-'} (${biblio['tahun_terbit'] ?? '-'})'),
                      Text('ISBN: ${biblio['isbn'] ?? '-'}'),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _toggleFav,
                            icon: Icon(isFav ? Icons.favorite : Icons.favorite_border),
                            label: Text(isFav ? 'Difavoritkan' : 'Favorit'),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: _reserve,
                            icon: const Icon(Icons.bookmark_add_outlined),
                            label: const Text('Reservasi'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (assets.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text('Koleksi E-Book Digital', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ...assets.map((a) {
                  final assetId = (a['id'] as num).toInt();
                  final namaFile = a['nama_file']?.toString() ?? 'E-Book PDF';
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.picture_as_pdf)),
                      title: Text(namaFile),
                      subtitle: Text('Akses: ${a['akses'] ?? 'umum'}'),
                      trailing: const Icon(Icons.open_in_new),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => EbookReaderScreen(
                            assetId: assetId,
                            title: namaFile,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ],
              const SizedBox(height: 14),
              Text('Eksemplar Fisik (${items.length})', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ...items.map((it) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text('Barcode: ${it['barcode'] ?? '-'}'),
                      subtitle: Text('Status: ${it['status'] ?? '-'} • Kondisi: ${it['kondisi'] ?? '-'}'),
                    ),
                  )),
            ],
          );
        },
      ),
    );
  }
}
