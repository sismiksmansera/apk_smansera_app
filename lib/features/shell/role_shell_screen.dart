import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/sync/sync_engine.dart';
import '../../core/widgets/service_status_card.dart';
import '../../core/widgets/sync_status_bar.dart';
import '../auth/presentation/auth_controller.dart';
import '../dashboard/guru_home_screen.dart';
import '../dashboard/siswa_home_screen.dart';
import '../delta_cbt/delta_hub_screen.dart';
import '../pustaka/pustaka_hub_screen.dart';
import '../sismik/sismik_hub_screen.dart';

class RoleShellScreen extends ConsumerStatefulWidget {
  const RoleShellScreen({super.key});

  @override
  ConsumerState<RoleShellScreen> createState() => _RoleShellScreenState();
}

class _RoleShellScreenState extends ConsumerState<RoleShellScreen> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final user = auth.user!;
    final isTeacher = user.role.isTeacherGroup;

    // Pastikan SyncEngine aktif memantau konektivitas sejak awal sesi
    ref.watch(syncEngineProvider);

    final titles = [
      isTeacher ? 'Beranda Guru' : 'Beranda Siswa',
      'SISMIK',
      'Delta CBT',
      'Pustaka',
      'Akun & Sync',
    ];

    final pages = [
      isTeacher
          ? GuruHomeScreen(onNavigateTab: (i) => setState(() => _tabIndex = i))
          : SiswaHomeScreen(onNavigateTab: (i) => setState(() => _tabIndex = i)),
      const SismikHubScreen(),
      const DeltaHubScreen(),
      const PustakaHubScreen(),
      const _AccountAndSyncTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_tabIndex]),
        actions: const [SyncStatusChip()],
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.school_outlined),
            selectedIcon: Icon(Icons.school),
            label: 'SISMIK',
          ),
          NavigationDestination(
            icon: Icon(Icons.quiz_outlined),
            selectedIcon: Icon(Icons.quiz),
            label: 'Delta CBT',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'Pustaka',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Akun',
          ),
        ],
      ),
    );
  }
}

class _AccountAndSyncTab extends ConsumerWidget {
  const _AccountAndSyncTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final syncState = ref.watch(syncEngineProvider);
    final pendingCount = ref.watch(pendingSyncCountProvider).valueOrNull ?? 0;
    final user = auth.user!;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: Text(user.nama, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${user.role.label} • ${user.identityNumber}'),
          ),
        ),
        const SizedBox(height: 12),
        const ServiceStatusCard(),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Mesin Offline Sync',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 8),
                Text('Antrean tertunda: $pendingCount item'),
                if (syncState.lastSyncedAt != null)
                  Text('Sinkron terakhir: ${syncState.lastSyncedAt}'),
                if (syncState.lastError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Error terakhir: ${syncState.lastError}',
                      style: TextStyle(color: Colors.red.shade700, fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: syncState.isSyncing
                      ? null
                      : () => ref.read(syncEngineProvider.notifier).syncNow(),
                  icon: const Icon(Icons.sync),
                  label: Text(syncState.isSyncing ? 'Menyinkronkan...' : 'Sync Sekarang'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: auth.isLoading
              ? null
              : () async {
                  await ref.read(appDatabaseProvider).clearAllUserData();
                  await ref.read(authControllerProvider.notifier).logout();
                },
          icon: const Icon(Icons.logout, color: Colors.red),
          label: const Text('Keluar dari Semua Layanan', style: TextStyle(color: Colors.red)),
        ),
      ],
    );
  }
}
