import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/offline_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../../sismik/data/sismik_repository.dart';
import '../../sismik/presentation/guru_bk_widgets.dart';
import '../data/pustaka_repository.dart';
import 'biblio_detail_screen.dart';
import 'widgets/book_cover_thumb.dart';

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
      backgroundColor: AppTheme.surface,
      appBar: AuroraGlassAppBar(
        title: 'Katalog OPAC Pustaka',
        subtitle: 'Cari koleksi buku cetak & e-book',
        gradient: AppTheme.pustakaGradient,
        actions: [
          IconButton(
            onPressed: () => setState(_load),
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: AppTheme.cardBorder)),
            ),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => setState(_load),
                  decoration: InputDecoration(
                    hintText: 'Cari judul, pengarang, ISBN, atau barcode...',
                    hintStyle:
                        const TextStyle(fontSize: 13, color: AppTheme.muted),
                    prefixIcon:
                        const Icon(Icons.search_rounded, color: AppTheme.muted),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_searchCtrl.text.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(_load);
                            },
                          ),
                        IconButton(
                          icon: const Icon(Icons.arrow_forward_rounded,
                              color: AppTheme.secondary),
                          onPressed: () => setState(_load),
                        ),
                      ],
                    ),
                    filled: true,
                    fillColor: AppTheme.surface,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppTheme.cardBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppTheme.cardBorder),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _buildFilterPill(
                      label: 'Tersedia',
                      icon: Icons.check_circle_outline_rounded,
                      selected: _onlyTersedia,
                      onTap: () => setState(() {
                        _onlyTersedia = !_onlyTersedia;
                        _load();
                      }),
                    ),
                    const SizedBox(width: 8),
                    _buildFilterPill(
                      label: 'Ada E-Book',
                      icon: Icons.picture_as_pdf_rounded,
                      selected: _onlyEbook,
                      onTap: () => setState(() {
                        _onlyEbook = !_onlyEbook;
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
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${snapshot.error}', textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: () => setState(_load),
                            child: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final result = snapshot.data!;
                final bibliosObj = safeJsonMap(result.data['biblios']);
                final items = safeJsonMapList(bibliosObj['data']);

                return RefreshIndicator(
                  onRefresh: () async => setState(_load),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    children: [
                      OfflineSnapshotBanner(
                        fromCache: result.fromCache,
                        cachedAt: result.cachedAt,
                      ),
                      if (items.isEmpty)
                        const ModernCard(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 28),
                            child: Center(
                              child: Text(
                                'Tidak ada buku yang cocok.',
                                style: TextStyle(color: AppTheme.muted),
                              ),
                            ),
                          ),
                        )
                      else
                        ...items.map((b) {
                          final id = safeJsonInt(b['id']);
                          final judul = b['judul']?.toString() ?? '-';
                          final pengarang = b['pengarang']?.toString() ?? '-';
                          final avail = safeJsonInt(b['available_items_count']);
                          final ebookCount =
                              safeJsonInt(b['digital_assets_count']);
                          final cat = safeJsonMap(b['category']);
                          final catName = cat['nama']?.toString() ?? '';

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: ModernCard(
                              padding: const EdgeInsets.all(12),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => BiblioDetailScreen(
                                      biblioId: id, title: judul),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  BookCoverThumb(
                                    sampul: b['sampul'],
                                    biblioId: id,
                                    width: 56,
                                    height: 80,
                                    hasEbook: ebookCount > 0,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (catName.isNotEmpty) ...[
                                          Text(
                                            catName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              color: AppTheme.secondary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                        ],
                                        Text(
                                          judul,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                            color: AppTheme.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          pengarang,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppTheme.muted,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: [
                                            _statBadge(
                                              'Tersedia: $avail',
                                              avail > 0
                                                  ? const Color(0xFFD1FAE5)
                                                  : const Color(0xFFF1F5F9),
                                              avail > 0
                                                  ? const Color(0xFF065F46)
                                                  : AppTheme.muted,
                                            ),
                                            if (ebookCount > 0)
                                              _statBadge(
                                                'E-Book ($ebookCount)',
                                                const Color(0xFFE0E7FF),
                                                const Color(0xFF3730A3),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Padding(
                                    padding: EdgeInsets.only(top: 26),
                                    child: Icon(
                                      Icons.chevron_right_rounded,
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ],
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

  Widget _buildFilterPill({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppTheme.secondary : AppTheme.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppTheme.secondary : AppTheme.cardBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? Colors.white : AppTheme.muted,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppTheme.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statBadge(String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: fg,
          ),
        ),
      );
}
