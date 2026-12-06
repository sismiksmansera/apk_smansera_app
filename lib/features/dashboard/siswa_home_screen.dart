import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets/service_status_card.dart';
import '../auth/presentation/auth_controller.dart';

class SiswaHomeScreen extends ConsumerWidget {
  const SiswaHomeScreen({super.key, required this.onNavigateTab});

  final ValueChanged<int> onNavigateTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final user = auth.user!;
    final periodik = auth.periodik;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  child: Text(
                    user.nama.isNotEmpty ? user.nama[0].toUpperCase() : 'S',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.nama,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Siswa • NISN ${user.nisn ?? user.identityNumber}',
                        style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                      ),
                      if (periodik != null)
                        Text(
                          'TP ${periodik['tahun_pelajaran']} • ${periodik['semester']}',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const ServiceStatusCard(),
        const SizedBox(height: 16),
        const Text(
          'Menu Cepat Siswa',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.5,
          children: [
            _QuickMenuTile(
              icon: Icons.calendar_today_outlined,
              title: 'SISMIK Siswa',
              subtitle: 'Jadwal, Presensi, Nilai, Sholat',
              color: Colors.blue.shade700,
              onTap: () => onNavigateTab(1),
            ),
            _QuickMenuTile(
              icon: Icons.quiz_outlined,
              title: 'Delta CBT',
              subtitle: 'Ujian, Latihan, Modul, AKB',
              color: Colors.indigo.shade700,
              onTap: () => onNavigateTab(2),
            ),
            _QuickMenuTile(
              icon: Icons.menu_book_outlined,
              title: 'Pustaka',
              subtitle: 'Katalog, E-Book, Literasi',
              color: Colors.teal.shade700,
              onTap: () => onNavigateTab(3),
            ),
            _QuickMenuTile(
              icon: Icons.sync_outlined,
              title: 'Akun & Sync',
              subtitle: 'Antrean Offline & Profil',
              color: Colors.orange.shade800,
              onTap: () => onNavigateTab(4),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuickMenuTile extends StatelessWidget {
  const _QuickMenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(height: 8),
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
