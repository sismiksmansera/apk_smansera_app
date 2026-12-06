import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../network/connectivity_service.dart';
import '../sync/sync_engine.dart';

class SyncStatusChip extends ConsumerWidget {
  const SyncStatusChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onlineAsync = ref.watch(isOnlineProvider);
    final pendingAsync = ref.watch(pendingSyncCountProvider);
    final syncState = ref.watch(syncEngineProvider);

    final isOnline = onlineAsync.valueOrNull ?? true;
    final pending = pendingAsync.valueOrNull ?? 0;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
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
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isOnline
                ? (pending > 0 ? Colors.amber.shade50 : Colors.green.shade50)
                : Colors.red.shade50,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isOnline
                  ? (pending > 0 ? Colors.amber.shade300 : Colors.green.shade300)
                  : Colors.red.shade300,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (syncState.isSyncing)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(
                  isOnline ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
                  size: 16,
                  color: isOnline
                      ? (pending > 0 ? Colors.amber.shade800 : Colors.green.shade800)
                      : Colors.red.shade800,
                ),
              const SizedBox(width: 6),
              Text(
                isOnline
                    ? (pending > 0 ? 'Antrean: $pending' : 'Online')
                    : (pending > 0 ? 'Offline ($pending)' : 'Offline'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isOnline
                      ? (pending > 0 ? Colors.amber.shade900 : Colors.green.shade900)
                      : Colors.red.shade900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
