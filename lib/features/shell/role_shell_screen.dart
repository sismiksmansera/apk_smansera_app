import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/sync/sync_engine.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/modern_widgets.dart';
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

  static const _navItems = <_NavDest>[
    _NavDest(
      label: 'Beranda',
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      accent: AppTheme.primary,
    ),
    _NavDest(
      label: 'SISMIK',
      icon: Icons.school_outlined,
      activeIcon: Icons.school_rounded,
      accent: AppTheme.emerald,
    ),
    _NavDest(
      label: 'Delta CBT',
      icon: Icons.quiz_outlined,
      activeIcon: Icons.quiz_rounded,
      accent: AppTheme.indigo,
    ),
    _NavDest(
      label: 'Pustaka',
      icon: Icons.menu_book_outlined,
      activeIcon: Icons.menu_book_rounded,
      accent: AppTheme.secondary,
    ),
    _NavDest(
      label: 'Akun',
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      accent: AppTheme.primaryDark,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final user = auth.user!;
    final isTeacher = user.role.isTeacherGroup;
    final isWide = MediaQuery.sizeOf(context).width >= 780;

    ref.watch(syncEngineProvider);

    final titles = [
      'Smansera App',
      isTeacher ? 'SISMIK Guru' : 'SISMIK Siswa',
      'Delta CBT',
      'Pustaka Digital',
      'Akun & Sync',
    ];

    final subtitles = [
      'SMAN 1 Seputih Raman',
      isTeacher ? 'Administrasi & KBM Guru' : 'Akademik & Aktivitas Siswa',
      'Asesmen & Bank Soal',
      'OPAC, E-Book & Literasi',
      'Status SSO & Sinkronisasi',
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

    final contentStack = ResponsiveBodyFrame(
      child: IndexedStack(
        index: _tabIndex,
        children: pages,
      ),
    );

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 56,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: AppTheme.heroGradient,
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.22),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Icons.school_rounded,
                size: 18,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    titles[_tabIndex],
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: AppTheme.ink,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    subtitles[_tabIndex],
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.muted,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: const [SyncStatusChip()],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: AppTheme.cardBorder.withValues(alpha: 0.7),
          ),
        ),
      ),
      body: isWide
          ? Row(
              children: [
                _WideSideRail(
                  selectedIndex: _tabIndex,
                  items: _navItems,
                  onSelect: (i) => setState(() => _tabIndex = i),
                ),
                Expanded(child: contentStack),
              ],
            )
          : contentStack,
      bottomNavigationBar: isWide
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: AppTheme.cardBorder.withValues(alpha: 0.9),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.ink.withValues(alpha: 0.08),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: List.generate(_navItems.length, (i) {
                      final item = _navItems[i];
                      final selected = _tabIndex == i;
                      return Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => _tabIndex = i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 210),
                            curve: Curves.easeOutCubic,
                            padding: const EdgeInsets.symmetric(
                              vertical: 6,
                              horizontal: 4,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? item.accent.withValues(alpha: 0.11)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  selected ? item.activeIcon : item.icon,
                                  size: 20,
                                  color: selected
                                      ? item.accent
                                      : const Color(0xFF94A3B8),
                                ),
                                const SizedBox(height: 2.5),
                                Text(
                                  item.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 9.8,
                                    fontWeight: selected
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                    color: selected
                                        ? item.accent
                                        : AppTheme.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ),
    );
  }
}

class _WideSideRail extends StatelessWidget {
  const _WideSideRail({
    required this.selectedIndex,
    required this.items,
    required this.onSelect,
  });

  final int selectedIndex;
  final List<_NavDest> items;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 205,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: AppTheme.cardBorder)),
      ),
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: List.generate(items.length, (i) {
          final item = items[i];
          final selected = selectedIndex == i;
          return Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => onSelect(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? item.accent.withValues(alpha: 0.1)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected
                        ? item.accent.withValues(alpha: 0.25)
                        : Colors.transparent,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      selected ? item.activeIcon : item.icon,
                      size: 18,
                      color: selected ? item.accent : AppTheme.muted,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      item.label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? item.accent : AppTheme.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _NavDest {
  const _NavDest({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.accent,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final Color accent;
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
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
      children: [
        HeroAuroraCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.4),
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  user.nama.isNotEmpty ? user.nama[0].toUpperCase() : 'U',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.nama,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${user.role.label} • ${user.identityNumber}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const ServiceStatusCard(),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.cardBorder),
            boxShadow: AppTheme.softShadow(),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.sync_rounded,
                      color: AppTheme.primary,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 9),
                  const Expanded(
                    child: Text(
                      'Mesin Offline-First Sync',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: pendingCount > 0
                          ? const Color(0xFFFEF3C7)
                          : const Color(0xFFD1FAE5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      pendingCount > 0
                          ? '$pendingCount tertunda'
                          : 'Tersinkron',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: pendingCount > 0
                            ? const Color(0xFFB45309)
                            : const Color(0xFF059669),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Antrean lokal tertunda: $pendingCount item',
                style: const TextStyle(fontSize: 11.5, color: AppTheme.muted),
              ),
              if (syncState.lastSyncedAt != null) ...[
                const SizedBox(height: 3),
                Text(
                  'Sinkron terakhir: ${syncState.lastSyncedAt}',
                  style: const TextStyle(fontSize: 10.5, color: AppTheme.muted),
                ),
              ],
              if (syncState.lastError != null) ...[
                const SizedBox(height: 6),
                Text(
                  'Error terakhir: ${syncState.lastError}',
                  style: const TextStyle(
                    color: Color(0xFFDC2626),
                    fontSize: 11,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: syncState.isSyncing
                      ? null
                      : () => ref.read(syncEngineProvider.notifier).syncNow(),
                  icon: const Icon(Icons.sync_rounded, size: 17),
                  label: Text(
                    syncState.isSyncing
                        ? 'Menyinkronkan...'
                        : 'Sinkronkan Sekarang',
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: auth.isLoading
              ? null
              : () async {
                  await ref.read(appDatabaseProvider).clearAllUserData();
                  await ref.read(authControllerProvider.notifier).logout();
                },
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 12),
            backgroundColor: const Color(0xFFFEF2F2),
            side: const BorderSide(color: Color(0xFFFECACA)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(
            Icons.logout_rounded,
            size: 17,
            color: Color(0xFFDC2626),
          ),
          label: const Text(
            'Keluar dari Semua Layanan',
            style: TextStyle(
              color: Color(0xFFDC2626),
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
        ),
      ],
    );
  }
}
