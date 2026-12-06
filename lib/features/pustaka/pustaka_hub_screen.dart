import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/sync/offline_repository.dart';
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
        icon: Icons.search_rounded,
        color: const Color(0xFF0F4C81),
        builder: (_) => const OpacKatalogScreen(),
      ),
      _PustakaModule(
        title: 'Riwayat & Perpanjangan',
        subtitle: 'Pinjaman aktif, perpanjang & riwayat baca',
        icon: Icons.history_rounded,
        color: const Color(0xFF0D9488),
        builder: (_) => const PustakaRiwayatScreen(),
      ),
      _PustakaModule(
        title: 'Literasi & Leaderboard',
        subtitle: 'Poin literasi, lencana, dan peringkat siswa',
        icon: Icons.stars_rounded,
        color: const Color(0xFFD97706),
        builder: (_) => const PustakaLiterasiScreen(),
      ),
      if (auth.isPustakaStaff)
        _PustakaModule(
          title: 'Sirkulasi Staf (Scan Barcode)',
          subtitle: 'Pinjam & kembalikan buku via kamera HP',
          icon: Icons.qr_code_2_rounded,
          color: const Color(0xFF3730A3),
          builder: (_) => const StaffSirkulasiScreen(),
        ),
    ];

    return RefreshIndicator(
      onRefresh: () async => setState(_load),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FutureBuilder<CachedResult<Map<String, dynamic>>>(
            future: _berandaFuture,
            builder: (context, snapshot) {
              final stats = (snapshot.data?.data['koleksi_stats'] as Map<String, dynamic>?) ??
                  const {};
              final userStats = (snapshot.data?.data['user_stats'] as Map<String, dynamic>?) ??
                  const {};

              if (stats.isEmpty) {
                return Card(
                  child: ListTile(
                    leading: Icon(
                      auth.pustakaConnected ? Icons.verified_user_rounded : Icons.warning_amber_rounded,
                      color: auth.pustakaConnected ? const Color(0xFF0D9488) : Colors.orange,
                    ),
                    title: Text(
                      auth.pustakaConnected ? 'Terhubung ke Pustaka' : 'Pustaka Belum Terhubung',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      auth.isPustakaStaff ? 'Mode Anggota + Staf Pustakawan' : 'Mode Anggota Perpustakaan',
                    ),
                  ),
                );
              }

              return GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 2.15,
                children: [
                  StatSummaryTile(
                    label: 'Judul Koleksi',
                    value: '${stats['judul'] ?? 0}',
                    icon: Icons.library_books_outlined,
                    color: const Color(0xFF0F4C81),
                  ),
                  StatSummaryTile(
                    label: 'E-Book Digital',
                    value: '${stats['ebook'] ?? 0}',
                    icon: Icons.picture_as_pdf_outlined,
                    color: const Color(0xFF3730A3),
                  ),
                  StatSummaryTile(
                    label: 'Pinjam Aktif',
                    value: '${userStats['active'] ?? 0}',
                    icon: Icons.bookmark_added_outlined,
                    color: const Color(0xFF0D9488),
                  ),
                  StatSummaryTile(
                    label: 'Poin Literasi',
                    value: '${userStats['poin'] ?? 0}',
                    icon: Icons.stars_outlined,
                    color: const Color(0xFFD97706),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          const ModernSectionHeader(
            title: 'Layanan Perpustakaan',
            subtitle: 'Katalog OPAC, E-Book PDF offline & literasi',
          ),
          const SizedBox(height: 10),
          ...modules.map(
            (item) => ModernMenuCard(
              title: item.title,
              subtitle: item.subtitle,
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
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final WidgetBuilder builder;
}
