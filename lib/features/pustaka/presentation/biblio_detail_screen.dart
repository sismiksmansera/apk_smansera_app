import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/offline_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../../sismik/data/sismik_repository.dart';
import '../../sismik/presentation/guru_bk_widgets.dart';
import '../data/pustaka_repository.dart';
import 'ebook_reader_screen.dart';
import 'widgets/book_cover_thumb.dart';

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
    _future =
        ref.read(pustakaRepositoryProvider).fetchBiblioDetail(widget.biblioId);
  }

  Future<void> _toggleFav() async {
    try {
      final res = await ref
          .read(pustakaRepositoryProvider)
          .toggleFavorite(widget.biblioId);
      setState(_load);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message']?.toString() ?? 'Favorit diperbarui'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    }
  }

  Future<void> _reserve() async {
    try {
      final res = await ref
          .read(pustakaRepositoryProvider)
          .reserveBiblio(widget.biblioId);
      setState(_load);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message']?.toString() ?? 'Reservasi diproses'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surface,
      appBar: AuroraGlassAppBar(
        title: widget.title,
        subtitle: 'Detail koleksi pustaka',
        gradient: AppTheme.pustakaGradient,
      ),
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
                child: Text('${snapshot.error}', textAlign: TextAlign.center),
              ),
            );
          }

          final result = snapshot.data!;
          final biblio = safeJsonMap(result.data['biblio']);
          final isFav = result.data['is_favorited'] == true;
          final assets = safeJsonMapList(biblio['digital_assets']);
          final items = safeJsonMapList(biblio['items']);
          final cat = safeJsonMap(biblio['category']);
          final catName = cat['nama']?.toString() ?? '';

          return RefreshIndicator(
            onRefresh: () async => setState(_load),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                OfflineSnapshotBanner(
                  fromCache: result.fromCache,
                  cachedAt: result.cachedAt,
                ),
                ModernCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          BookCoverThumb(
                            sampul: biblio['sampul'],
                            biblioId: widget.biblioId,
                            width: 90,
                            height: 128,
                            borderRadius: 12,
                            hasEbook: assets.isNotEmpty,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (catName.isNotEmpty) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppTheme.secondary
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      catName,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.secondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                ],
                                Text(
                                  biblio['judul']?.toString() ?? widget.title,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.ink,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _metaRow(
                                  Icons.person_outline_rounded,
                                  biblio['pengarang']?.toString() ?? '-',
                                ),
                                const SizedBox(height: 3),
                                _metaRow(
                                  Icons.business_outlined,
                                  '${biblio['penerbit'] ?? '-'} (${biblio['tahun_terbit'] ?? '-'})',
                                ),
                                const SizedBox(height: 3),
                                _metaRow(
                                  Icons.qr_code_2_rounded,
                                  'ISBN: ${biblio['isbn'] ?? '-'}',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _toggleFav,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: isFav
                                    ? const Color(0xFFDC2626)
                                    : AppTheme.ink,
                                side: BorderSide(
                                  color: isFav
                                      ? const Color(0xFFFCA5A5)
                                      : AppTheme.cardBorder,
                                ),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                              ),
                              icon: Icon(
                                isFav
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                size: 18,
                              ),
                              label: Text(isFav ? 'Difavoritkan' : 'Favorit'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _reserve,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.secondary,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                              ),
                              icon: const Icon(Icons.bookmark_add_outlined,
                                  size: 18),
                              label: const Text('Reservasi'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (assets.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  ModernSectionHeader(
                    title: 'Koleksi E-Book Digital (${assets.length})',
                    subtitle: 'Ketuk untuk membaca langsung di aplikasi',
                    accentColor: AppTheme.secondary,
                  ),
                  const SizedBox(height: 8),
                  ...assets.map((a) {
                    final assetId = safeJsonInt(a['id']);
                    final namaFile =
                        a['nama_file']?.toString() ?? 'E-Book PDF';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ModernCard(
                        padding: const EdgeInsets.all(12),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => EbookReaderScreen(
                              assetId: assetId,
                              title: namaFile,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            BookCoverThumb(
                              sampul: a['sampul'] ?? biblio['sampul'],
                              biblioId: widget.biblioId,
                              width: 46,
                              height: 62,
                              borderRadius: 8,
                              hasEbook: true,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    namaFile,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Akses: ${a['akses'] ?? 'umum'}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color:
                                    AppTheme.secondary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.menu_book_rounded,
                                      size: 14, color: AppTheme.secondary),
                                  SizedBox(width: 4),
                                  Text(
                                    'Baca',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.secondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
                const SizedBox(height: 18),
                ModernSectionHeader(
                  title: 'Eksemplar Fisik (${items.length})',
                  subtitle: 'Status ketersediaan buku di rak perpustakaan',
                  accentColor: AppTheme.primary,
                ),
                const SizedBox(height: 8),
                if (items.isEmpty)
                  const ModernCard(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Center(
                        child: Text(
                          'Tidak ada eksemplar fisik tercatat.',
                          style: TextStyle(color: AppTheme.muted, fontSize: 12.5),
                        ),
                      ),
                    ),
                  )
                else
                  ...items.map((it) {
                    final status = (it['status'] ?? '-').toString();
                    final isAvail = status.toLowerCase() == 'tersedia';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ModernCard(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        child: Row(
                          children: [
                            const Icon(Icons.qr_code_rounded,
                                size: 20, color: AppTheme.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Barcode: ${it['barcode'] ?? '-'}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Kondisi: ${it['kondisi'] ?? '-'}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: isAvail
                                    ? const Color(0xFFD1FAE5)
                                    : const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                status.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: isAvail
                                      ? const Color(0xFF065F46)
                                      : const Color(0xFF92400E),
                                ),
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
    );
  }

  Widget _metaRow(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 13.5, color: AppTheme.muted),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.muted,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}
