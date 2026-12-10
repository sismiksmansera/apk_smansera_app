import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/sync/offline_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/modern_widgets.dart';
import '../../core/widgets/offline_snapshot_banner.dart';
import '../../core/widgets/service_status_card.dart';
import '../auth/presentation/auth_controller.dart';
import '../auth/presentation/profile_photo_widgets.dart';
import '../delta_cbt/presentation/student_sessions_screen.dart';
import '../pustaka/presentation/opac_katalog_screen.dart';
import '../sismik/data/sismik_repository.dart';
import '../sismik/presentation/petugas_sholat_scan_screen.dart';
import '../sismik/presentation/siswa_sholat_qr_screen.dart';

class SiswaHomeScreen extends ConsumerStatefulWidget {
  const SiswaHomeScreen({super.key, required this.onNavigateTab});

  final ValueChanged<int> onNavigateTab;

  @override
  ConsumerState<SiswaHomeScreen> createState() => _SiswaHomeScreenState();
}

class _SiswaHomeScreenState extends ConsumerState<SiswaHomeScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _dashFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _dashFuture = ref.read(sismikRepositoryProvider).fetchSiswaDashboard();
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'Selamat Pagi';
    if (hour < 15) return 'Selamat Siang';
    if (hour < 18) return 'Selamat Sore';
    return 'Selamat Malam';
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final user = auth.user!;
    final periodik = auth.periodik;

    return RefreshIndicator(
      onRefresh: () async => setState(_load),
      child: FutureBuilder<CachedResult<Map<String, dynamic>>>(
        future: _dashFuture,
        builder: (context, snapshot) {
          final result = snapshot.data;
          final data = result?.data ?? const <String, dynamic>{};
          final siswaInfo =
              (data['siswa'] as Map<String, dynamic>?) ?? const {};
          final rombel = siswaInfo['rombel']?.toString() ?? '-';
          final hari = data['hari']?.toString() ?? '';
          final jadwalHariIni = (data['jadwal_hari_ini'] as List? ??
                  data['jadwal'] as List? ??
                  const [])
              .whereType<Map<String, dynamic>>()
              .toList();
          final stats = (data['statistik'] as Map<String, dynamic>?) ??
              (data['presensi_summary'] as Map<String, dynamic>?) ??
              const {};

          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 26),
            children: [
              if (result != null)
                OfflineSnapshotBanner(
                  fromCache: result.fromCache,
                  cachedAt: result.cachedAt,
                ),
              HeroAuroraCard(
                padding: const EdgeInsets.all(17),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        UserProfileAvatar(
                          user: user,
                          size: 50,
                          onTap: () => showUserPhotoProfileModal(context, ref),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_greeting()},',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.8),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                user.nama,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: -0.2,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'NISN ${user.nisn ?? user.identityNumber} • Kelas $rombel',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: 11,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 7,
                      runSpacing: 6,
                      children: [
                        if (periodik != null)
                          _HeroPill(
                            icon: Icons.calendar_today_rounded,
                            text:
                                'TP ${periodik['tahun_pelajaran']} • ${periodik['semester']}',
                          ),
                        if (hari.isNotEmpty)
                          _HeroPill(
                            icon: Icons.today_rounded,
                            text: '$hari • ${data['tanggal'] ?? ''}',
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (stats.isNotEmpty) ...[
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 9,
                  crossAxisSpacing: 9,
                  childAspectRatio: 2.2,
                  children: [
                    StatSummaryTile(
                      label: 'Total Hadir',
                      value: '${stats['hadir'] ?? stats['total_hadir'] ?? 0}',
                      icon: Icons.check_circle_rounded,
                      color: const Color(0xFF0D9488),
                    ),
                    StatSummaryTile(
                      label: 'Jadwal Hari Ini',
                      value: '${jadwalHariIni.length} Mapel',
                      icon: Icons.schedule_rounded,
                      color: AppTheme.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              const ModernSectionHeader(
                title: 'Aksi Cepat Siswa',
                subtitle: 'Akses instan layanan akademik & ujian harian',
                accentColor: AppTheme.secondary,
              ),
              const SizedBox(height: 9),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 9,
                crossAxisSpacing: 9,
                childAspectRatio: 1.38,
                children: [
                  if ((user.isMuslim ?? siswaInfo['is_muslim'] == true) &&
                      (user.sholatFiturAktif ??
                          data['sholat_fitur_aktif'] != false))
                    BentoActionCard(
                      icon: Icons.qr_code_2_rounded,
                      title: 'QR Sholat',
                      subtitle: (user.isPutri ?? siswaInfo['is_putri'] == true)
                          ? 'Duha, Dzuhur & Halangan'
                          : 'Duha, Dzuhur & Jum\'at',
                      badge: 'QR',
                      color: const Color(0xFF0D9488),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const SiswaSholatQrScreen(),
                        ),
                      ),
                    )
                  else
                    BentoActionCard(
                      icon: Icons.schedule_rounded,
                      title: 'Jadwal KBM',
                      subtitle: 'Jadwal mapel aktif',
                      badge: 'KBM',
                      color: const Color(0xFF0D9488),
                      onTap: () => widget.onNavigateTab(1),
                    ),
                  if (user.isPetugasSholat == true ||
                      siswaInfo['is_petugas_sholat'] == true)
                    BentoActionCard(
                      icon: Icons.qr_code_scanner_rounded,
                      title: 'Scan QR Sholat',
                      subtitle: 'Mode petugas presensi',
                      badge: 'Petugas',
                      color: const Color(0xFF059669),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const PetugasSholatScanScreen(),
                        ),
                      ),
                    ),
                  BentoActionCard(
                    icon: Icons.assignment_turned_in_rounded,
                    title: 'Ujian CBT',
                    subtitle: 'Masuk sesi ujian DELTA',
                    badge: 'CBT',
                    color: const Color(0xFF4338CA),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const StudentSessionsScreen(),
                      ),
                    ),
                  ),
                  BentoActionCard(
                    icon: Icons.menu_book_rounded,
                    title: 'OPAC & E-Book',
                    subtitle: 'Cari buku & baca PDF',
                    badge: 'PDF',
                    color: AppTheme.primary,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const OpacKatalogScreen(),
                      ),
                    ),
                  ),
                  BentoActionCard(
                    icon: Icons.apps_rounded,
                    title: 'Semua SISMIK',
                    subtitle: 'Jadwal, Nilai, TKA, Form',
                    badge: 'Menu',
                    color: const Color(0xFFD97706),
                    onTap: () => widget.onNavigateTab(1),
                  ),
                ],
              ),
              if (jadwalHariIni.isNotEmpty) ...[
                const SizedBox(height: 16),
                ModernSectionHeader(
                  title: 'Timeline Pelajaran ($hari)',
                  subtitle: 'Klik "Lihat Semua" untuk jadwal penuh',
                  accentColor: AppTheme.primary,
                  trailing: TextButton(
                    onPressed: () => widget.onNavigateTab(1),
                    child: const Text(
                      'Lihat Semua',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.cardBorder),
                    boxShadow: AppTheme.softShadow(),
                  ),
                  child: Column(
                    children: List.generate(
                      jadwalHariIni.take(5).length,
                      (index) {
                        final j = jadwalHariIni[index];
                        final isLast =
                            index == jadwalHariIni.take(5).length - 1;
                        final mapel = j['nama_mapel']?.toString() ??
                            j['mapel']?.toString() ??
                            '-';
                        final guru = j['nama_guru']?.toString() ??
                            j['guru']?.toString() ??
                            '-';
                        final jamKe = '${j['jam_ke'] ?? '-'}';
                        return _SiswaTimelineItem(
                          jamKe: jamKe,
                          title: mapel,
                          subtitle: guru,
                          isLast: isLast,
                        );
                      },
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              const ServiceStatusCard(),
            ],
          );
        },
      ),
    );
  }
}

class _SiswaTimelineItem extends StatelessWidget {
  const _SiswaTimelineItem({
    required this.jamKe,
    required this.title,
    required this.subtitle,
    required this.isLast,
  });

  final String jamKe;
  final String title;
  final String subtitle;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: AppTheme.primary.withValues(alpha: 0.25),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  jamKe,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 11.5,
                    color: AppTheme.primary,
                  ),
                ),
              ),
              if (!isLast)
                Container(
                  width: 1.5,
                  height: 18,
                  margin: const EdgeInsets.only(top: 4),
                  color: AppTheme.cardBorder,
                ),
            ],
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    color: AppTheme.ink,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 1.5),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 11, color: AppTheme.muted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Jam $jamKe',
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppTheme.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
