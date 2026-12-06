import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets/modern_widgets.dart';
import '../auth/presentation/auth_controller.dart';
import 'presentation/delta_section_screen.dart';
import 'presentation/student_sessions_screen.dart';
import 'presentation/teacher_omr_scan_screen.dart';

class DeltaHubScreen extends ConsumerWidget {
  const DeltaHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final isTeacher = auth.user?.role.isTeacherGroup ?? false;

    final modules = isTeacher
        ? <_DeltaModule>[
            _DeltaModule(
              title: 'Bank Soal & Katalog',
              subtitle: 'Daftar bank soal, topik & analisis butir',
              icon: Icons.library_books_rounded,
              color: const Color(0xFF3730A3),
              builder: (_) => const DeltaSectionScreen(
                title: 'Bank Soal Guru',
                endpoint: '/teacher/bank-soal',
                cacheKey: 'delta:teacher:bank_soal',
              ),
            ),
            _DeltaModule(
              title: 'Sesi Ujian & Monitor Live',
              subtitle: 'Pantau peserta, kunci/buka, kirim ke SISMIK',
              icon: Icons.monitor_heart_rounded,
              color: const Color(0xFF0F4C81),
              builder: (_) => const DeltaSectionScreen(
                title: 'Sesi Ujian Guru',
                endpoint: '/teacher/sessions',
                cacheKey: 'delta:teacher:sessions',
              ),
            ),
            _DeltaModule(
              title: 'Quiz Interaktif',
              subtitle: 'Kelola sesi quiz kelas',
              icon: Icons.bolt_rounded,
              color: const Color(0xFFD97706),
              builder: (_) => const DeltaSectionScreen(
                title: 'Quiz Interaktif',
                endpoint: '/teacher/quiz',
                cacheKey: 'delta:teacher:quiz',
              ),
            ),
            _DeltaModule(
              title: 'OMR / Scan LJK Kamera',
              subtitle: 'Koreksi LJK langsung dari kamera HP',
              icon: Icons.document_scanner_rounded,
              color: const Color(0xFF0D9488),
              builder: (_) => const TeacherOmrScanScreen(),
            ),
          ]
        : <_DeltaModule>[
            _DeltaModule(
              title: 'Sesi Ujian Resmi',
              subtitle: 'Prefetch soal + FLAG_SECURE + batch sync',
              icon: Icons.assignment_turned_in_rounded,
              color: const Color(0xFF3730A3),
              builder: (_) => const StudentSessionsScreen(),
            ),
            _DeltaModule(
              title: 'Latihan Harian',
              subtitle: 'Latihan mandiri + klaim poin',
              icon: Icons.fitness_center_rounded,
              color: const Color(0xFF0D9488),
              builder: (_) => const DeltaSectionScreen(
                title: 'Latihan Harian',
                endpoint: '/auth/guest/latihan/harian',
                cacheKey: 'delta:latihan:harian',
              ),
            ),
            _DeltaModule(
              title: 'Latihan TKA, SNBT & CPNS',
              subtitle: 'Paket latihan terarah',
              icon: Icons.trending_up_rounded,
              color: const Color(0xFF0F4C81),
              builder: (_) => const DeltaSectionScreen(
                title: 'Latihan TKA',
                endpoint: '/auth/guest/latihan/tka',
                cacheKey: 'delta:latihan:tka',
              ),
            ),
            _DeltaModule(
              title: 'Modul Pembelajaran',
              subtitle: 'Baca modul terstruktur',
              icon: Icons.auto_stories_rounded,
              color: const Color(0xFFD97706),
              builder: (_) => const DeltaSectionScreen(
                title: 'Modul Pembelajaran',
                endpoint: '/student/modul',
                cacheKey: 'delta:student:modul',
              ),
            ),
            _DeltaModule(
              title: 'Asesmen AKB',
              subtitle: 'Sesi waktu & rekap AKB siswa',
              icon: Icons.computer_rounded,
              color: const Color(0xFF3730A3),
              builder: (_) => const DeltaSectionScreen(
                title: 'Asesmen AKB',
                endpoint: '/student/akb/sesi-waktu',
                cacheKey: 'delta:student:akb',
              ),
            ),
          ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: Icon(
              auth.deltaConnected ? Icons.verified_user_rounded : Icons.warning_amber_rounded,
              color: auth.deltaConnected ? const Color(0xFF0D9488) : Colors.orange,
            ),
            title: Text(
              auth.deltaConnected ? 'Terhubung ke Delta CBT' : 'Delta CBT Belum Terhubung',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text('Offset waktu server: ${auth.deltaTimeOffsetMs} ms'),
          ),
        ),
        const SizedBox(height: 16),
        ModernSectionHeader(
          title: isTeacher ? 'Menu Delta CBT Guru' : 'Menu Delta CBT Siswa',
          subtitle: 'Ujian, latihan & koreksi LJK terintegrasi',
        ),
        const SizedBox(height: 10),
        ...modules.map(
          (item) => ModernMenuCard(
            title: item.title,
            subtitle: item.subtitle,
            icon: item.icon,
            color: item.color,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: item.builder),
            ),
          ),
        ),
      ],
    );
  }
}

class _DeltaModule {
  const _DeltaModule({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.builder,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final WidgetBuilder builder;
}
