import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/modern_widgets.dart';
import '../auth/presentation/auth_controller.dart';
import 'presentation/delta_bank_soal_screen.dart';
import 'presentation/delta_section_screen.dart';
import 'presentation/delta_teacher_sessions_screen.dart';
import 'presentation/student_akb_screen.dart';
import 'presentation/student_latihan_harian_screen.dart';
import 'presentation/student_periodic_results_screen.dart';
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
              subtitle: 'Kategori, butir soal, pembahasan, import & metadata',
              badge: 'Bank',
              icon: Icons.library_books_rounded,
              color: const Color(0xFF4338CA),
              builder: (_) => const DeltaBankSoalScreen(),
            ),
            _DeltaModule(
              title: 'Sesi Ujian & Setting',
              subtitle: 'Buat, edit, filter, aktifkan & bagikan sesi ujian',
              badge: 'Sesi',
              icon: Icons.monitor_heart_rounded,
              color: AppTheme.primary,
              builder: (_) => const DeltaTeacherSessionsScreen(),
            ),
            _DeltaModule(
              title: 'Quiz Interaktif',
              subtitle: 'Kelola sesi quiz kelas secara cepat',
              badge: 'Quiz',
              icon: Icons.bolt_rounded,
              color: AppTheme.accentAmber,
              builder: (_) => const DeltaSectionScreen(
                title: 'Quiz Interaktif',
                endpoint: '/teacher/quiz',
                cacheKey: 'delta:teacher:quiz',
              ),
            ),
            _DeltaModule(
              title: 'OMR / Scan LJK',
              subtitle: 'Koreksi LJK via kamera smartphone',
              badge: 'Kamera',
              icon: Icons.document_scanner_rounded,
              color: AppTheme.secondary,
              builder: (_) => const TeacherOmrScanScreen(),
            ),
          ]
        : <_DeltaModule>[
            _DeltaModule(
              title: 'Sesi Ujian Resmi',
              subtitle: 'Prefetch soal + FLAG_SECURE + sync',
              badge: 'Ujian',
              icon: Icons.assignment_turned_in_rounded,
              color: const Color(0xFF4338CA),
              builder: (_) => const StudentSessionsScreen(),
            ),
            _DeltaModule(
              title: 'Latihan Harian',
              subtitle: 'Modul, latihan mandiri, pembahasan & klaim soal',
              badge: 'Harian',
              icon: Icons.fitness_center_rounded,
              color: AppTheme.secondary,
              builder: (_) => const StudentLatihanHarianScreen(),
            ),
            _DeltaModule(
              title: 'TKA, SNBT & CPNS',
              subtitle: 'Paket latihan terarah & pembahasan',
              badge: 'Tryout',
              icon: Icons.trending_up_rounded,
              color: AppTheme.primary,
              builder: (_) => const DeltaSectionScreen(
                title: 'Latihan TKA',
                endpoint: '/auth/guest/latihan/tka',
                cacheKey: 'delta:latihan:tka',
              ),
            ),
            _DeltaModule(
              title: 'Modul Belajar',
              subtitle: 'Baca modul terstruktur per bab',
              badge: 'Modul',
              icon: Icons.auto_stories_rounded,
              color: AppTheme.accentAmber,
              builder: (_) => const DeltaSectionScreen(
                title: 'Modul Pembelajaran',
                endpoint: '/student/modul',
                cacheKey: 'delta:student:modul',
              ),
            ),
            _DeltaModule(
              title: 'Hasil AKB',
              subtitle: 'Rekap hasil, pembahasan & sesi AKB siswa',
              badge: 'AKB',
              icon: Icons.computer_rounded,
              color: const Color(0xFF4338CA),
              builder: (_) => const StudentAkbScreen(),
            ),
            _DeltaModule(
              title: 'Hasil Asesmen Periodik',
              subtitle: 'Rekap hasil ujian tiap kegiatan ujian',
              badge: 'Periodik',
              icon: Icons.assessment_rounded,
              color: const Color(0xFF0F766E),
              builder: (_) => const StudentPeriodicResultsScreen(),
            ),
          ];

    final topBento = modules.take(4).toList();
    final extraModules = modules.skip(4).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
      children: [
        HeroAuroraCard(
          gradient: AppTheme.deltaGradient,
          shadowColor: AppTheme.indigo,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.28),
                  ),
                ),
                child: const Icon(
                  Icons.quiz_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: (auth.deltaConnected
                                    ? const Color(0xFF34D399)
                                    : const Color(0xFFFBBF24))
                                .withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                auth.deltaConnected
                                    ? Icons.check_circle_rounded
                                    : Icons.sync_problem_rounded,
                                size: 11,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                auth.deltaConnected
                                    ? 'Terhubung SSO'
                                    : 'Belum Terhubung',
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Offset ${auth.deltaTimeOffsetMs} ms',
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      isTeacher ? 'DELTA Guru' : 'DELTA Siswa',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Ujian terenkripsi, koreksi LJK OMR & sinkron nilai otomatis',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        ModernSectionHeader(
          title: isTeacher ? 'Menu DELTA Guru' : 'Menu DELTA Siswa',
          subtitle: 'Pilih modul ujian, bank soal, latihan, atau koreksi OMR',
          accentColor: AppTheme.indigo,
        ),
        const SizedBox(height: 9),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 9,
          crossAxisSpacing: 9,
          childAspectRatio: 1.38,
          children: topBento
              .map(
                (item) => BentoActionCard(
                  icon: item.icon,
                  title: item.title,
                  subtitle: item.subtitle,
                  badge: item.badge,
                  color: item.color,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: item.builder),
                  ),
                ),
              )
              .toList(),
        ),
        if (extraModules.isNotEmpty) ...[
          const SizedBox(height: 12),
          ...extraModules.map(
            (item) => ModernMenuCard(
              title: item.title,
              subtitle: item.subtitle,
              badge: item.badge,
              icon: item.icon,
              color: item.color,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: item.builder),
              ),
            ),
          ),
        ],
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
    this.badge,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final WidgetBuilder builder;
  final String? badge;
}
