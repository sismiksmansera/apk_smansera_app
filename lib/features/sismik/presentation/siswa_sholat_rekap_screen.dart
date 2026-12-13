import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/sismik_repository.dart';
import '../../../core/utils/app_clock.dart';

class SiswaSholatRekapScreen extends ConsumerStatefulWidget {
  const SiswaSholatRekapScreen({super.key});

  @override
  ConsumerState<SiswaSholatRekapScreen> createState() =>
      _SiswaSholatRekapScreenState();
}

class _SiswaSholatRekapScreenState
    extends ConsumerState<SiswaSholatRekapScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;
  String? _dari;
  String? _sampai;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final q = <String, dynamic>{
      if (_dari != null && _dari!.isNotEmpty) 'dari': _dari!,
      if (_sampai != null && _sampai!.isNotEmpty) 'sampai': _sampai!,
    };
    _future = ref.read(sismikRepositoryProvider).fetchSiswaSection(
          '/siswa/sholat/rekap',
          'sismik:siswa:sholat_rekap:${_dari ?? ""}:${_sampai ?? ""}',
          query: q.isEmpty ? null : q,
        );
  }

  Future<void> _pickDate(bool isStart, String current) async {
    final parsed = DateTime.tryParse(current) ?? AppClock.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: parsed,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime(2030, 12, 31),
    );
    if (picked == null || !mounted) return;
    final formatted =
        '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    setState(() {
      if (isStart) {
        _dari = formatted;
      } else {
        _sampai = formatted;
      }
      _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Rekap Presensi Sholat',
        gradient: AppTheme.sismikGradient,
        actions: [
          AuroraGlassIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onPressed: () => setState(_load),
          ),
        ],
      ),
      body: ResponsiveBodyFrame(
        child: FutureBuilder<CachedResult<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: EmptyModernState(
                  icon: Icons.error_outline_rounded,
                  title: 'Gagal Memuat Rekap Sholat',
                  subtitle: '${snapshot.error}',
                  color: const Color(0xFFDC2626),
                ),
              );
            }

            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final result = snapshot.data!;
            final data = result.data;
            final muslim = data['muslim'] != false;
            final putri = data['putri'] == true;
            final dari = data['dari']?.toString() ?? '';
            final sampai = data['sampai']?.toString() ?? '';
            final labels = safeJsonMap(data['labels']);
            final ringkasanMap = safeJsonMap(data['ringkasan']);
            final ringkasan = ringkasanMap.isEmpty ? null : ringkasanMap;
            final sesiTampil = (data['sesi_tampil'] as List? ?? const [])
                .map((e) => e.toString())
                .toList();
            final riwayat = safeJsonMapList(data['riwayat']);

            return RefreshIndicator(
              onRefresh: () async => setState(_load),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 26),
                children: [
                  OfflineSnapshotBanner(
                    fromCache: result.fromCache,
                    cachedAt: result.cachedAt,
                  ),
                  if (!muslim)
                    const EmptyModernState(
                      icon: Icons.mosque_rounded,
                      title: 'Khusus Siswa Muslim',
                      subtitle:
                          'Rekap presensi sholat & halangan di SISMIK hanya berlaku untuk siswa beragama Islam.',
                      color: AppTheme.secondary,
                    )
                  else ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.cardBorder),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _DateChipBtn(
                              label: 'Dari',
                              value: dari,
                              onTap: () => _pickDate(true, dari),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _DateChipBtn(
                              label: 'Sampai',
                              value: sampai,
                              onTap: () => _pickDate(false, sampai),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (ringkasan != null) ...[
                      Row(
                        children: sesiTampil.map((k) {
                          final hadirCount = ringkasan['hadir_$k'] ??
                              ringkasan[k] ??
                              0;
                          final label = labels[k]?.toString() ?? k.toUpperCase();
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 3),
                              child: _CompactSholatStat(
                                label: label,
                                value: '$hadirCount',
                                color: AppTheme.emerald,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                    ],
                    ModernSectionHeader(
                      title: 'Riwayat Kehadiran Sholat',
                      subtitle: putri
                          ? 'Duha, Dzuhur & catatan Halangan'
                          : 'Duha, Dzuhur & Sholat Jum\'at (Putra)',
                      accentColor: AppTheme.secondary,
                    ),
                    const SizedBox(height: 8),
                    if (riwayat.isEmpty)
                      const EmptyModernState(
                        icon: Icons.mosque_rounded,
                        title: 'Belum Ada Catatan Sholat',
                        subtitle:
                            'Belum ada catatan presensi sholat pada rentang tanggal yang dipilih.',
                        color: AppTheme.secondary,
                      )
                    else
                      ...riwayat.map((row) {
                        final sesi = (row['sesi'] as Map<String, dynamic>?) ??
                            const <String, dynamic>{};
                        final halangan = row['halangan']?.toString();
                        return Container(
                          margin: const EdgeInsets.only(bottom: 9),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: AppTheme.cardBorder),
                            boxShadow: AppTheme.softShadow(),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_today_rounded,
                                    size: 14,
                                    color: AppTheme.secondary,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      row['hari']?.toString() ??
                                          row['tanggal']?.toString() ??
                                          '-',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5,
                                        color: AppTheme.ink,
                                      ),
                                    ),
                                  ),
                                  if (halangan != null && halangan.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEDE9FE),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        'Halangan · $halangan',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF6D28D9),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: sesi.entries.map((e) {
                                  final v = e.value as Map<String, dynamic>?;
                                  final st = v?['s']?.toString() ?? 'kosong';
                                  final waktu = v?['waktu']?.toString();
                                  final kons = v?['kons']?.toString();
                                  final label =
                                      labels[e.key]?.toString() ?? e.key;
                                  final color = switch (st) {
                                    'hadir' => AppTheme.emerald,
                                    'halangan' => const Color(0xFF7C3AED),
                                    'tidak' => const Color(0xFFDC2626),
                                    _ => AppTheme.muted,
                                  };
                                  final statusDesc = switch (st) {
                                    'hadir' =>
                                      'Hadir${waktu != null ? ' ($waktu)' : ''}',
                                    'halangan' => 'Halangan',
                                    'tidak' =>
                                      'Tidak Hadir${kons != null ? ' · $kons' : ''}',
                                    'na' => 'Tidak Berlaku',
                                    _ => '-',
                                  };
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: color.withValues(alpha: 0.22),
                                      ),
                                    ),
                                    child: Text(
                                      '$label: $statusDesc',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: color,
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DateChipBtn extends StatelessWidget {
  const _DateChipBtn({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.cardBorder),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.date_range_rounded,
              size: 14,
              color: AppTheme.secondary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '$label: ${value.isEmpty ? '-' : value}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactSholatStat extends StatelessWidget {
  const _CompactSholatStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppTheme.muted,
            ),
          ),
        ],
      ),
    );
  }
}
