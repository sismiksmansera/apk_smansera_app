import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../auth/presentation/auth_controller.dart';
import 'presentation/opac_katalog_screen.dart';
import 'presentation/pustaka_literasi_screen.dart';
import 'presentation/pustaka_riwayat_screen.dart';
import 'presentation/staff_sirkulasi_screen.dart';

class PustakaHubScreen extends ConsumerWidget {
  const PustakaHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);

    final modules = <_PustakaModule>[
      _PustakaModule(
        title: 'Katalog OPAC & E-Book',
        subtitle: 'Cari buku cetak & baca e-book PDF offline',
        icon: Icons.search_outlined,
        builder: (_) => const OpacKatalogScreen(),
      ),
      _PustakaModule(
        title: 'Riwayat & Perpanjangan',
        subtitle: 'Pinjaman aktif, perpanjang & riwayat baca',
        icon: Icons.history_outlined,
        builder: (_) => const PustakaRiwayatScreen(),
      ),
      _PustakaModule(
        title: 'Literasi & Leaderboard',
        subtitle: 'Poin literasi, lencana, dan peringkat siswa',
        icon: Icons.stars_outlined,
        builder: (_) => const PustakaLiterasiScreen(),
      ),
      if (auth.isPustakaStaff)
        _PustakaModule(
          title: 'Sirkulasi Staf (Scan Barcode)',
          subtitle: 'Pinjam & kembalikan buku via kamera HP',
          icon: Icons.qr_code_2_outlined,
          builder: (_) => const StaffSirkulasiScreen(),
        ),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: Icon(
              auth.pustakaConnected ? Icons.verified_user_outlined : Icons.warning_amber_outlined,
              color: auth.pustakaConnected ? Colors.teal : Colors.orange,
            ),
            title: Text(
              auth.pustakaConnected ? 'Terhubung ke Pustaka' : 'Pustaka Belum Terhubung',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              auth.isPustakaStaff ? 'Mode Anggota + Staf Pustakawan' : 'Mode Anggota Perpustakaan',
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...modules.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: ListTile(
                leading: CircleAvatar(child: Icon(item.icon)),
                title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(item.subtitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: item.builder),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PustakaModule {
  const _PustakaModule({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.builder,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final WidgetBuilder builder;
}
