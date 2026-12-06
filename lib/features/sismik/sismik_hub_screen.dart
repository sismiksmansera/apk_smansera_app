import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../auth/domain/auth_state.dart';
import '../auth/presentation/auth_controller.dart';
import 'presentation/guru_poin_screen.dart';
import 'presentation/guru_presensi_screen.dart';
import 'presentation/petugas_sholat_scan_screen.dart';
import 'presentation/sismik_json_detail_screen.dart';
import 'presentation/siswa_pengaduan_screen.dart';
import 'presentation/siswa_sholat_qr_screen.dart';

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
              subtitle: 'Mode offline-first + sync otomatis',
              icon: Icons.how_to_reg_outlined,
              builder: (_) => const GuruPresensiScreen(),
            ),
            _SismikModule(
              title: 'Scan QR Presensi Sholat',
              subtitle: 'Kamera QR petugas sholat',
              icon: Icons.qr_code_scanner_outlined,
              builder: (_) => const PetugasSholatScanScreen(),
            ),
            _SismikModule(
              title: 'Rekap Sholat Rombel',
              subtitle: 'Wali kelas & Guru PAI',
              icon: Icons.mosque_outlined,
              builder: (_) => const SismikSectionScreen(
                title: 'Rekap Sholat Rombel',
                endpoint: '/guru/sholat/rekap',
                cacheKey: 'sismik:guru:sholat_rekap',
              ),
            ),
            _SismikModule(
              title: 'Jadwal & Tugas Mengajar',
              subtitle: 'Jadwal KBM & daftar rombel',
              icon: Icons.schedule_outlined,
              builder: (_) => const SismikSectionScreen(
                title: 'Jadwal Mengajar',
                endpoint: '/guru/jadwal',
                cacheKey: 'sismik:guru:jadwal',
              ),
            ),
            _SismikModule(
              title: 'Penilaian & Praktik',
              subtitle: 'Instrumen praktik & rekap nilai',
              icon: Icons.grading_outlined,
              builder: (_) => const SismikSectionScreen(
                title: 'Penilaian Praktik',
                endpoint: '/guru/penilaian-praktik',
                cacheKey: 'sismik:guru:praktik',
              ),
            ),
            _SismikModule(
              title: 'Nilai Raport & Hasil Asesmen',
              subtitle: 'Perhitungan raport & draft',
              icon: Icons.fact_check_outlined,
              builder: (_) => const SismikSectionScreen(
                title: 'Nilai Raport',
                endpoint: '/guru/nilai-raport',
                cacheKey: 'sismik:guru:raport',
              ),
            ),
            _SismikModule(
              title: 'CP - TP & RPP',
              subtitle: 'Capaian, tujuan pembelajaran & modul ajar',
              icon: Icons.menu_book_outlined,
              builder: (_) => const SismikSectionScreen(
                title: 'CP & TP',
                endpoint: '/guru/cptp',
                cacheKey: 'sismik:guru:cptp',
              ),
            ),
            _SismikModule(
              title: 'Poin Indisipliner',
              subtitle: 'Catat pelanggaran / apresiasi siswa',
              icon: Icons.gavel_outlined,
              builder: (_) => const GuruPoinScreen(),
            ),
            _SismikModule(
              title: 'Kalender Pendidikan',
              subtitle: 'Agenda sekolah & hari efektif',
              icon: Icons.calendar_month_outlined,
              builder: (_) => const SismikSectionScreen(
                title: 'Kalender Pendidikan',
                endpoint: '/guru/kalender-pendidikan',
                cacheKey: 'sismik:guru:kalender',
              ),
            ),
            _SismikModule(
              title: 'Tugas Tambahan & Piket',
              subtitle: 'Wali kelas, guru wali, piket, OSN/FLS3N',
              icon: Icons.work_outline,
              builder: (_) => const SismikSectionScreen(
                title: 'Tugas Tambahan',
                endpoint: '/guru/tugas-tambahan',
                cacheKey: 'sismik:guru:tugas_tambahan',
              ),
            ),
          ]
        : <_SismikModule>[
            _SismikModule(
              title: 'QR Presensi Sholat',
              subtitle: 'Tampilkan QR Duha, Dzuhur, Jum\'at & Halangan',
              icon: Icons.qr_code_2_outlined,
              builder: (_) => const SiswaSholatQrScreen(),
            ),
            _SismikModule(
              title: 'Scan QR Sholat (Petugas)',
              subtitle: 'Khusus siswa petugas scan sholat',
              icon: Icons.qr_code_scanner_outlined,
              builder: (_) => const PetugasSholatScanScreen(),
            ),
            _SismikModule(
              title: 'Rekap Presensi Sholat',
              subtitle: 'Riwayat sholat pribadi',
              icon: Icons.mosque_outlined,
              builder: (_) => const SismikSectionScreen(
                title: 'Rekap Sholat',
                endpoint: '/siswa/sholat/rekap',
                cacheKey: 'sismik:siswa:sholat_rekap',
              ),
            ),
            _SismikModule(
              title: 'Jadwal & Mapel',
              subtitle: 'Jadwal pelajaran & guru pengampu',
              icon: Icons.schedule_outlined,
              builder: (_) => const SismikSectionScreen(
                title: 'Jadwal Pelajaran',
                endpoint: '/siswa/jadwal',
                cacheKey: 'sismik:siswa:jadwal',
              ),
            ),
            _SismikModule(
              title: 'Presensi KBM',
              subtitle: 'Rekap kehadiran per jam pelajaran',
              icon: Icons.how_to_reg_outlined,
              builder: (_) => const SismikSectionScreen(
                title: 'Presensi Siswa',
                endpoint: '/siswa/presensi',
                cacheKey: 'sismik:siswa:presensi',
              ),
            ),
            _SismikModule(
              title: 'Nilai & Riwayat Akademik',
              subtitle: 'Nilai proses, raport & asesmen',
              icon: Icons.school_outlined,
              builder: (_) => const SismikSectionScreen(
                title: 'Nilai Siswa',
                endpoint: '/siswa/nilai',
                cacheKey: 'sismik:siswa:nilai',
              ),
            ),
            _SismikModule(
              title: 'TKA & Pemilihan PT',
              subtitle: 'Pilihan mapel TKA & program studi',
              icon: Icons.account_balance_outlined,
              builder: (_) => const SismikSectionScreen(
                title: 'TKA & Potensi Kuliah',
                endpoint: '/siswa/tka',
                cacheKey: 'sismik:siswa:tka',
              ),
            ),
            _SismikModule(
              title: 'Kalender Pendidikan',
              subtitle: 'Agenda sekolah & hari efektif',
              icon: Icons.calendar_month_outlined,
              builder: (_) => const SismikSectionScreen(
                title: 'Kalender Pendidikan',
                endpoint: '/siswa/kalender-pendidikan',
                cacheKey: 'sismik:siswa:kalender',
              ),
            ),
            _SismikModule(
              title: 'Formulir Dinamis',
              subtitle: 'Daftar formulir aktif untuk siswa',
              icon: Icons.assignment_outlined,
              builder: (_) => const SismikSectionScreen(
                title: 'Formulir Siswa',
                endpoint: '/siswa/formulir',
                cacheKey: 'sismik:siswa:formulir',
              ),
            ),
            _SismikModule(
              title: 'Pengaduan Siswa',
              subtitle: 'Kirim pengaduan (dukung antrean offline)',
              icon: Icons.report_problem_outlined,
              builder: (_) => const SiswaPengaduanScreen(),
            ),
            _SismikModule(
              title: 'BK, Prestasi & Ekskul',
              subtitle: 'Catatan BK, guru wali, prestasi & pelanggaran',
              icon: Icons.emoji_events_outlined,
              builder: (_) => const SismikSectionScreen(
                title: 'Prestasi Siswa',
                endpoint: '/siswa/prestasi',
                cacheKey: 'sismik:siswa:prestasi',
              ),
            ),
          ];

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: modules.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = modules[index];
        return Card(
          child: ListTile(
            leading: CircleAvatar(child: Icon(item.icon)),
            title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(item.subtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: item.builder),
            ),
          ),
        );
      },
    );
  }
}

class _SismikModule {
  const _SismikModule({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.builder,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final WidgetBuilder builder;
}
