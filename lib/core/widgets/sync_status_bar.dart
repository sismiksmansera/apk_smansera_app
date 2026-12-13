import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../network/connectivity_service.dart';
import '../sync/sync_engine.dart';
import '../sync/teacher_bootstrap_service.dart';
import '../theme/app_theme.dart';

class SyncStatusChip extends ConsumerWidget {
  const SyncStatusChip({super.key, this.frostedOnDark = false});

  final bool frostedOnDark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onlineAsync = ref.watch(isOnlineProvider);
    final pendingAsync = ref.watch(pendingSyncCountProvider);
    final syncState = ref.watch(syncEngineProvider);

    final isOnline = onlineAsync.valueOrNull ?? true;
    final pending = pendingAsync.valueOrNull ?? 0;

    final Color bgColor;
    final Color borderColor;
    final Color dotColor;
    final Color textColor;

    if (frostedOnDark) {
      bgColor = Colors.white.withValues(alpha: 0.16);
      borderColor = Colors.white.withValues(alpha: 0.28);
      dotColor = !isOnline
          ? const Color(0xFFFCA5A5)
          : (pending > 0 ? const Color(0xFFFCD34D) : const Color(0xFF6EE7B7));
      textColor = Colors.white;
    } else if (!isOnline) {
      bgColor = const Color(0xFFFEF2F2);
      borderColor = const Color(0xFFFECACA);
      dotColor = const Color(0xFFEF4444);
      textColor = const Color(0xFF991B1B);
    } else if (pending > 0) {
      bgColor = const Color(0xFFFFFBEB);
      borderColor = const Color(0xFFFDE68A);
      dotColor = const Color(0xFFF59E0B);
      textColor = const Color(0xFF92400E);
    } else {
      bgColor = const Color(0xFFECFDF5);
      borderColor = const Color(0xFFA7F3D0);
      dotColor = const Color(0xFF10B981);
      textColor = const Color(0xFF065F46);
    }

    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () async {
          final count = await ref.read(syncEngineProvider.notifier).syncNow();
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  isOnline
                      ? (count > 0
                          ? '$count data berhasil disinkronkan.'
                          : 'Semua data sudah sinkron.')
                      : 'Sedang offline. Antrean akan otomatis tersinkron saat online.',
                ),
              ),
            );
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (syncState.isSyncing)
                SizedBox(
                  width: 11,
                  height: 11,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: dotColor,
                  ),
                )
              else
                Container(
                  width: 7.5,
                  height: 7.5,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: dotColor.withValues(alpha: 0.45),
                        blurRadius: 5,
                      ),
                    ],
                  ),
                ),
              const SizedBox(width: 6),
              Text(
                isOnline
                    ? (pending > 0 ? 'Sync $pending' : 'Online')
                    : (pending > 0 ? 'Offline ($pending)' : 'Offline'),
                style: TextStyle(
                  fontSize: 10.8,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Banner animasi proses sinkronisasi (tarik data awal guru & kirim antrean offline).
class SyncProgressBanner extends ConsumerWidget {
  const SyncProgressBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncState = ref.watch(syncEngineProvider);
    final bootstrap = ref.watch(teacherBootstrapProvider);

    Widget? child;
    if (syncState.isSyncing) {
      final total = syncState.totalToSync > 0 ? syncState.totalToSync : 1;
      final done = syncState.syncedInCurrentRun;
      final progress = (done / total).clamp(0.0, 1.0);
      child = Container(
        key: const ValueKey('syncing_outbox'),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 9, 14, 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0F4C81), Color(0xFF0D9488)],
          ),
          boxShadow: AppTheme.softShadow(AppTheme.primary),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    '${syncState.currentLabel ?? 'Mengirim data offline'} ($done/$total)',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progress > 0 ? progress : null,
                minHeight: 3.5,
                backgroundColor: Colors.white.withValues(alpha: 0.25),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  Color(0xFF99F6E4),
                ),
              ),
            ),
          ],
        ),
      );
    } else if (syncState.justCompletedCount > 0) {
      child = Container(
        key: const ValueKey('sync_done'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        color: AppTheme.emerald,
        child: Row(
          children: [
            const Icon(
              Icons.cloud_done_rounded,
              size: 16,
              color: Colors.white,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${syncState.justCompletedCount} data offline berhasil dikirim ke server.',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    } else if (bootstrap.isDownloading) {
      child = Container(
        key: const ValueKey('sync_bootstrap'),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 9),
        color: const Color(0xFF0E2A4D),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFF5EEAD4),
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Menyiapkan jadwal & data siswa untuk mode offline...',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11.2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                minHeight: 2.5,
                backgroundColor: Colors.white.withValues(alpha: 0.2),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  Color(0xFF5EEAD4),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}
