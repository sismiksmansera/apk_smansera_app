import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/modern_widgets.dart';
import '../auth/domain/auth_state.dart';
import '../auth/presentation/auth_controller.dart';
import 'presentation/guru_bk_akademik_screens.dart';
import 'presentation/guru_bk_bimbingan_screens.dart';
import 'presentation/guru_cptp_rpp_screen.dart';
import 'presentation/guru_hasil_asesmen_screen.dart';
import 'presentation/guru_penilaian_screen.dart';
import 'presentation/guru_poin_screen.dart';
import 'presentation/guru_presensi_screen.dart';
import 'presentation/guru_raport_screen.dart';
import 'presentation/guru_rekap_sholat_screen.dart';
import 'presentation/guru_tugas_tambahan_screen.dart';
import 'presentation/petugas_sholat_scan_screen.dart';
import 'presentation/siswa_aktivitas_screen.dart';
import 'presentation/siswa_formulir_screen.dart';
import 'presentation/siswa_jadwal_screen.dart';
import 'presentation/siswa_kalender_screen.dart';
import 'presentation/siswa_nilai_screen.dart';
import 'presentation/siswa_pengaduan_screen.dart';
import 'presentation/siswa_presensi_screen.dart';
import 'presentation/siswa_sholat_qr_screen.dart';
import 'presentation/siswa_sholat_rekap_screen.dart';
import 'presentation/siswa_tka_screen.dart';

class SismikHubScreen extends ConsumerWidget {
  const SismikHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final user = auth.user;
    final periodik = auth.periodik;
    final isGuruBk = user?.role == UserRole.guruBk;
    final isTeacher = user?.role.isTeacherGroup ?? false;

    final isMuslimSiswa = (user?.isMuslim ?? false) && (user?.sholatFiturAktif ?? true);
    final isPetugasSiswa = user?.isPetugasSholat == true;

