import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_clock.dart';
import '../auth/presentation/auth_controller.dart';
import '../auth/presentation/profile_photo_widgets.dart';
import '../sismik/data/sismik_repository.dart';
import '../sismik/presentation/guru_bk_akademik_screens.dart';
import '../sismik/presentation/guru_bk_bimbingan_screens.dart';
import '../sismik/presentation/guru_bk_widgets.dart';
import 'widgets/ecosystem_landing_widgets.dart';

class GuruBkHomeScreen extends ConsumerStatefulWidget {
  const GuruBkHomeScreen({super.key, required this.onNavigateTab});

  final ValueChanged<int> onNavigateTab;

  @override
  ConsumerState<GuruBkHomeScreen> createState() => _GuruBkHomeScreenState();
}

class _GuruBkHomeScreenState extends ConsumerState<GuruBkHomeScreen> {
  Map<String, dynamic> _data = const {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchGuruBkDashboard();
      if (res.isNotEmpty) {
        AppClock.syncFromDashboard(res);
      }
      if (mounted) {
        setState(() {
          _data = res;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final user = auth.user;
    final periodik = auth.periodik;

    final catatan = safeJsonMap(_data['catatan_stats']);
    final presensi = safeJsonMap(_data['presensi_stats']);
    final stat = safeJsonMap(_data['statistik']);

    final totalCatatan = safeJsonInt(catatan['total']);
    final belum = safeJsonInt(catatan['belum']);
    final proses = safeJsonInt(catatan['proses']);
    final selesai = safeJsonInt(catatan['selesai']);

    final totalSiswaBimbingan =
        safeJsonInt(stat['total_siswa_bimbingan']);
    final panggilanAktif = safeJsonInt(stat['panggilan_aktif']);
    final pengaduanBaru = safeJsonInt(stat['pengaduan_baru']);

    final presensiTotal = safeJsonInt(presensi['total']);
    final hariIni = (presensi['hari_ini'] ?? 'Hari Ini').toString();
    final tglFormatted = (presensi['tanggal_formatted'] ?? '').toString();

    final bkSsoCount = [
      auth.sismikConnected,
      auth.pustakaConnected,
    ].where((e) => e).length;

    String greeting() {
      final hour = AppClock.now().hour;
      if (hour < 11) return 'Selamat Pagi';
      if (hour < 15) return 'Selamat Siang';
      if (hour < 18) return 'Selamat Sore';
      return 'Selamat Malam';
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          if (user != null)
            EcosystemHeroBanner(
              user: user,
              greeting: greeting(),
              roleBadge: 'GURU BK',
              identityLine: 'NIP ${user.nip ?? '-'}',
              periodik: periodik,
              hari: hariIni,
              tanggal: tglFormatted,
              onAvatarTap: () => showUserPhotoProfileModal(context, ref),
              metrics: [
                HeroMetricItem(
                  label: 'Siswa Bimbingan',
                  value: '$totalSiswaBimbingan',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const BkSiswaBimbinganScreen()),
                  ),
                ),
                HeroMetricItem(
                  label: 'Panggilan Aktif',
                  value: '$panggilanAktif',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const BkPanggilanOrtuScreen()),
                  ),
                ),
                HeroMetricItem(
                  label: 'Layanan SSO',
                  value: '$bkSsoCount / 2',
                  onTap: () => widget.onNavigateTab(3),
                ),
              ],
            ),
          const SizedBox(height: 16),
          EcosystemBentoShowcase(
            onRefreshSso: () => ref
                .read(authControllerProvider.notifier)
                .refreshSsoBridges(),
            primary: EcosystemPillarItem(
              code: 'KONSELING',
              title: 'SISMIK Guru BK',
              subtitle: 'Bimbingan, Panggilan Ortu & Pengaduan',
              ctaLabel: 'Buka',
              icon: Icons.support_agent_rounded,
              gradient: AppTheme.sismikGradient,
              connected: auth.sismikConnected,
              onTap: () => widget.onNavigateTab(1),
            ),
            secondaries: [
              EcosystemPillarItem(
                code: 'LITERASI',
                title: 'Pustaka Digital',
                subtitle: 'OPAC, E-Book & PDF',
                ctaLabel: 'Baca',
                icon: Icons.menu_book_rounded,
                gradient: AppTheme.pustakaGradient,
                connected: auth.pustakaConnected,
                onTap: () => widget.onNavigateTab(2),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            ModernCard(
              child: Column(
                children: [
                  Text(_error!, style: const TextStyle(color: Color(0xFFDC2626))),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Coba Lagi'),
                  ),
                ],
              ),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: _MiniStatChip(
                    label: 'Siswa Bimbingan',
                    value: '$totalSiswaBimbingan',
                    color: AppTheme.primaryDark,
                    icon: Icons.groups_rounded,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const BkSiswaBimbinganScreen()),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MiniStatChip(
                    label: 'Panggilan Aktif',
                    value: '$panggilanAktif',
                    color: AppTheme.accentAmber,
                    icon: Icons.mark_email_unread_rounded,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const BkPanggilanOrtuScreen()),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MiniStatChip(
                    label: 'Pengaduan Baru',
                    value: '$pengaduanBaru',
                    color: const Color(0xFFDC2626),
                    icon: Icons.campaign_rounded,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const BkPengaduanScreen()),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const _SectionLabel(
              title: 'Rekap Catatan Bimbingan',
              subtitle: 'Ketuk kartu untuk melihat daftar sesuai status',
            ),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.75,
              children: [
                _BkKpiCard(
                  title: 'Total Catatan',
                  value: '$totalCatatan',
                  color: const Color(0xFF0F766E),
                  icon: Icons.folder_shared_rounded,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const BkCatatanBimbinganScreen(),
                    ),
                  ),
                ),
                _BkKpiCard(
                  title: 'Belum Ditangani',
                  value: '$belum',
                  color: const Color(0xFFDC2626),
                  icon: Icons.pending_actions_rounded,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const BkCatatanBimbinganScreen(
                          initialStatus: 'Belum Ditangani'),
                    ),
                  ),
                ),
                _BkKpiCard(
                  title: 'Dalam Proses',
                  value: '$proses',
                  color: AppTheme.accentAmber,
                  icon: Icons.autorenew_rounded,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const BkCatatanBimbinganScreen(
                          initialStatus: 'Dalam Proses'),
                    ),
                  ),
                ),
                _BkKpiCard(
                  title: 'Selesai',
                  value: '$selesai',
                  color: AppTheme.emerald,
                  icon: Icons.task_alt_rounded,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          const BkCatatanBimbinganScreen(initialStatus: 'Selesai'),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            ModernCard(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const BkCekPresensiScreen()),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.fact_check_rounded,
                          color: AppTheme.primaryDark, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Presensi Siswa Hari Ini ($hariIni)',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: AppTheme.ink,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: (presensiTotal > 0
                                  ? const Color(0xFFDC2626)
                                  : AppTheme.emerald)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$presensiTotal catatan',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: presensiTotal > 0
                                ? const Color(0xFFDC2626)
                                : AppTheme.emerald,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (tglFormatted.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      tglFormatted,
                      style: const TextStyle(
                          fontSize: 11.5, color: AppTheme.muted),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _PresensiBadge('A', safeJsonInt(presensi['A']),
                          const Color(0xFFDC2626)),
                      const SizedBox(width: 6),
                      _PresensiBadge('S', safeJsonInt(presensi['S']),
                          const Color(0xFF0284C7)),
                      const SizedBox(width: 6),
                      _PresensiBadge('I', safeJsonInt(presensi['I']),
                          AppTheme.accentAmber),
                      const SizedBox(width: 6),
                      _PresensiBadge('D', safeJsonInt(presensi['D']),
                          const Color(0xFF7C3AED)),
                      const SizedBox(width: 6),
                      _PresensiBadge('B', safeJsonInt(presensi['B']),
                          const Color(0xFFBE123C)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const _SectionLabel(
              title: 'Akses Cepat Layanan BK',
              subtitle: 'Semua menu lengkap tersedia di tab SISMIK BK',
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _QuickChip(
                  icon: Icons.school_rounded,
                  label: 'Potensi Kuliah',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const BkPotensiKuliahScreen()),
                  ),
                ),
                _QuickChip(
                  icon: Icons.quiz_rounded,
                  label: 'Rekap TKA',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const BkRekapTkaScreen()),
                  ),
                ),
                _QuickChip(
                  icon: Icons.menu_book_rounded,
                  label: 'Jurnal BK',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const BkJurnalScreen()),
                  ),
                ),
                _QuickChip(
                  icon: Icons.report_problem_rounded,
                  label: 'Pelanggaran',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const BkPelanggaranScreen()),
                  ),
                ),
                _QuickChip(
                  icon: Icons.history_edu_rounded,
                  label: 'Riwayat Akademik',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const BkRiwayatAkademikScreen()),
                  ),
                ),
                _QuickChip(
                  icon: Icons.grid_view_rounded,
                  label: 'Semua Menu BK',
                  onTap: () => widget.onNavigateTab(1),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const EcosystemSignatureFooter(),
          ],
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: AppTheme.ink,
          ),
        ),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 11.5, color: AppTheme.muted),
        ),
      ],
    );
  }
}

class _MiniStatChip extends StatelessWidget {
  const _MiniStatChip({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ModernCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: AppTheme.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _BkKpiCard extends StatelessWidget {
  const _BkKpiCard({
    required this.title,
    required this.value,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String value;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ModernCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PresensiBadge extends StatelessWidget {
  const _PresensiBadge(this.code, this.count, this.color);
  final String code;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Text(
              code,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 17, color: AppTheme.primaryDark),
      label: Text(
        label,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: AppTheme.ink,
        ),
      ),
      backgroundColor: AppTheme.surface,
      side: const BorderSide(color: AppTheme.cardBorder),
      onPressed: onTap,
    );
  }
}
