import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets/service_status_card.dart';
import '../auth/presentation/auth_controller.dart';

class GuruHomeScreen extends ConsumerWidget {
  const GuruHomeScreen({super.key, required this.onNavigateTab});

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
                    user.nama.isNotEmpty ? user.nama[0].toUpperCase() : 'G',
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
                        '${user.role.label} • NIP ${user.nip ?? user.identityNumber}',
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
          'Menu Cepat Guru & Staf',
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
            _GuruQuickTile(
              icon: Icons.fact_check_outlined,
              title: 'SISMIK Guru',
              subtitle: 'Presensi JP, Nilai, Raport, Tugas',
              color: Colors.blue.shade700,
              onTap: () => onNavigateTab(1),
            ),
            _GuruQuickTile(
              icon: Icons.assignment_outlined,
              title: 'Delta CBT Guru',
              subtitle: 'Bank Soal, Monitor Sesi, OMR',
              color: Colors.indigo.shade700,
              onTap: () => onNavigateTab(2),
            ),
            _GuruQuickTile(
              icon: Icons.local_library_outlined,
              title: 'Pustaka',
              subtitle: auth.isPustakaStaff
                  ? 'Sirkulasi, Opname, Katalog'
                  : 'Katalog, Riwayat, E-Book',
              color: Colors.teal.shade700,
              onTap: () => onNavigateTab(3),
            ),
            _GuruQuickTile(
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

class _GuruQuickTile extends StatelessWidget {
  const _GuruQuickTile({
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
