import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/sync/offline_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_clock.dart';
import '../../core/widgets/modern_widgets.dart';
import '../../core/widgets/offline_snapshot_banner.dart';
import '../auth/presentation/auth_controller.dart';
import '../auth/presentation/profile_photo_widgets.dart';
import '../delta_cbt/presentation/teacher_omr_scan_screen.dart';
import '../sismik/data/sismik_repository.dart';
import '../sismik/presentation/guru_penilaian_screen.dart';
import '../sismik/presentation/guru_poin_screen.dart';
import '../sismik/presentation/guru_presensi_screen.dart';
import 'widgets/ecosystem_landing_widgets.dart';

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
    final hour = AppClock.now().hour;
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
          if (data.isNotEmpty) {
            AppClock.syncFromDashboard(data);
          }
          final hari = data['hari']?.toString() ?? '';
          final tanggalEfektif = data['tanggal']?.toString();
          final statsMap = data['stats'] is Map
              ? Map<String, dynamic>.from(data['stats'] as Map)
              : const <String, dynamic>{};
          final jadwalHariIni =
              (data['jadwal_per_mapel_rombel'] as List? ??
                      data['jadwal_hari_ini'] as List? ??
                      const [])
                  .whereType<Map<String, dynamic>>()
                  .toList()
                ..sort((a, b) {
                  int firstJp(Map<String, dynamic> m) {
                    final jl = m['jam_list'];
                    if (jl is List && jl.isNotEmpty) {
                      final first = jl.first;
                      if (first is num) return first.toInt();
                      final parsed = int.tryParse(first.toString());
                      if (parsed != null) return parsed;
                    }
                    final raw = m['jam_ke']?.toString() ?? '';
                    final part = raw.split(RegExp(r'[,\-\s]+')).first;
                    return int.tryParse(part) ?? 999;
                  }

                  return firstJp(a).compareTo(firstJp(b));
                });
          final totalJamHariIni =
              (statsMap['total_jam'] as num?)?.toInt() ??
                  jadwalHariIni.fold<int>(0, (sum, item) {
                    final jl = item['jam_list'];
                    if (jl is List && jl.isNotEmpty) return sum + jl.length;
                    return sum + 1;
                  });

          final ssoCount = [
            auth.sismikConnected,
            auth.deltaConnected,
            auth.pustakaConnected,
          ].where((e) => e).length;

          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 26),
            children: [
              if (result != null)
                OfflineSnapshotBanner(
                  fromCache: result.fromCache,
                  cachedAt: result.cachedAt,
                ),
              EcosystemHeroBanner(
                user: user,
                greeting: _greeting(),
                roleBadge: user.role.label.toUpperCase(),
                identityLine: 'NIP ${user.nip ?? user.identityNumber}',
                periodik: periodik,
                hari: hari,
                tanggal: data['tanggal']?.toString(),
                onAvatarTap: () => showUserPhotoProfileModal(context, ref),
                metrics: [
                  HeroMetricItem(
                    label: 'Jadwal Hari Ini',
                    value: '$totalJamHariIni JP',
                    onTap: () => widget.onNavigateTab(1),
                  ),
                  HeroMetricItem(
                    label: 'Layanan SSO',
                    value: '$ssoCount / 3',
                    onTap: () => widget.onNavigateTab(4),
                  ),
                  HeroMetricItem(
                    label: 'Mode Tugas',
                    value: user.role.label,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (jadwalHariIni.isNotEmpty) ...[
                ModernSectionHeader(
                  title: 'Jadwal Mengajar ($hari)',
                  subtitle:
                      'Ketuk kelas untuk langsung buka presensi siswa di JP tersebut',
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
                      jadwalHariIni.length,
                      (index) {
                        final j = jadwalHariIni[index];
                        final isLast = index == jadwalHariIni.length - 1;
                        final jamKe = '${j['jam_ke'] ?? '-'}';
                        final rombelNama = j['nama_rombel']?.toString() ?? '-';
                        final mapelNama = j['nama_mapel']?.toString() ?? '-';
                        final mulai = j['waktu_mulai']?.toString();
                        final selesai = j['waktu_selesai']?.toString();
                        final waktuStr = (mulai != null &&
                                mulai.length >= 5 &&
                                selesai != null &&
                                selesai.length >= 5)
                            ? '${mulai.substring(0, 5)}–${selesai.substring(0, 5)}'
                            : null;
                        final sudahPresensi = j['sudah_presensi'] == true;
                        final sudahIzin = j['sudah_izin'] == true;
                        return _TimelineScheduleItem(
                          jamKe: jamKe,
                          title: '$rombelNama • $mapelNama',
                          subtitle: waktuStr != null
                              ? 'JP ke-$jamKe ($waktuStr)'
                              : 'JP ke-$jamKe',
                          badge: sudahPresensi
                              ? 'Sudah Presensi'
                              : (sudahIzin ? 'Izin' : 'Presensi'),
                          badgeColor: sudahPresensi
                              ? AppTheme.emerald
                              : (sudahIzin
                                  ? AppTheme.primary
                                  : const Color(0xFF0D9488)),
                          isActionable: !sudahPresensi,
                          accent: sudahPresensi
                              ? AppTheme.emerald
                              : AppTheme.primary,
                          isLast: isLast,
                          onTap: j['id_rombel'] == null
                              ? null
                              : () async {
                                  final changed =
                                      await Navigator.of(context).push<bool>(
                                    GuruPresensiScreen.createInputRoute(
                                      idRombel: j['id_rombel'],
                                      namaRombel: rombelNama,
                                      mapel: mapelNama,
                                      initialDate: tanggalEfektif,
                                      periodLabel: periodik != null
                                          ? '${periodik['tahun_pelajaran'] ?? ''} • ${periodik['semester'] ?? ''}'
                                          : null,
                                    ),
                                  );
                                  if (changed == true && mounted) {
                                    setState(_load);
                                  }
                                },
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              EcosystemBentoShowcase(
                onRefreshSso: () => ref
                    .read(authControllerProvider.notifier)
                    .refreshSsoBridges(),
                primary: EcosystemPillarItem(
                  code: 'AKADEMIK',
                  title: 'SISMIK Guru',
                  subtitle: 'Presensi kelas, penilaian proses, jadwal & RPP',
                  ctaLabel: 'Buka',
                  icon: Icons.school_rounded,
                  gradient: AppTheme.sismikGradient,
                  connected: auth.sismikConnected,
                  onTap: () => widget.onNavigateTab(1),
                ),
                secondaries: [
                  EcosystemPillarItem(
                    code: 'ASESMEN',
                    title: 'DELTA CBT',
                    subtitle: 'Bank Soal & OMR',
                    ctaLabel: 'Masuk',
                    icon: Icons.quiz_rounded,
                    gradient: AppTheme.deltaGradient,
                    connected: auth.deltaConnected,
                    onTap: () => widget.onNavigateTab(2),
                  ),
                  EcosystemPillarItem(
                    code: 'LITERASI',
                    title: 'Pustaka',
                    subtitle: 'OPAC & E-Book',
                    ctaLabel: 'Baca',
                    icon: Icons.menu_book_rounded,
                    gradient: AppTheme.pustakaGradient,
                    connected: auth.pustakaConnected,
                    onTap: () => widget.onNavigateTab(3),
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
              const SizedBox(height: 16),
              const EcosystemSignatureFooter(),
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
    required this.badgeColor,
    required this.isActionable,
    required this.accent,
    required this.isLast,
    this.onTap,
  });

  final String jamKe;
  final String title;
  final String subtitle;
  final String badge;
  final Color badgeColor;
  final bool isActionable;
  final Color accent;
  final bool isLast;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Container(
                    constraints: const BoxConstraints(minWidth: 32),
                    height: 30,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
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
                        fontSize: 11,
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
                        style: const TextStyle(
                            fontSize: 11, color: AppTheme.muted),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: isActionable
                      ? badgeColor
                      : badgeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!isActionable) ...[
                      Icon(Icons.check_circle_rounded,
                          size: 11, color: badgeColor),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      badge,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: isActionable ? Colors.white : badgeColor,
                      ),
                    ),
                    if (isActionable) ...[
                      const SizedBox(width: 3),
                      const Icon(Icons.arrow_forward_rounded,
                          size: 11, color: Colors.white),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
