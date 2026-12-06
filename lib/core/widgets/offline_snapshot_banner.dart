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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.cloud_off_rounded,
              size: 15,
              color: Color(0xFFB45309),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              'Mode Offline — Data cache terakhir $formatted',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF92400E),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
