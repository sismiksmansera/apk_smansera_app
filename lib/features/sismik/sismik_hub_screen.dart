import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets/modern_widgets.dart';
import '../auth/presentation/auth_controller.dart';
import 'presentation/guru_cptp_rpp_screen.dart';
import 'presentation/guru_penilaian_screen.dart';
import 'presentation/guru_poin_screen.dart';
import 'presentation/guru_presensi_screen.dart';
import 'presentation/guru_raport_screen.dart';
import 'presentation/guru_tugas_tambahan_screen.dart';
import 'presentation/petugas_sholat_scan_screen.dart';
import 'presentation/sismik_json_detail_screen.dart';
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
    final user = ref.watch(authControllerProvider).user;
    final isTeacher = user?.role.isTeacherGroup ?? false;

    final modules = isTeacher
        ? <_SismikModule>[
            _SismikModule(
              title: 'Presensi Siswa per JP',
              subtitle: 'Pilih mapel & rombel, simpan offline-first',
              icon: Icons.how_to_reg_rounded,
              color: const Color(0xFF0D9488),
              builder: (_) => const GuruPresensiScreen(),
            ),
            _SismikModule(
              title: 'Penilaian Proses Guru',
              subtitle: 'Lihat nilai per kelas & input penilaian baru',
              icon: Icons.grading_rounded,
              color: const Color(0xFF3730A3),
              builder: (_) => const GuruPenilaianScreen(),
            ),
            _SismikModule(
              title: 'Nilai Raport',
              subtitle: 'Hitung nilai raport per mapel & rombel',
              icon: Icons.fact_check_rounded,
              color: const Color(0xFF0F4C81),
              builder: (_) => const GuruRaportScreen(),
            ),
            _SismikModule(
              title: 'Jadwal Mengajar',
              subtitle: 'Jadwal KBM mingguan per hari',
              icon: Icons.schedule_rounded,
              color: const Color(0xFF3730A3),
              builder: (_) => const JadwalPelajaranScreen(isTeacher: true),
            ),
            _SismikModule(
              title: 'Scan QR Presensi Sholat',
              subtitle: 'Kamera QR petugas sholat',
              icon: Icons.qr_code_scanner_rounded,
              color: const Color(0xFF0F4C81),
              builder: (_) => const PetugasSholatScanScreen(),
            ),
            _SismikModule(
              title: 'Poin Indisipliner',
              subtitle: 'Cari siswa & catat pelanggaran/apresiasi',
              icon: Icons.gavel_rounded,
              color: const Color(0xFFD97706),
              builder: (_) => const GuruPoinScreen(),
            ),
            _SismikModule(
              title: 'CP - TP & RPP',
              subtitle: 'Capaian, tujuan pembelajaran & modul ajar',
              icon: Icons.menu_book_rounded,
              color: const Color(0xFF0F4C81),
              builder: (_) => const GuruCptpRppScreen(),
            ),
            _SismikModule(
              title: 'Tugas Tambahan & Piket',
              subtitle: 'Wali kelas, guru wali, piket & prestasi',
              icon: Icons.work_outline_rounded,
              color: const Color(0xFFD97706),
              builder: (_) => const GuruTugasTambahanScreen(),
            ),
            _SismikModule(
              title: 'Kalender Pendidikan',
              subtitle: 'Agenda sekolah & hari efektif',
              icon: Icons.calendar_month_rounded,
              color: const Color(0xFF0D9488),
              builder: (_) => const KalenderPendidikanScreen(isTeacher: true),
            ),
            _SismikModule(
              title: 'Rekap Sholat Rombel',
              subtitle: 'Wali kelas & Guru PAI',
              icon: Icons.mosque_rounded,
              color: const Color(0xFF0D9488),
              builder: (_) => const SismikSectionScreen(
                title: 'Rekap Sholat Rombel',
                endpoint: '/guru/sholat/rekap',
                cacheKey: 'sismik:guru:sholat_rekap',
              ),
            ),
          ]
        : <_SismikModule>[
            _SismikModule(
              title: 'QR Presensi Sholat',
              subtitle: 'Tampilkan QR Duha, Dzuhur, Jum\'at & Halangan',
              icon: Icons.qr_code_2_rounded,
              color: const Color(0xFF0D9488),
              builder: (_) => const SiswaSholatQrScreen(),
            ),
            _SismikModule(
              title: 'Scan QR Sholat (Petugas)',
              subtitle: 'Khusus siswa petugas scan sholat',
              icon: Icons.qr_code_scanner_rounded,
              color: const Color(0xFF0F4C81),
              builder: (_) => const PetugasSholatScanScreen(),
            ),
            _SismikModule(
              title: 'Rekap Presensi Sholat',
              subtitle: 'Riwayat sholat pribadi harian',
              icon: Icons.mosque_rounded,
              color: const Color(0xFF0D9488),
              builder: (_) => const SiswaSholatRekapScreen(),
            ),
            _SismikModule(
              title: 'Jadwal Pelajaran',
              subtitle: 'Jadwal KBM Senin – Sabtu per hari',
              icon: Icons.schedule_rounded,
              color: const Color(0xFF3730A3),
              builder: (_) => const JadwalPelajaranScreen(isTeacher: false),
            ),
            _SismikModule(
              title: 'Presensi KBM',
              subtitle: 'Ringkasan hadir, izin, sakit, alfa per mapel',
              icon: Icons.how_to_reg_rounded,
              color: const Color(0xFF0D9488),
              builder: (_) => const SiswaPresensiScreen(),
            ),
            _SismikModule(
              title: 'Nilai & Capaian Akademik',
              subtitle: 'Rekap nilai mapel & penilaian proses',
              icon: Icons.school_rounded,
              color: const Color(0xFF0F4C81),
              builder: (_) => const SiswaNilaiScreen(),
            ),
            _SismikModule(
              title: 'TKA & Pemilihan PT',
              subtitle: 'Pilih 2 mapel TKA & cari kampus/prodi',
              icon: Icons.account_balance_rounded,
              color: const Color(0xFFD97706),
              builder: (_) => const SiswaTkaScreen(),
            ),
            _SismikModule(
              title: 'Formulir Dinamis',
              subtitle: 'Isi kuesioner & formulir aktif siswa',
              icon: Icons.assignment_rounded,
              color: const Color(0xFF3730A3),
              builder: (_) => const SiswaFormulirListScreen(),
            ),
            _SismikModule(
              title: 'Pengaduan Siswa',
              subtitle: 'Kirim & pantau pengaduan (dukung offline)',
              icon: Icons.report_problem_rounded,
              color: Colors.red.shade700,
              builder: (_) => const SiswaPengaduanScreen(),
            ),
            _SismikModule(
              title: 'Kalender Pendidikan',
              subtitle: 'Agenda sekolah & hari efektif',
              icon: Icons.calendar_month_rounded,
              color: const Color(0xFF0F4C81),
              builder: (_) => const KalenderPendidikanScreen(isTeacher: false),
            ),
            _SismikModule(
              title: 'Mapel, BK, Prestasi & Ekskul',
              subtitle: 'Daftar mapel, prestasi, ekskul, BK & riwayat',
              icon: Icons.emoji_events_rounded,
              color: const Color(0xFFD97706),
              builder: (_) => const SiswaAktivitasScreen(),
            ),
          ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ModernSectionHeader(
          title: isTeacher ? 'Layanan SISMIK Guru' : 'Layanan SISMIK Siswa',
          subtitle: 'Seluruh fitur akademik lengkap & mendukung offline sync',
        ),
        const SizedBox(height: 12),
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

class _SismikModule {
  const _SismikModule({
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
