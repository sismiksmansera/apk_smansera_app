import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/sismik_repository.dart';

class SiswaSholatQrScreen extends ConsumerStatefulWidget {
  const SiswaSholatQrScreen({super.key});

  @override
  ConsumerState<SiswaSholatQrScreen> createState() =>
      _SiswaSholatQrScreenState();
}

class _SiswaSholatQrScreenState extends ConsumerState<SiswaSholatQrScreen> {
  bool _loadingKartu = true;
  bool _loadingToken = false;
  String? _error;
  Map<String, dynamic> _kartuResp = const {};
  String? _selectedSesi;
  Map<String, dynamic>? _tokenData;
  int _countdown = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadKartu();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer(int seconds) {
    _timer?.cancel();
    setState(() => _countdown = seconds);
    if (seconds <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_countdown <= 1) {
        t.cancel();
        _loadToken();
      } else {
        setState(() => _countdown -= 1);
      }
    });
  }

  Future<void> _loadKartu() async {
    _timer?.cancel();
    setState(() {
      _loadingKartu = true;
      _error = null;
    });
    try {
      final resp = await ref.read(sismikRepositoryProvider).fetchSholatKartu();
      if (!mounted) return;
      final kartu = (resp['kartu'] as Map<String, dynamic>?) ?? const {};
      final sesiMap = (kartu['sesi'] as Map<String, dynamic>?) ?? const {};
      final keys = sesiMap.keys.toList();

      String? nextSelected = _selectedSesi;
      if (nextSelected == null || !sesiMap.containsKey(nextSelected)) {
        nextSelected = keys.cast<String?>().firstWhere(
              (k) => sesiMap[k]?['status'] == 'aktif',
              orElse: () => keys.isNotEmpty ? keys.first : null,
            );
      }

      setState(() {
        _kartuResp = resp;
        _selectedSesi = nextSelected;
        _loadingKartu = false;
      });
      if (nextSelected != null) {
        await _loadToken();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loadingKartu = false;
      });
    }
  }

  Future<void> _loadToken() async {
    final sesi = _selectedSesi;
    if (sesi == null) return;
    _timer?.cancel();
    setState(() {
      _loadingToken = true;
    });
    try {
      final data =
          await ref.read(sismikRepositoryProvider).fetchSholatToken(sesi);
      if (!mounted) return;
      setState(() {
        _tokenData = data;
        _loadingToken = false;
      });
      if (data['status'] == 'aktif') {
        final sisa = (data['sisa_detik'] as num?)?.toInt() ?? 300;
        _startTimer(sisa);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _tokenData = {
          'status': 'error',
          'pesan': e.toString(),
        };
        _loadingToken = false;
      });
    }
  }

  String _formatCountdown(int s) {
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final sec = (s % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }

  @override
  Widget build(BuildContext context) {
    final isMuslim = _kartuResp['is_muslim'] == true;
    final isPutri = _kartuResp['is_putri'] == true;
    final featureEnabled = _kartuResp['feature_enabled'] != false;
    final isAktifSiswa = _kartuResp['is_siswa_aktif'] != false;
    final hariLabel = _kartuResp['hari_ini_label']?.toString() ?? 'Hari Ini';
    final libur = _kartuResp['libur']?.toString();
    final pengecualianHariIni = _kartuResp['pengecualian_hari_ini']?.toString();
    final kartu = (_kartuResp['kartu'] as Map<String, dynamic>?) ?? const {};
    final sesiMap = (kartu['sesi'] as Map<String, dynamic>?) ?? const {};
    final halanganHariIni = kartu['halangan_hari_ini']?.toString();
    final selectedItem = _selectedSesi != null
        ? (sesiMap[_selectedSesi] as Map<String, dynamic>?)
        : null;

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'QR Presensi Sholat',
        subtitle: hariLabel,
        gradient: AppTheme.sismikGradient,
        actions: [
          AuroraGlassIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Muat Ulang',
            onPressed: _loadKartu,
          ),
        ],
      ),
      body: ResponsiveBodyFrame(
        child: _loadingKartu
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      EmptyModernState(
                        icon: Icons.error_outline_rounded,
                        title: 'Gagal Memuat Presensi Sholat',
                        subtitle: _error!,
                        color: const Color(0xFFDC2626),
                      ),
                    ],
                  )
                : !featureEnabled
                    ? ListView(
                        padding: const EdgeInsets.all(16),
                        children: const [
                          EmptyModernState(
                            icon: Icons.lock_outline_rounded,
                            title: 'Fitur Presensi Sholat Nonaktif',
                            subtitle:
                                'Admin sekolah belum mengaktifkan fitur presensi sholat saat ini.',
                            color: AppTheme.muted,
                          ),
                        ],
                      )
                    : !isMuslim || !isAktifSiswa
                        ? ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              EmptyModernState(
                                icon: Icons.mosque_rounded,
                                title: !isMuslim
                                    ? 'Khusus Siswa Beragama Islam'
                                    : 'Khusus Siswa Aktif',
                                subtitle: !isMuslim
                                    ? 'Fitur presensi sholat & halangan di SISMIK hanya berlaku untuk siswa muslim.'
                                    : 'Status kepesertaan Anda tidak aktif dalam presensi sholat periode ini.',
                                color: AppTheme.secondary,
                              ),
                            ],
                          )
                        : RefreshIndicator(
                            onRefresh: _loadKartu,
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
                              children: [
                                if (pengecualianHariIni != null &&
                                    pengecualianHariIni.isNotEmpty)
                                  _NoticeCard(
                                    icon: Icons.verified_user_rounded,
                                    color: AppTheme.primary,
                                    title: 'Pengecualian Presensi Sholat',
                                    message: pengecualianHariIni,
                                  )
                                else if (libur != null && libur.isNotEmpty)
                                  _NoticeCard(
                                    icon: Icons.event_busy_rounded,
                                    color: AppTheme.accentAmber,
                                    title: 'Presensi Sholat Tidak Diadakan',
                                    message: libur,
                                  ),
                                if (halanganHariIni != null &&
                                    halanganHariIni.isNotEmpty)
                                  _NoticeCard(
                                    icon: Icons.spa_rounded,
                                    color: const Color(0xFF7C3AED),
                                    title:
                                        'Tercatat Halangan ($halanganHariIni)',
                                    message:
                                        'Presensi sholat dinonaktifkan hari ini karena Anda telah tercatat halangan.',
                                  ),
                                ModernSectionHeader(
                                  title: 'Pilih Sesi Hari Ini',
                                  subtitle: isPutri
                                      ? 'Siswi Muslimah · Duha, Dzuhur & Halangan'
                                      : (_kartuResp['is_jumat'] == true
                                          ? 'Siswa Putra · Duha & Sholat Jum\'at'
                                          : 'Siswa Putra · Duha & Dzuhur'),
                                  accentColor: AppTheme.secondary,
                                ),
                                const SizedBox(height: 9),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: sesiMap.entries.map((entry) {
                                    final kode = entry.key;
                                    final item = entry.value
                                        as Map<String, dynamic>;
                                    final isSelected = _selectedSesi == kode;
                                    return _SesiSelectorCard(
                                      kode: kode,
                                      item: item,
                                      selected: isSelected,
                                      onTap: () {
                                        setState(() => _selectedSesi = kode);
                                        _loadToken();
                                      },
                                    );
                                  }).toList(),
                                ),
                                const SizedBox(height: 16),
                                if (selectedItem != null)
                                  _buildSelectedBody(selectedItem),
                              ],
                            ),
                          ),
      ),
    );
  }

  Widget _buildSelectedBody(Map<String, dynamic> selectedItem) {
    final label = selectedItem['label']?.toString() ?? 'Sesi';
    final mulai = selectedItem['mulai']?.toString() ?? '-';
    final selesai = selectedItem['selesai']?.toString() ?? '-';
    final pengecualian = selectedItem['pengecualian']?.toString();
    final gelombang = selectedItem['gelombang'] as Map<String, dynamic>?;
    final konsekuensi = selectedItem['konsekuensi']?.toString();
    final kartuStatus = selectedItem['status']?.toString() ?? '';

    final status = _tokenData?['status']?.toString() ?? kartuStatus;
    final qr = _tokenData?['qr']?.toString();
    final pesan = _tokenData?['pesan']?.toString() ??
        (pengecualian != null && pengecualian.isNotEmpty
            ? pengecualian
            : null);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: AppTheme.softShadow(AppTheme.secondary),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  gradient: AppTheme.sismikGradient,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.mosque_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                      ),
                    ),
                    Text(
                      'Jadwal Sesi: $mulai – $selesai',
                      style: const TextStyle(
                        fontSize: 11.2,
                        color: AppTheme.muted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              _SholatStatusBadge(status: kartuStatus),
            ],
          ),
          if (gelombang != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: AppTheme.primary.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.schedule_rounded,
                    size: 15,
                    color: AppTheme.primary,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Anjuran Gelombang ${gelombang['no'] ?? '-'}/${gelombang['total'] ?? '-'}: ${gelombang['mulai'] ?? '-'} – ${gelombang['selesai'] ?? '-'}',
                      style: const TextStyle(
                        fontSize: 11.2,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (pengecualian != null && pengecualian.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: AppTheme.primary.withValues(alpha: 0.22),
                ),
              ),
              child: Text(
                pengecualian,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppTheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (_loadingToken)
            const Padding(
              padding: EdgeInsets.all(28),
              child: CircularProgressIndicator(),
            )
          else if (status == 'aktif' && qr != null && qr.isNotEmpty)
            Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppTheme.secondary.withValues(alpha: 0.28),
                      width: 1.5,
                    ),
                  ),
                  child: QrImageView(
                    data: qr,
                    version: QrVersions.auto,
                    size: 210,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.secondary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'QR berganti otomatis dalam ${_formatCountdown(_countdown)}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.secondary,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tunjukkan kode QR ke petugas scan sebelum sesi berakhir pukul ${_tokenData?['sesi_selesai'] ?? selesai}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.muted,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _loadToken,
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('Perbarui QR'),
                ),
              ],
            )
          else
            Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: _statusColor(status).withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _statusIcon(status),
                    size: 28,
                    color: _statusColor(status),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  pesan ?? _fallbackStatusText(kartuStatus, selectedItem),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
                if (konsekuensi != null && konsekuensi.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Tindak Lanjut: ${_formatKonsekuensi(konsekuensi)}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF92400E),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _loadKartu,
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('Muat Ulang Status'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  String _formatKonsekuensi(String k) {
    return switch (k) {
      'terlaksana' => 'Terlaksana',
      'tidak_hadir_kelas' => 'Tidak Hadir di Kelas',
      _ => 'Belum Terlaksana',
    };
  }

  String _fallbackStatusText(String status, Map<String, dynamic> item) {
    final w = item['waktu_scan']?.toString();
    return switch (status) {
      'hadir' => 'Sudah tercatat hadir pukul ${w ?? '-'}',
      'tidak_hadir' => 'Sesi telah berakhir dan belum tercatat presensi.',
      'halangan' => 'Presensi sholat dinonaktifkan karena tercatat halangan.',
      'libur' => 'Hari ini libur / dikecualikan.',
      'belum_mulai' => 'Sesi belum dimulai (mulai pukul ${item['mulai'] ?? '-'}).',
      'nonaktif' => 'Sesi ini sedang dinonaktifkan atau dikecualikan.',
      _ => 'Status sesi belum tersedia.',
    };
  }

  Color _statusColor(String status) {
    return switch (status) {
      'hadir' => AppTheme.emerald,
      'aktif' => AppTheme.secondary,
      'halangan' => const Color(0xFF7C3AED),
      'tidak_hadir' || 'error' => const Color(0xFFDC2626),
      _ => AppTheme.accentAmber,
    };
  }

  IconData _statusIcon(String status) {
    return switch (status) {
      'hadir' => Icons.check_circle_rounded,
      'halangan' => Icons.spa_rounded,
      'libur' => Icons.event_busy_rounded,
      'tidak_hadir' || 'error' => Icons.cancel_rounded,
      _ => Icons.schedule_rounded,
    };
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.ink,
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

class _SesiSelectorCard extends StatelessWidget {
  const _SesiSelectorCard({
    required this.kode,
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final String kode;
  final Map<String, dynamic> item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = item['label']?.toString() ?? kode;
    final mulai = item['mulai']?.toString() ?? '-';
    final selesai = item['selesai']?.toString() ?? '-';
    final status = item['status']?.toString() ?? '';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          gradient: selected ? AppTheme.sismikGradient : null,
          color: selected ? null : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? Colors.transparent : AppTheme.cardBorder,
          ),
          boxShadow: selected ? AppTheme.softShadow(AppTheme.emerald) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w800,
                    color: selected ? Colors.white : AppTheme.ink,
                  ),
                ),
                const SizedBox(width: 6),
                _SholatStatusBadge(status: status, onDark: selected),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              '$mulai – $selesai',
              style: TextStyle(
                fontSize: 10.2,
                color: selected
                    ? Colors.white.withValues(alpha: 0.9)
                    : AppTheme.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SholatStatusBadge extends StatelessWidget {
  const _SholatStatusBadge({required this.status, this.onDark = false});

  final String status;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      'aktif' => 'Aktif',
      'hadir' => 'Hadir',
      'halangan' => 'Halangan',
      'tidak_hadir' => 'Tidak Hadir',
      'libur' => 'Libur',
      'belum_mulai' => 'Belum Mulai',
      'nonaktif' => 'Nonaktif',
      _ => status,
    };
    final color = switch (status) {
      'aktif' || 'hadir' => AppTheme.emerald,
      'halangan' => const Color(0xFF7C3AED),
      'tidak_hadir' => const Color(0xFFDC2626),
      'belum_mulai' => AppTheme.primary,
      _ => AppTheme.muted,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: onDark
            ? Colors.white.withValues(alpha: 0.22)
            : color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          color: onDark ? Colors.white : color,
        ),
      ),
    );
  }
}
