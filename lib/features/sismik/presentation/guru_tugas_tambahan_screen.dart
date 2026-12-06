import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/modern_widgets.dart';
import 'sismik_json_detail_screen.dart';

class GuruTugasTambahanScreen extends ConsumerWidget {
  const GuruTugasTambahanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(title: 'Tugas Tambahan Guru', gradient: AppTheme.sismikGradient),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const ModernSectionHeader(
            title: 'Akses Tugas Tambahan',
            subtitle: 'Wali kelas, guru wali, pembina ekskul, piket & prestasi',
          ),
          const SizedBox(height: 12),
          ModernMenuCard(
            title: 'Ringkasan Tugas Tambahan',
            subtitle: 'Daftar rombel wali, ekskul & koordinator',
            icon: Icons.work_outline_rounded,
            color: const Color(0xFF0F4C81),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const SismikSectionScreen(
                  title: 'Ringkasan Tugas Tambahan',
                  endpoint: '/guru/tugas-tambahan',
                  cacheKey: 'sismik:guru:tugas_tambahan',
                ),
              ),
            ),
          ),
          ModernMenuCard(
            title: 'Catatan Piket Guru',
            subtitle: 'Lihat & catat kejadian piket harian',
            icon: Icons.edit_note_rounded,
            color: const Color(0xFFD97706),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const SismikSectionScreen(
                  title: 'Catatan Piket',
                  endpoint: '/guru/tugas-tambahan/catatan-piket',
                  cacheKey: 'sismik:guru:catatan_piket',
                ),
              ),
            ),
          ),
          ModernMenuCard(
            title: 'Daftar Prestasi Siswa',
            subtitle: 'Rekap prestasi binaan guru',
            icon: Icons.emoji_events_rounded,
            color: const Color(0xFF0D9488),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const SismikSectionScreen(
                  title: 'Prestasi Binaan',
                  endpoint: '/guru/tugas-tambahan/prestasi',
                  cacheKey: 'sismik:guru:prestasi',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
