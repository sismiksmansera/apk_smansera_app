import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class OfflineSnapshotBanner extends StatelessWidget {
  const OfflineSnapshotBanner({
    super.key,
    required this.fromCache,
    this.cachedAt,
  });

  final bool fromCache;
  final DateTime? cachedAt;

  @override
  Widget build(BuildContext context) {
    if (!fromCache) return const SizedBox.shrink();

    final formatted = cachedAt != null
        ? DateFormat('dd MMM yyyy HH:mm').format(cachedAt!)
        : '-';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.shade300),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off, size: 18, color: Colors.amber.shade900),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Mode Offline — Data terakhir pada $formatted',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.amber.shade900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
