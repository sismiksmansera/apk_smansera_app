import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/sync/offline_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/modern_widgets.dart';
import '../../core/widgets/offline_snapshot_banner.dart';
import '../../core/widgets/service_status_card.dart';
import '../auth/presentation/auth_controller.dart';
import '../delta_cbt/presentation/teacher_omr_scan_screen.dart';
import '../pustaka/presentation/opac_katalog_screen.dart';
import '../sismik/data/sismik_repository.dart';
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
            padding: const EdgeInsets.all(16),
            children: [
              if (result != null)
                OfflineSnapshotBanner(
                  fromCache: result.fromCache,
                  cachedAt: result.cachedAt,
                ),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: AppTheme.heroGradient,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primary.withValues(alpha: 0.25),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                          child: Text(
                            user.nama.isNotEmpty ? user.nama[0].toUpperCase() : 'G',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.nama,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${user.role.label} • NIP ${user.nip ?? user.identityNumber}',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.88),
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (periodik != null)
                          _GuruHeroPill(
                            icon: Icons.calendar_today,
                            text: 'TP ${periodik['tahun_pelajaran']} • ${periodik['semester']}',
                          ),
                        if (hari.isNotEmpty)
                          _GuruHeroPill(
                            icon: Icons.today,
                            text: '$hari • ${data['tanggal'] ?? ''}',
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const ModernSectionHeader(
                title: 'Aksi Cepat Guru',
                subtitle: 'Presensi, penilaian, poin & OMR langsung dari HP',
              ),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.45,
                children: [
                  _GuruActionCard(
                    icon: Icons.how_to_reg_rounded,
                    title: 'Presensi JP',
                    subtitle: 'Catat hadir/izin/alfa',
                    color: const Color(0xFF0D9488),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const GuruPresensiScreen()),
                    ),
                  ),
                  _GuruActionCard(
                    icon: Icons.gavel_rounded,
                    title: 'Poin Siswa',
                    subtitle: 'Catat pelanggaran/poin',
                    color: const Color(0xFFD97706),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const GuruPoinScreen()),
                    ),
                  ),
                  _GuruActionCard(
                    icon: Icons.document_scanner_rounded,
                    title: 'Scan LJK / OMR',
                    subtitle: 'Koreksi LJK via kamera',
                    color: const Color(0xFF3730A3),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const TeacherOmrScanScreen()),
                    ),
                  ),
                  _GuruActionCard(
                    icon: Icons.local_library_rounded,
                    title: 'Pustaka',
                    subtitle: auth.isPustakaStaff ? 'Sirkulasi & OPAC' : 'Katalog & Riwayat',
                    color: const Color(0xFF0F4C81),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const OpacKatalogScreen()),
                    ),
                  ),
                ],
              ),
              if (jadwalHariIni.isNotEmpty) ...[
                const SizedBox(height: 18),
                ModernSectionHeader(
                  title: 'Jadwal Mengajar Hari Ini ($hari)',
                  trailing: TextButton(
                    onPressed: () => widget.onNavigateTab(1),
                    child: const Text('Semua Menu'),
                  ),
                ),
                const SizedBox(height: 8),
                ...jadwalHariIni.take(5).map((j) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppTheme.primary.withValues(alpha: 0.1),
                          child: Text(
                            '${j['jam_ke'] ?? '-'}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primary,
                            ),
                          ),
                        ),
                        title: Text(
                          j['nama_mapel']?.toString() ?? '-',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                        subtitle: Text(
                          'Rombel ${j['nama_rombel'] ?? '-'}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    )),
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

class _GuruHeroPill extends StatelessWidget {
  const _GuruHeroPill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _GuruActionCard extends StatelessWidget {
  const _GuruActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