    final primaryBento = isGuruBk
        ? <_SismikModule>[
            _SismikModule(
              title: 'Siswa Bimbingan',
              subtitle: 'Daftar siswa asuh & foto profil',
              badge: 'BK',
              icon: Icons.groups_rounded,
              color: const Color(0xFF0D9488),
              builder: (_) => const BkSiswaBimbinganScreen(),
            ),
            _SismikModule(
              title: 'Catatan Bimbingan',
              subtitle: 'Kelola konseling & status',
              badge: 'Konseling',
              icon: Icons.note_alt_rounded,
              color: const Color(0xFF059669),
              builder: (_) => const BkCatatanBimbinganScreen(),
            ),
            _SismikModule(
              title: 'Panggilan Ortu',
              subtitle: 'Jadwal & surat pemanggilan',
              badge: 'Ortu',
              icon: Icons.mark_email_unread_rounded,
              color: AppTheme.primary,
              builder: (_) => const BkPanggilanOrtuScreen(),
            ),
            _SismikModule(
              title: 'Pelanggaran Siswa',
              subtitle: 'Catat & pantau pelanggaran',
              badge: 'Disiplin',
              icon: Icons.report_problem_rounded,
              color: const Color(0xFFDC2626),
              builder: (_) => const BkPelanggaranScreen(),
            ),
          ]
        : isTeacher
        ? <_SismikModule>[
            _SismikModule(
              title: 'Presensi Siswa',
              subtitle: 'Rekap & catat hadir per JP',
              badge: 'KBM',
              icon: Icons.how_to_reg_rounded,
              color: const Color(0xFF0D9488),
              builder: (_) => const GuruPresensiScreen(),
            ),
            _SismikModule(
              title: 'Penilaian Proses',
              subtitle: 'Daftar nilai & kelola sesi',
              badge: 'Nilai',
              icon: Icons.grading_rounded,
              color: const Color(0xFF059669),
              builder: (_) => const GuruPenilaianScreen(),
            ),
            _SismikModule(
              title: 'Nilai Raport',
              subtitle: 'Hitung & finalisasi raport',
              badge: 'Raport',
              icon: Icons.fact_check_rounded,
              color: AppTheme.primary,
              builder: (_) => const GuruRaportScreen(),
            ),
            _SismikModule(
              title: 'Jadwal Mengajar',
              subtitle: 'Jadwal KBM Senin – Sabtu',
              badge: 'Jadwal',
              icon: Icons.schedule_rounded,
              color: AppTheme.indigo,
              builder: (_) => const JadwalPelajaranScreen(isTeacher: true),
            ),
          ]
        : <_SismikModule>[
            if (isMuslimSiswa)
              _SismikModule(
                title: 'QR Sholat',
                subtitle: user?.isPutri == true
                    ? 'Duha, Dzuhur & Halangan'
                    : 'Duha, Dzuhur & Jum\'at',
                badge: 'QR',
                icon: Icons.qr_code_2_rounded,
                color: const Color(0xFF0D9488),
                builder: (_) => const SiswaSholatQrScreen(),
              ),
            _SismikModule(
              title: 'Jadwal KBM',
              subtitle: 'Jadwal aktif sesuai tanggal',
              badge: 'Jadwal',
              icon: Icons.schedule_rounded,
              color: AppTheme.indigo,
              builder: (_) => const JadwalPelajaranScreen(isTeacher: false),
            ),
            _SismikModule(
              title: 'Presensi KBM',
              subtitle: 'Rekap hadir, izin & alfa',
              badge: 'Rekap',
              icon: Icons.how_to_reg_rounded,
              color: const Color(0xFF059669),
              builder: (_) => const SiswaPresensiScreen(),
            ),
            _SismikModule(
              title: 'Nilai Akademik',
              subtitle: 'Proses, praktik, AKB & asesmen',
              badge: 'Nilai',
              icon: Icons.school_rounded,
              color: AppTheme.primary,
              builder: (_) => const SiswaNilaiScreen(),
            ),
            if (!isMuslimSiswa)
              _SismikModule(
                title: 'Formulir Dinamis',
                subtitle: 'Kuesioner & formulir aktif',
                badge: 'Form',
                icon: Icons.assignment_rounded,
                color: AppTheme.secondary,
                builder: (_) => const SiswaFormulirListScreen(),
              ),
          ];

