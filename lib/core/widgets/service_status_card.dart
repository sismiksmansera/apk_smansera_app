import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../theme/app_theme.dart';

class ServiceStatusCard extends ConsumerWidget {
  const ServiceStatusCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final allConnected =
        auth.sismikConnected && auth.deltaConnected && auth.pustakaConnected;

    return Container(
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
                  Icons.hub_rounded,
                  size: 16,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(width: 9),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ekosistem SSO Terpadu',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: AppTheme.ink,
                      ),
                    ),
                    Text(
                      '1× autentikasi untuk 3 layanan sekolah',
                      style: TextStyle(fontSize: 10.5, color: AppTheme.muted),
                    ),
                  ],
                ),
              ),
              if (!allConnected)
                FilledButton.tonalIcon(
                  onPressed: () => ref
                      .read(authControllerProvider.notifier)
                      .refreshSsoBridges(),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 14),
                  label: const Text('Hubungkan', style: TextStyle(fontSize: 11)),
                ),
            ],
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: _ServiceNodeTile(
                  label: 'SISMIK',
                  icon: Icons.school_rounded,
                  connected: auth.sismikConnected,
                  accent: const Color(0xFF059669),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ServiceNodeTile(
                  label: 'Delta CBT',
                  icon: Icons.quiz_rounded,
                  connected: auth.deltaConnected,
                  accent: const Color(0xFF4338CA),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ServiceNodeTile(
                  label: 'Pustaka',
                  icon: Icons.menu_book_rounded,
                  connected: auth.pustakaConnected,
                  accent: const Color(0xFF0D9488),
                ),
              ),
            ],
          ),
          if (auth.isPustakaStaff) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.indigo.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.verified_rounded, size: 13, color: AppTheme.indigo),
                  SizedBox(width: 5),
                  Text(
                    'Akses Staf Perpustakaan Aktif',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.indigo,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ServiceNodeTile extends StatelessWidget {
  const _ServiceNodeTile({
    required this.label,
    required this.icon,
    required this.connected,
    required this.accent,
  });

  final String label;
  final IconData icon;
  final bool connected;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final bg = connected
        ? accent.withValues(alpha: 0.07)
        : const Color(0xFFFFF7ED);
    final border = connected
        ? accent.withValues(alpha: 0.24)
        : const Color(0xFFFED7AA);
    final statusColor = connected ? accent : const Color(0xFFD97706);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 13.5, color: statusColor),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                connected ? 'Aktif' : 'Terputus',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: statusColor.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
