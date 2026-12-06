import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/pustaka_repository.dart';
import 'biblio_detail_screen.dart';

class OpacKatalogScreen extends ConsumerStatefulWidget {
  const OpacKatalogScreen({super.key});

  @override
  ConsumerState<OpacKatalogScreen> createState() => _OpacKatalogScreenState();
}

class _OpacKatalogScreenState extends ConsumerState<OpacKatalogScreen> {
  final _searchCtrl = TextEditingController();
  bool _onlyTersedia = false;
  bool _onlyEbook = false;
  Future<CachedResult<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _load() {
    _future = ref.read(pustakaRepositoryProvider).fetchKatalog(
          q: _searchCtrl.text,
          tersedia: _onlyTersedia,
          ebook: _onlyEbook,
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(title: 'Katalog OPAC Pustaka', gradient: AppTheme.pustakaGradient),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => setState(_load),
                  decoration: InputDecoration(
                    hintText: 'Cari judul, pengarang, ISBN, atau barcode...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.arrow_forward),
                      onPressed: () => setState(_load),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    FilterChip(
                      label: const Text('Tersedia'),
                      selected: _onlyTersedia,
                      onSelected: (v) => setState(() {
                        _onlyTersedia = v;
                        _load();
                      }),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('Ada E-Book'),
                      selected: _onlyEbook,
                      onSelected: (v) => setState(() {
                        _onlyEbook = v;
                        _load();
                      }),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<CachedResult<Map<String, dynamic>>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('${snapshot.error}'));
                }

                final result = snapshot.data!;
                final bibliosObj = result.data['biblios'] as Map<String, dynamic>?;
                final items = ((bibliosObj?['data'] as List?) ?? const [])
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
                            child: Text('Tidak ada buku yang cocok.'),
                          ),
                        )
                      else
                        ...items.map((b) {
                          final id = (b['id'] as num).toInt();
                          final judul = b['judul']?.toString() ?? '-';
                          final pengarang = b['pengarang']?.toString() ?? '-';
                          final avail = (b['available_items_count'] as num?)?.toInt() ?? 0;
                          final ebookCount = (b['digital_assets_count'] as num?)?.toInt() ?? 0;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              leading: CircleAvatar(
                                child: Icon(
                                  ebookCount > 0 ? Icons.picture_as_pdf : Icons.menu_book,
                                ),
                              ),
                              title: Text(judul, style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text('$pengarang • Tersedia: $avail • E-Book: $ebookCount'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => BiblioDetailScreen(biblioId: id, title: judul),
                                ),
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
