import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/sync/offline_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/modern_widgets.dart';
import '../auth/presentation/auth_controller.dart';
import 'data/pustaka_repository.dart';
import 'presentation/opac_katalog_screen.dart';
import 'presentation/pustaka_literasi_screen.dart';
import 'presentation/pustaka_riwayat_screen.dart';
import 'presentation/staff_sirkulasi_screen.dart';

class PustakaHubScreen extends ConsumerStatefulWidget {
  const PustakaHubScreen({super.key});

  @override
  ConsumerState<PustakaHubScreen> createState() => _PustakaHubScreenState();
}

class _PustakaHubScreenState extends ConsumerState<PustakaHubScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _berandaFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _berandaFuture = ref.read(pustakaRepositoryProvider).fetchBeranda();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);

    final modules = <_PustakaModule>[
      _PustakaModule(
        title: 'Katalog OPAC & E-Book',
        subtitle: 'Cari buku cetak & baca e-book PDF offline',
        badge: 'OPAC',
        icon: Icons.search_rounded,
        color: AppTheme.primary,
        builder: (_) => const OpacKatalogScreen(),
      ),
      _PustakaModule(
        title: 'Riwayat & Perpanjangan',
        subtitle: 'Pinjaman aktif, perpanjang & riwayat baca',
        badge: 'Pinjam',
        icon: Icons.history_rounded,
        color: AppTheme.secondary,
        builder: (_) => const PustakaRiwayatScreen(),
      ),
      _PustakaModule(
        title: 'Literasi & Leaderboard',
        subtitle: 'Poin literasi, lencana & peringkat siswa',
        badge: 'Poin',
        icon: Icons.stars_rounded,
        color: AppTheme.accentAmber,
        builder: (_) => const PustakaLiterasiScreen(),
      ),
      if (auth.isPustakaStaff)
        _PustakaModule(
          title: 'Sirkulasi Staf',
          subtitle: 'Scan barcode pinjam & kembalikan buku',
          badge: 'Staf',
          icon: Icons.qr_code_2_rounded,
          color: AppTheme.indigo,
          builder: (_) => const StaffSirkulasiScreen(),
        ),
    ];

    return RefreshIndicator(
      onRefresh: () async => setState(_load),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
        children: [
          HeroAuroraCard(
            gradient: AppTheme.pustakaGradient,
            shadowColor: AppTheme.secondary,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.28),
                    ),
                  ),
                  child: const Icon(
                    Icons.local_library_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          auth.isPustakaStaff
                              ? 'ANGGOTA + STAF PUSTAKAWAN'
                              : (auth.pustakaConnected
                                  ? 'PERPUSTAKAAN TERHUBUNG'
                                  : 'PUSTAKA DIGITAL'),
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Perpustakaan Digital Smansera',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'OPAC buku cetak, e-book PDF offline & poin literasi',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: Colors.white.withValues(alpha: 0.86),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FutureBuilder<CachedResult<Map<String, dynamic>>>(
            future: _berandaFuture,
            builder: (context, snapshot) {
              final stats = (snapshot.data?.data['koleksi_stats']
                      as Map<String, dynamic>?) ??
                  const {};
              final userStats = (snapshot.data?.data['user_stats']
                      as Map<String, dynamic>?) ??
                  const {};

              if (stats.isEmpty) {
                return const SizedBox.shrink();
              }

              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 9,
                  crossAxisSpacing: 9,
                  childAspectRatio: 2.2,
                  children: [
                    StatSummaryTile(
                      label: 'Judul Koleksi',
                      value: '${stats['judul'] ?? 0}',
                      icon: Icons.library_books_rounded,
                      color: AppTheme.primary,
                    ),
                    StatSummaryTile(
                      label: 'E-Book Digital',
                      value: '${stats['ebook'] ?? 0}',
                      icon: Icons.picture_as_pdf_rounded,
                      color: AppTheme.indigo,
                    ),
                    StatSummaryTile(
                      label: 'Pinjam Aktif',
                      value: '${userStats['active'] ?? 0}',
                      icon: Icons.bookmark_added_rounded,
                      color: AppTheme.secondary,
                    ),
                    StatSummaryTile(
                      label: 'Poin Literasi',
                      value: '${userStats['poin'] ?? 0}',
                      icon: Icons.stars_rounded,
                      color: AppTheme.accentAmber,
                    ),
                  ],
                ),
              );
            },
          ),
          const ModernSectionHeader(
            title: 'Layanan Perpustakaan',
            subtitle: 'Eksplorasi katalog, pinjaman & literasi sekolah',
            accentColor: AppTheme.secondary,
          ),
          const SizedBox(height: 9),
          ...modules.map(
            (item) => ModernMenuCard(
              title: item.title,
              subtitle: item.subtitle,
              badge: item.badge,
              icon: item.icon,
              color: item.color,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: item.builder),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PustakaModule {
  const _PustakaModule({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.builder,
    this.badge,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final WidgetBuilder builder;
  final String? badge;
}
