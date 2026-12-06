import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../network/connectivity_service.dart';
import '../sync/sync_engine.dart';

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
