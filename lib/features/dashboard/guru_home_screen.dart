import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/sync/offline_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/modern_widgets.dart';
import '../../core/widgets/offline_snapshot_banner.dart';
import '../../core/widgets/service_status_card.dart';
import '../auth/presentation/auth_controller.dart';
import '../delta_cbt/presentation/teacher_omr_scan_screen.dart';
import '../sismik/data/sismik_repository.dart';
import '../sismik/presentation/guru_penilaian_screen.dart';
import '../sismik/presentation/guru_poin_screen.dart';
import '../sismik/presentation/guru_presensi_screen.dart';

class GuruHomeScreen extends ConsumerStatefulWidget {
  const GuruHomeScreen({super.key, required this.onNavigateTab});

  final ValueChanged<int> onNavigateTab;

  @override
  ConsumerState<GuruHomeScreen> createState() => _GuruHomeScreenState();
}

class _GuruHomeScreenState extends ConsumerState<GuruHomeScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _dashFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _dashFuture = ref.read(sismikRepositoryProvider).fetchGuruSection(
          '/guru/dashboard',
          'sismik:guru:dashboard',
        );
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
          final hari = data['hari']?.toString() ?? '';
          final jadwalHariIni = (data['jadwal_hari_ini'] as List? ?? const [])
              .whereType<Map<String, dynamic>>()
              .toList();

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
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.4),
                              width: 1.5,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            user.nama.isNotEmpty
                                ? user.nama[0].toUpperCase()
                                : 'G',
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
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
                                '${user.role.label} • NIP ${user.nip ?? user.identityNumber}',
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
                          _GuruHeroPill(
                            icon: Icons.calendar_today_rounded,
                            text:
                                'TP ${periodik['tahun_pelajaran']} • ${periodik['semester']}',
                          ),
                        if (hari.isNotEmpty)
                          _GuruHeroPill(
                            icon: Icons.today_rounded,
                            text: '$hari • ${data['tanggal'] ?? ''}',
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 9,
                crossAxisSpacing: 9,
                childAspectRatio: 2.2,
                children: [
                  StatSummaryTile(
                    label: 'Jadwal Hari Ini',
                    value: '${jadwalHariIni.length} JP',
                    icon: Icons.schedule_rounded,
                    color: AppTheme.primary,
                  ),
                  StatSummaryTile(
                    label: 'Layanan Aktif',
                    value: '${[
                      auth.sismikConnected,
                      auth.deltaConnected,
                      auth.pustakaConnected,
                    ].where((e) => e).length}/3 SSO',
                    icon: Icons.verified_user_rounded,
                    color: AppTheme.emerald,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const ModernSectionHeader(
                title: 'Aksi Cepat Guru',
                subtitle: 'Presensi, penilaian proses, poin & koreksi OMR',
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
                children: [
                  BentoActionCard(
                    icon: Icons.how_to_reg_rounded,
                    title: 'Presensi Siswa',
                    subtitle: 'Rekap & catat per JP',
                    badge: 'KBM',
                    color: const Color(0xFF0D9488),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const GuruPresensiScreen(),
                      ),
                    ),
                  ),
                  BentoActionCard(
                    icon: Icons.grading_rounded,
                    title: 'Penilaian Proses',
                    subtitle: 'Daftar nilai & sesi kelas',
                    badge: 'Nilai',
                    color: const Color(0xFF059669),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const GuruPenilaianScreen(),
                      ),
                    ),
                  ),
                  BentoActionCard(
                    icon: Icons.gavel_rounded,
                    title: 'Poin Siswa',
                    subtitle: 'Catat pelanggaran & poin',
                    badge: 'BK',
                    color: const Color(0xFFD97706),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const GuruPoinScreen(),
                      ),
                    ),
                  ),
                  BentoActionCard(
                    icon: Icons.document_scanner_rounded,
                    title: 'Scan LJK / OMR',
                    subtitle: 'Koreksi via kamera HP',
                    badge: 'Kamera',
                    color: const Color(0xFF4338CA),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const TeacherOmrScanScreen(),
                      ),
                    ),
                  ),
                ],
              ),
              if (jadwalHariIni.isNotEmpty) ...[
                const SizedBox(height: 16),
                ModernSectionHeader(
                  title: 'Timeline Mengajar ($hari)',
                  subtitle: 'Klik "Semua Menu" untuk lihat jadwal penuh',
                  accentColor: AppTheme.primary,
                  trailing: TextButton(
                    onPressed: () => widget.onNavigateTab(1),
                    child: const Text(
                      'Semua Menu',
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
                        return _TimelineScheduleItem(
                          jamKe: '${j['jam_ke'] ?? '-'}',
                          title: j['nama_mapel']?.toString() ?? '-',
                          subtitle: 'Rombel ${j['nama_rombel'] ?? '-'}',
                          badge: 'Jam ${j['jam_ke'] ?? '-'}',
                          accent: AppTheme.primary,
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

class _TimelineScheduleItem extends StatelessWidget {
  const _TimelineScheduleItem({
    required this.jamKe,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.accent,
    required this.isLast,
  });

  final String jamKe;
  final String title;
  final String subtitle;
  final String badge;
  final Color accent;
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
                  color: accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: accent.withValues(alpha: 0.25)),
                ),
                alignment: Alignment.center,
                child: Text(
                  jamKe,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 11.5,
                    color: accent,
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
            child: Padding(
              padding: const EdgeInsets.only(top: 1),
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
                  ),
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              badge,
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

class _GuruHeroPill extends StatelessWidget {
  const _GuruHeroPill({required this.icon, required this.text});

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
