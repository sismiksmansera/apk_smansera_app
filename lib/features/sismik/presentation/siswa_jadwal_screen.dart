import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/sismik_repository.dart';

class JadwalPelajaranScreen extends ConsumerStatefulWidget {
  const JadwalPelajaranScreen({
    super.key,
    required this.isTeacher,
  });

  final bool isTeacher;

  @override
  ConsumerState<JadwalPelajaranScreen> createState() =>
      _JadwalPelajaranScreenState();
}

class _JadwalPelajaranScreenState extends ConsumerState<JadwalPelajaranScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;
  String _teacherView = 'my_schedule'; // my_schedule | all_schedule
  String? _selectedKode;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    if (widget.isTeacher) {
      _future = ref.read(sismikRepositoryProvider).fetchGuruSection(
            '/guru/jadwal',
            'sismik:guru:jadwal:$_teacherView',
            query: {'view': _teacherView},
          );
    } else {
      final kodeKey = _selectedKode ?? 'aktif';
      _future = ref.read(sismikRepositoryProvider).fetchSiswaSection(
            '/siswa/jadwal',
            'sismik:siswa:jadwal:$kodeKey',
            query: _selectedKode != null ? {'kode': _selectedKode!} : null,
          );
    }
  }

  void _selectKode(String kode) {
    if (_selectedKode == kode) return;
    setState(() {
      _selectedKode = kode;
      _load();
    });
  }

  void _switchTeacherView(String mode) {
    if (_teacherView == mode) return;
    setState(() {
      _teacherView = mode;
      _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CachedResult<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AuroraGlassAppBar(
              title: widget.isTeacher ? 'Jadwal Mengajar' : 'Jadwal Pelajaran',
              gradient: AppTheme.sismikGradient,
            ),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AuroraGlassAppBar(
              title: widget.isTeacher ? 'Jadwal Mengajar' : 'Jadwal Pelajaran',
              gradient: AppTheme.sismikGradient,
            ),
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: EmptyModernState(
                icon: Icons.error_outline_rounded,
                title: 'Gagal Memuat Jadwal',
                subtitle: '${snapshot.error}',
                color: const Color(0xFFDC2626),
              ),
            ),
          );
        }

        final result = snapshot.data!;
        final data = result.data;
        final tp = data['tahun_pelajaran']?.toString() ?? '';
        final sem = data['semester']?.toString() ?? '';
        final stats = (data['stats'] as Map<String, dynamic>?) ?? const {};

        if (widget.isTeacher) {
          return _buildGuruJadwal(result, data, tp, sem, stats);
        }
        return _buildSiswaJadwal(result, data);
      },
    );
  }

  Widget _buildGuruJadwal(
    CachedResult<Map<String, dynamic>> result,
    Map<String, dynamic> data,
    String tp,
    String sem,
    Map<String, dynamic> stats,
  ) {
    // API Guru mengembalikan `jadwal_per_hari` sebagai List<Map> per hari,
    // namun tetap antisipasi bila format Map.
    final raw = data['jadwal_per_hari'];
    final List<Map<String, dynamic>> dayEntries = [];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map<String, dynamic> &&
            ((item['rombel'] as List?)?.isNotEmpty ?? false)) {
          dayEntries.add(item);
        }
      }
    } else if (raw is Map) {
      raw.forEach((k, v) {
        if (v is List && v.isNotEmpty) {
          dayEntries.add({
            'hari': k.toString(),
            'count': v.length,
            'rombel': [
              {'nama_rombel': 'Kelas', 'jadwal': v},
            ],
          });
        }
      });
    }

    final totalJp = stats['total_jadwal'] ??
        dayEntries.fold<int>(
          0,
          (sum, d) => sum + (int.tryParse('${d['count'] ?? 0}') ?? 0),
        );
    final totalRombel = stats['total_rombel'] ?? 0;

    if (dayEntries.isEmpty) {
      return Scaffold(
        appBar: AuroraGlassAppBar(
          title: 'Jadwal Mengajar',
          subtitle: tp.isNotEmpty ? 'TP $tp · Semester $sem' : null,
          gradient: AppTheme.sismikGradient,
        ),
        body: ResponsiveBodyFrame(
          child: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              OfflineSnapshotBanner(
                fromCache: result.fromCache,
                cachedAt: result.cachedAt,
              ),
              _buildTeacherToggleBar(),
              const SizedBox(height: 12),
              const EmptyModernState(
                icon: Icons.event_busy_rounded,
                title: 'Belum Ada Jadwal Mengajar',
                subtitle:
                    'Jadwal mengajar untuk periode aktif belum tersedia atau belum diatur.',
                color: AppTheme.emerald,
              ),
            ],
          ),
        ),
      );
    }

    return DefaultTabController(
      length: dayEntries.length,
      child: Scaffold(
        appBar: AuroraGlassAppBar(
          title: 'Jadwal Mengajar',
          subtitle: tp.isNotEmpty
              ? 'TP $tp · $sem · $totalJp JP ($totalRombel Rombel)'
              : '$totalJp JP Aktif',
          gradient: AppTheme.sismikGradient,
          actions: [
            AuroraGlassIconButton(
              icon: Icons.refresh_rounded,
              tooltip: 'Refresh Jadwal',
              onPressed: () => setState(_load),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            indicatorWeight: 2.5,
            dividerColor: Colors.transparent,
            labelStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
            tabs: dayEntries
                .map(
                  (d) => Tab(
                    text: '${d['hari']} (${d['count'] ?? 0})',
                  ),
                )
                .toList(),
          ),
        ),
        body: ResponsiveBodyFrame(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                child: Column(
                  children: [
                    OfflineSnapshotBanner(
                      fromCache: result.fromCache,
                      cachedAt: result.cachedAt,
                    ),
                    _buildTeacherToggleBar(),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: dayEntries.map((dayMap) {
                    final rombels = (dayMap['rombel'] as List? ?? const [])
                        .whereType<Map<String, dynamic>>()
                        .toList();
                    return RefreshIndicator(
                      onRefresh: () async => setState(_load),
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
                        itemCount: rombels.length,
                        itemBuilder: (_, idx) {
                          final rombel = rombels[idx];
                          final namaRombel =
                              rombel['nama_rombel']?.toString() ?? '-';
                          final jadwalList =
                              (rombel['jadwal'] as List? ?? const [])
                                  .whereType<Map<String, dynamic>>()
                                  .toList();
                          return _RombelScheduleCard(
                            namaRombel: namaRombel,
                            jadwalList: jadwalList,
                            showTeacherName: _teacherView == 'all_schedule',
                          );
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTeacherToggleBar() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeTabButton(
              label: 'Jadwal Saya',
              icon: Icons.person_pin_rounded,
              active: _teacherView == 'my_schedule',
              onTap: () => _switchTeacherView('my_schedule'),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _ModeTabButton(
              label: 'Semua Jadwal',
              icon: Icons.calendar_view_week_rounded,
              active: _teacherView == 'all_schedule',
              onTap: () => _switchTeacherView('all_schedule'),
            ),
          ),
        ],
      ),
    );
  }

  String _formatShortDate(String? raw) {
    if (raw == null || raw.isEmpty) return '-';
    final s = raw.length >= 10 ? raw.substring(0, 10) : raw;
    final parts = s.split('-');
    if (parts.length != 3) return s;
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final m = int.tryParse(parts[1]) ?? 0;
    final mLabel = (m >= 1 && m <= 12) ? months[m] : parts[1];
    return '${int.tryParse(parts[2]) ?? parts[2]} $mLabel ${parts[0]}';
  }

  Widget _buildSiswaJadwal(
    CachedResult<Map<String, dynamic>> result,
    Map<String, dynamic> data,
  ) {
    final rombel = data['rombel']?.toString() ?? '-';
    final tp = data['tahun_pelajaran']?.toString() ?? '';
    final sem = data['semester']?.toString() ?? '';
    final totalMapel = (data['total_mapel'] as num?)?.toInt() ?? 0;
    final hariIni = data['hari_ini']?.toString() ?? '';
    final rombelSementara = (data['rombel_sementara'] as List? ?? const [])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
    final kodeCards = (data['kode_jadwal_cards'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final selectedKode = data['selected_kode']?.toString() ?? _selectedKode;

    final rawMap = (data['jadwal'] is Map<String, dynamic>)
        ? (data['jadwal'] as Map<String, dynamic>)
        : const <String, dynamic>{};
    final days = rawMap.keys
        .where((k) => (rawMap[k] as List?)?.isNotEmpty == true)
        .toList();
    final initialDayIndex = days.contains(hariIni) ? days.indexOf(hariIni) : 0;

    final subtitleParts = <String>[
      if (tp.isNotEmpty) 'TP $tp · $sem',
      if (totalMapel > 0) '$totalMapel Mapel',
      if (rombelSementara.isNotEmpty) '+ ${rombelSementara.join(", ")}',
    ];

    Widget buildKodePeriodSection() {
      if (kodeCards.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SizedBox(
          height: 62,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: kodeCards.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, idx) {
              final c = kodeCards[idx];
              final kode = c['kode']?.toString() ?? '-';
              final isAktif = c['is_aktif'] == true;
              final isSelected = kode == selectedKode || c['is_selected'] == true;
              final mulai = _formatShortDate(c['tanggal_mulai']?.toString());
              final akhirRaw = c['tanggal_akhir']?.toString();
              final akhir = akhirRaw == null || akhirRaw.isEmpty
                  ? 'Sekarang'
                  : _formatShortDate(akhirRaw);

              return InkWell(
                onTap: () => _selectKode(kode),
                borderRadius: BorderRadius.circular(13),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    gradient: isSelected ? AppTheme.sismikGradient : null,
                    color: isSelected ? null : Colors.white,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: isSelected
                          ? Colors.transparent
                          : (isAktif
                              ? AppTheme.emerald.withValues(alpha: 0.45)
                              : AppTheme.cardBorder),
                    ),
                    boxShadow:
                        isSelected ? AppTheme.softShadow(AppTheme.emerald) : null,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            kode,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: isSelected ? Colors.white : AppTheme.ink,
                            ),
                          ),
                          if (isAktif) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? Colors.white.withValues(alpha: 0.22)
                                    : AppTheme.emerald.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'Aktif',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: isSelected
                                      ? Colors.white
                                      : AppTheme.emerald,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$mulai – $akhir',
                        style: TextStyle(
                          fontSize: 9.8,
                          fontWeight: FontWeight.w500,
                          color: isSelected
                              ? Colors.white.withValues(alpha: 0.9)
                              : AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
    }

    if (days.isEmpty) {
      return Scaffold(
        appBar: AuroraGlassAppBar(
          title: 'Jadwal $rombel',
          subtitle:
              subtitleParts.isNotEmpty ? subtitleParts.join(' · ') : 'Jadwal KBM',
          gradient: AppTheme.sismikGradient,
          actions: [
            AuroraGlassIconButton(
              icon: Icons.refresh_rounded,
              tooltip: 'Refresh Jadwal',
              onPressed: () => setState(_load),
            ),
          ],
        ),
        body: ResponsiveBodyFrame(
          child: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              OfflineSnapshotBanner(
                fromCache: result.fromCache,
                cachedAt: result.cachedAt,
              ),
              buildKodePeriodSection(),
              const EmptyModernState(
                icon: Icons.event_busy_rounded,
                title: 'Belum Ada Jadwal Aktif',
                subtitle:
                    'Jadwal pelajaran rombel pada periode jadwal yang dipilih belum tersedia.',
                color: AppTheme.emerald,
              ),
            ],
          ),
        ),
      );
    }

    return DefaultTabController(
      key: ValueKey('siswa-jadwal-$selectedKode-${days.join(",")}'),
      length: days.length,
      initialIndex: initialDayIndex,
      child: Scaffold(
        appBar: AuroraGlassAppBar(
          title: 'Jadwal $rombel',
          subtitle: subtitleParts.isNotEmpty
              ? subtitleParts.join(' · ')
              : 'Jadwal KBM Aktif Mingguan',
          gradient: AppTheme.sismikGradient,
          actions: [
            AuroraGlassIconButton(
              icon: Icons.refresh_rounded,
              tooltip: 'Refresh Jadwal',
              onPressed: () => setState(_load),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            indicatorWeight: 2.5,
            dividerColor: Colors.transparent,
            labelStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
            tabs: days
                .map(
                  (d) => Tab(
                    text: d == hariIni ? '$d · Hari Ini' : d,
                  ),
                )
                .toList(),
          ),
        ),
        body: ResponsiveBodyFrame(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                child: Column(
                  children: [
                    OfflineSnapshotBanner(
                      fromCache: result.fromCache,
                      cachedAt: result.cachedAt,
                    ),
                    buildKodePeriodSection(),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: days.map((day) {
                    final items = (rawMap[day] as List? ?? const [])
                        .whereType<Map<String, dynamic>>()
                        .toList();
                    return RefreshIndicator(
                      onRefresh: () async => setState(_load),
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                        itemCount: items.length,
                        itemBuilder: (_, idx) {
                          final item = items[idx];
                          final jamText = item['jam_text']?.toString() ??
                              'JP ${item['jam_ke'] ?? '-'}';
                          final waktu = item['waktu_text']?.toString() ??
                              item['waktu']?.toString() ??
                              '';
                          final mapel = item['nama_mapel']?.toString() ??
                              item['mapel']?.toString() ??
                              '-';
                          final altMapel =
                              item['nama_mapel_alternatif']?.toString() ?? '';
                          final tipeRombel =
                              item['tipe_rombel']?.toString() ?? 'reguler';
                          final guru = item['nama_guru']?.toString() ??
                              item['guru']?.toString() ??
                              '-';
                          final subtitle = [
                            guru,
                            if (altMapel.isNotEmpty) 'Alt: $altMapel',
                            if (tipeRombel == 'sementara') 'Rombel Lintas',
                          ].join(' · ');

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _JadwalItemTile(
                              jamLabel: jamText,
                              waktuLabel: waktu,
                              title: mapel,
                              subtitle: subtitle,
                              accent: tipeRombel == 'sementara'
                                  ? AppTheme.indigo
                                  : AppTheme.primary,
                            ),
                          );
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  const _ModeTabButton({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          gradient: active ? AppTheme.sismikGradient : null,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 14.5,
              color: active ? Colors.white : AppTheme.muted,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : AppTheme.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RombelScheduleCard extends StatelessWidget {
  const _RombelScheduleCard({
    required this.namaRombel,
    required this.jadwalList,
    required this.showTeacherName,
  });

  final String namaRombel;
  final List<Map<String, dynamic>> jadwalList;
  final bool showTeacherName;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.emerald.withValues(alpha: 0.2)),
        boxShadow: AppTheme.softShadow(AppTheme.emerald),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF064E3B), Color(0xFF0F766E)],
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.groups_rounded, size: 16, color: Colors.white),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Rombel $namaRombel',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${jadwalList.length} Sesi',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(11),
            child: Column(
              children: jadwalList.map((j) {
                final jamText = j['jam_text']?.toString() ?? '-';
                final waktu = j['waktu_text']?.toString() ?? '';
                final mapel = j['nama_mapel']?.toString() ?? '-';
                final guru = j['nama_guru']?.toString() ?? '';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: _JadwalItemTile(
                    jamLabel: jamText,
                    waktuLabel: waktu,
                    title: mapel,
                    subtitle: showTeacherName && guru.isNotEmpty
                        ? guru
                        : 'Rombel $namaRombel',
                    accent: AppTheme.emerald,
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _JadwalItemTile extends StatelessWidget {
  const _JadwalItemTile({
    required this.jamLabel,
    required this.waktuLabel,
    required this.title,
    required this.subtitle,
    required this.accent,
  });

  final String jamLabel;
  final String waktuLabel;
  final String title;
  final String subtitle;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  accent.withValues(alpha: 0.15),
                  accent.withValues(alpha: 0.08),
                ],
              ),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: accent.withValues(alpha: 0.22)),
            ),
            child: Column(
              children: [
                Text(
                  jamLabel.replaceAll('Jam ke-', 'JP '),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                    color: accent,
                  ),
                ),
                if (waktuLabel.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    waktuLabel,
                    style: const TextStyle(
                      fontSize: 9.2,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.muted,
                    ),
                  ),
                ],
              ],
            ),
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
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 10.8, color: AppTheme.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