    final secondaryList = isGuruBk
        ? <_SismikModule>[
            _SismikModule(
              title: 'Poin Indisipliner',
              subtitle: 'Input poin pelanggaran atau apresiasi siswa',
              badge: 'Offline',
              icon: Icons.gavel_rounded,
              color: AppTheme.accentAmber,
              builder: (_) => const GuruPoinScreen(),
            ),
            _SismikModule(
              title: 'Jurnal Harian & Manual',
              subtitle: 'Rekap aktivitas layanan BK & jurnal manual',
              icon: Icons.menu_book_rounded,
              color: AppTheme.primary,
              builder: (_) => const BkJurnalScreen(),
            ),
            _SismikModule(
              title: 'Potensi Kuliah & Validasi',
              subtitle: 'Pilihan PTN siswa, status eligible & validasi BK',
              badge: 'SNBP',
              icon: Icons.school_rounded,
              color: AppTheme.indigo,
              builder: (_) => const BkPotensiKuliahScreen(),
            ),
            _SismikModule(
              title: 'Rekap Pilihan TKA',
              subtitle: 'Statistik & daftar mapel TKA siswa',
              icon: Icons.quiz_rounded,
              color: const Color(0xFF0284C7),
              builder: (_) => const BkRekapTkaScreen(),
            ),
            _SismikModule(
              title: 'Rekap Nilai Raport',
              subtitle: 'Leger nilai raport siswa per angkatan & rombel',
              icon: Icons.bar_chart_rounded,
              color: AppTheme.emerald,
              builder: (_) => const BkRekapRaportScreen(),
            ),
            _SismikModule(
              title: 'Riwayat Akademik Siswa',
              subtitle: 'Profil lengkap, nilai, presensi & catatan BK',
              icon: Icons.history_edu_rounded,
              color: AppTheme.primaryDark,
              builder: (_) => const BkRiwayatAkademikScreen(),
            ),
            _SismikModule(
              title: 'Cek Presensi Siswa',
              subtitle: 'Monitoring kehadiran per rombel & tanggal',
              icon: Icons.fact_check_rounded,
              color: const Color(0xFF0D9488),
              builder: (_) => const BkCekPresensiScreen(),
            ),
            _SismikModule(
              title: 'Pengaduan Siswa',
              subtitle: 'Tindak lanjut laporan pengaduan siswa',
              icon: Icons.campaign_rounded,
              color: const Color(0xFFDC2626),
              builder: (_) => const BkPengaduanScreen(),
            ),
            _SismikModule(
              title: 'Tugas Tambahan BK',
              subtitle: 'Pembina ekskul, wali kelas, guru wali & lainnya',
              icon: Icons.work_outline_rounded,
              color: AppTheme.accentAmber,
              builder: (_) => const BkTugasTambahanScreen(),
            ),
            _SismikModule(
              title: 'Formulir BK',
              subtitle: 'Daftar formulir aktif untuk Guru BK',
              icon: Icons.assignment_rounded,
              color: AppTheme.secondary,
              builder: (_) => const BkFormulirScreen(),
            ),
            _SismikModule(
              title: 'Kalender Pendidikan',
              subtitle: 'Agenda sekolah & hari efektif KBM',
              icon: Icons.calendar_month_rounded,
              color: AppTheme.emerald,
              builder: (_) => const KalenderPendidikanScreen(isTeacher: true),
            ),
          ]
        : isTeacher
        ? <_SismikModule>[
            _SismikModule(
              title: 'Hasil Asesmen Sekolah',
              subtitle: 'Rekap nilai asesmen sekolah & input nilai manual',
              badge: 'Asesmen',
              icon: Icons.assignment_turned_in_rounded,
              color: AppTheme.indigo,
              builder: (_) => const GuruHasilAsesmenScreen(),
            ),
            _SismikModule(
              title: 'Scan QR Presensi Sholat',
              subtitle: 'Kamera QR petugas sholat harian',
              badge: 'Kamera',
              icon: Icons.qr_code_scanner_rounded,
              color: AppTheme.primary,
              builder: (_) => const PetugasSholatScanScreen(),
            ),
            _SismikModule(
              title: 'Poin Indisipliner',
              subtitle: 'Cari siswa & catat pelanggaran atau apresiasi',
              badge: 'Offline',
              icon: Icons.gavel_rounded,
              color: AppTheme.accentAmber,
              builder: (_) => const GuruPoinScreen(),
            ),
            _SismikModule(
              title: 'CP - TP & RPP',
              subtitle: 'Capaian, tujuan pembelajaran & modul ajar',
              icon: Icons.menu_book_rounded,
              color: AppTheme.primary,
              builder: (_) => const GuruCptpRppScreen(),
            ),
            _SismikModule(
              title: 'Tugas Tambahan & Piket',
              subtitle: 'Wali kelas, guru wali, piket & prestasi',
              icon: Icons.work_outline_rounded,
              color: AppTheme.accentAmber,
              builder: (_) => const GuruTugasTambahanScreen(),
            ),
            _SismikModule(
              title: 'Rekap Sholat Rombel',
              subtitle: 'Khusus wali kelas & guru PAI',
              icon: Icons.mosque_rounded,
              color: AppTheme.secondary,
              builder: (_) => const GuruRekapSholatScreen(),
            ),
            _SismikModule(
              title: 'Kalender Pendidikan',
              subtitle: 'Agenda sekolah & hari efektif KBM',
              icon: Icons.calendar_month_rounded,
              color: AppTheme.emerald,
              builder: (_) => const KalenderPendidikanScreen(isTeacher: true),
            ),
          ]
        : <_SismikModule>[
            if (isPetugasSiswa)
              _SismikModule(
                title: 'Scan QR Sholat (Petugas)',
                subtitle: 'Khusus siswa petugas scan presensi sholat',
                badge: 'Petugas',
                icon: Icons.qr_code_scanner_rounded,
                color: AppTheme.primary,
                builder: (_) => const PetugasSholatScanScreen(),
              ),
            if (isMuslimSiswa)
              _SismikModule(
                title: 'Rekap Presensi Sholat',
                subtitle: user?.isPutri == true
                    ? 'Riwayat Duha, Dzuhur & Halangan'
                    : 'Riwayat Duha, Dzuhur & Jum\'at',
                icon: Icons.mosque_rounded,
                color: AppTheme.secondary,
                builder: (_) => const SiswaSholatRekapScreen(),
              ),
            _SismikModule(
              title: 'TKA & Pemilihan PT',
              subtitle: 'Pilih 2 mapel TKA & cari kampus/prodi',
              badge: 'Karier',
              icon: Icons.account_balance_rounded,
              color: AppTheme.accentAmber,
              builder: (_) => const SiswaTkaScreen(),
            ),
            _SismikModule(
              title: 'Formulir Dinamis',
              subtitle: 'Isi kuesioner & formulir aktif siswa',
              icon: Icons.assignment_rounded,
              color: AppTheme.indigo,
              builder: (_) => const SiswaFormulirListScreen(),
            ),
            _SismikModule(
              title: 'Pengaduan Siswa',
              subtitle: 'Kirim & pantau laporan (dukung offline)',
              badge: 'Offline',
              icon: Icons.report_problem_rounded,
              color: const Color(0xFFDC2626),
              builder: (_) => const SiswaPengaduanScreen(),
            ),
            _SismikModule(
              title: 'Kalender Pendidikan',
              subtitle: 'Agenda sekolah & hari efektif belajar',
              icon: Icons.calendar_month_rounded,
              color: AppTheme.primary,
              builder: (_) => const KalenderPendidikanScreen(isTeacher: false),
            ),
            _SismikModule(
              title: 'Mapel, BK, Prestasi & Ekskul',
              subtitle: 'Daftar mapel, prestasi, ekskul & catatan BK',
              icon: Icons.emoji_events_rounded,
              color: AppTheme.accentAmber,
              builder: (_) => const SiswaAktivitasScreen(),
            ),
          ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
      children: [
        HeroAuroraCard(
          gradient: AppTheme.sismikGradient,
          shadowColor: AppTheme.emerald,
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
                  Icons.school_rounded,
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
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'SISMIK AKADEMIK',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        if (periodik != null) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '${periodik['tahun_pelajaran']} · ${periodik['semester']}',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.white.withValues(alpha: 0.9),
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      isTeacher
                          ? 'Pusat Layanan KBM & Penilaian Guru'
                          : 'Pusat Informasi Akademik Siswa',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Terhubung real-time dengan cache offline otomatis',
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
          title: isTeacher ? 'Menu Utama KBM' : 'Layanan Akademik Utama',
          subtitle: 'Fitur yang paling sering digunakan',
          accentColor: AppTheme.emerald,
        ),
        const SizedBox(height: 9),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 9,
          crossAxisSpacing: 9,
          childAspectRatio: 1.38,
          children: primaryBento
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
        const SizedBox(height: 16),
        ModernSectionHeader(
          title: isTeacher ? 'Modul Penunjang & Administrasi' : 'Layanan Lainnya',
          subtitle: 'Keagamaan, administrasi & pengembangan siswa',
          accentColor: AppTheme.primary,
        ),
        const SizedBox(height: 9),
        ...secondaryList.map(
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
    );
  }
}

class _SismikModule {
  const _SismikModule({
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
