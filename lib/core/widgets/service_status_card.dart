import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/auth/presentation/auth_controller.dart';

class ServiceStatusCard extends ConsumerWidget {
  const ServiceStatusCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final allConnected =
        auth.sismikConnected && auth.deltaConnected && auth.pustakaConnected;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.hub_outlined, size: 20),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Status Koneksi SSO Terpadu',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                ),
                if (!allConnected)
                  TextButton.icon(
                    onPressed: () =>
                        ref.read(authControllerProvider.notifier).refreshSsoBridges(),
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Hubungkan'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ServiceBadge(label: 'SISMIK', connected: auth.sismikConnected),
                _ServiceBadge(label: 'Delta CBT', connected: auth.deltaConnected),
                _ServiceBadge(label: 'Pustaka', connected: auth.pustakaConnected),
                if (auth.isPustakaStaff)
                  const Chip(
                    label: Text('Staf Pustaka', style: TextStyle(fontSize: 12)),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceBadge extends StatelessWidget {
  const _ServiceBadge({required this.label, required this.connected});

  final String label;
  final bool connected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: connected ? Colors.teal.shade50 : Colors.orange.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: connected ? Colors.teal.shade200 : Colors.orange.shade200,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            connected ? Icons.check_circle : Icons.sync_problem,
            size: 14,
            color: connected ? Colors.teal.shade700 : Colors.orange.shade800,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: connected ? Colors.teal.shade900 : Colors.orange.shade900,
            ),
          ),
        ],
      ),
    );
  }
}
