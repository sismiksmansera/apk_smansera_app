import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';

/// Kartu KPI ringkas untuk 1 baris statistik (Laki-laki, Perempuan, Total).
class TugasKpiStrip extends StatelessWidget {
  const TugasKpiStrip({
    super.key,
    required this.items,
  });

  final List<({String label, String value, IconData icon, Color color})> items;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: items[i].color.withValues(alpha: 0.2),
                ),
                boxShadow: AppTheme.softShadow(items[i].color),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: items[i].color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(items[i].icon, size: 17, color: items[i].color),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    items[i].value,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.ink,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    items[i].label,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.muted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Search field modern untuk daftar siswa atau item tugas tambahan.
class TugasSearchField extends StatelessWidget {
  const TugasSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: AppTheme.softShadow(),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: const TextStyle(fontSize: 13, color: AppTheme.muted),
          prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.muted),
          suffixIcon: controller.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        ),
      ),
    );
  }
}

/// Modal konfirmasi terpusat untuk aksi hapus/reset.
Future<bool> showTugasConfirmModal({
  required BuildContext context,
  required String title,
  required String message,
  String confirmLabel = 'Hapus',
  Color confirmColor = const Color(0xFFDC2626),
  IconData icon = Icons.warning_amber_rounded,
}) async {
  final res = await showAuroraCenterModal<bool>(
    context: context,
    maxWidth: 400,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: confirmColor.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: confirmColor, size: 28),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppTheme.ink,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: const TextStyle(
              fontSize: 13,
              color: AppTheme.muted,
              height: 1.4,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: confirmColor,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(confirmLabel),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  return res == true;
}

void showTugasSnack(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor:
          isError ? const Color(0xFFDC2626) : const Color(0xFF059669),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}

Color jenjangColor(String jenjang) {
  switch (jenjang) {
    case 'Sekolah':
      return const Color(0xFF3B82F6);
    case 'Kecamatan':
      return const Color(0xFF10B981);
    case 'Kabupaten':
      return const Color(0xFF8B5CF6);
    case 'Provinsi':
      return const Color(0xFFF59E0B);
    case 'Nasional':
      return const Color(0xFFEF4444);
    case 'Internasional':
      return const Color(0xFFEC4899);
    default:
      return const Color(0xFF6B7280);
  }
}

Color piketStatusColor(String status) {
  switch (status) {
    case 'Hadir Tepat Waktu':
      return const Color(0xFF059669);
    case 'Hadir Terlambat':
      return const Color(0xFF7C3AED);
    case 'Izin':
      return const Color(0xFFD97706);
    case 'Tanpa Keterangan':
      return const Color(0xFFDC2626);
    default:
      return const Color(0xFF64748B);
  }
}
