import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/sismik_repository.dart';

class PetugasSholatScanScreen extends ConsumerStatefulWidget {
  const PetugasSholatScanScreen({super.key});

  @override
  ConsumerState<PetugasSholatScanScreen> createState() =>
      _PetugasSholatScanScreenState();
}

class _PetugasSholatScanScreenState
    extends ConsumerState<PetugasSholatScanScreen>
    with WidgetsBindingObserver {
  bool _checking = true;
  bool _isPetugas = false;
  String? _statusError;
  bool _processing = false;
  bool _searchingSiswa = false;
  int _tabIndex = 0; // 0: Scan QR, 1: Catat Manual, 2: Riwayat
  Map<String, dynamic> _statusData = const {};
  String? _lastResult;
  String? _lastStudentInfo;
  Color _resultColor = AppTheme.ink;
  final TextEditingController _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  MobileScannerController? _scannerController;
  bool _checkingPerm = false;
  bool _cameraPermGranted = false;
  bool _cameraPermPermanentlyDenied = false;
  int _scannerKey = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkStatus();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _isPetugas &&
        _tabIndex == 0 &&
        !_cameraPermGranted) {
      _ensureCameraPermission(requestIfNeeded: false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchCtrl.dispose();
    _scannerController?.dispose();
    _scannerController = null;
    super.dispose();
  }

  MobileScannerController _createController() {
    return MobileScannerController(
      facing: CameraFacing.back,
      detectionSpeed: DetectionSpeed.normal,
      formats: const [BarcodeFormat.qrCode],
    );
  }

  Future<void> _ensureCameraPermission({bool requestIfNeeded = true}) async {
    if (_checkingPerm) return;
    setState(() => _checkingPerm = true);
    try {
      var status = await Permission.camera.status;
      if (!status.isGranted && requestIfNeeded) {
        status = await Permission.camera.request();
      }
      if (!mounted) return;
      if (status.isGranted) {
        if (_scannerController == null) {
          _scannerController = _createController();
          _scannerKey++;
        }
        setState(() {
          _cameraPermGranted = true;
          _cameraPermPermanentlyDenied = false;
          _checkingPerm = false;
        });
      } else {
        _scannerController?.dispose();
        _scannerController = null;
        setState(() {
          _cameraPermGranted = false;
          _cameraPermPermanentlyDenied = status.isPermanentlyDenied;
          _checkingPerm = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _checkingPerm = false);
    }
  }

  Future<void> _switchTab(int index) async {
    if (_tabIndex == index) return;
    if (index != 0) {
      final ctrl = _scannerController;
      _scannerController = null;
      setState(() => _tabIndex = index);
      await ctrl?.dispose();
    } else {
      setState(() => _tabIndex = index);
      await _ensureCameraPermission();
    }
  }

  Future<void> _restartCamera() async {
    final oldCtrl = _scannerController;
    _scannerController = null;
    setState(() => _checkingPerm = true);
    await oldCtrl?.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    _checkingPerm = false;
    await _ensureCameraPermission();
  }

  Future<void> _checkStatus({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _checking = true;
        _statusError = null;
      });
    }
    try {
      final res =
          await ref.read(sismikRepositoryProvider).fetchPetugasSholatStatus();
      if (!mounted) return;
      final isPetugas = res['is_petugas'] == true;
      setState(() {
        _statusData = res;
        _isPetugas = isPetugas;
        _statusError = null;
        _checking = false;
      });
      if (isPetugas && _tabIndex == 0 && _scannerController == null) {
        await _ensureCameraPermission();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        if (!_isPetugas) {
          _statusError =
              'Gagal memuat status petugas ($e). Hubungkan internet sekali atau coba muat ulang.';
        } else {
          _lastResult = e.toString();
          _resultColor = const Color(0xFFDC2626);
        }
      });
    }
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_processing) return;
    final code = capture.barcodes.firstOrNull?.rawValue;
    if (code == null || code.isEmpty) return;

    setState(() => _processing = true);
    try {
      final res =
          await ref.read(sismikRepositoryProvider).prosesScanSholat(code);
      if (!mounted) return;
      final st = res['status']?.toString() ?? '';
      final siswa = res['siswa'] as Map<String, dynamic>?;
      setState(() {
        _lastResult = res['pesan']?.toString() ?? 'Scan selesai';
        _lastStudentInfo = siswa != null
            ? '${siswa['nama'] ?? '-'} (${siswa['rombel'] ?? '-'}) · ${res['sesi_label'] ?? ''}'
            : null;
        _resultColor = (st == 'ok' || st == 'sukses')
            ? AppTheme.emerald
            : (st == 'duplikat'
                ? AppTheme.accentAmber
                : const Color(0xFFDC2626));
      });
      if (st == 'ok' || st == 'sukses') {
        _checkStatus(silent: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _lastResult = e.toString();
        _lastStudentInfo = null;
        _resultColor = const Color(0xFFDC2626);
      });
    } finally {
      await Future<void>.delayed(const Duration(seconds: 2));
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _searchSiswa() async {
    final q = _searchCtrl.text.trim();
    if (q.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ketik minimal 2 huruf nama/NISN siswa.')),
      );
      return;
    }
    setState(() => _searchingSiswa = true);
    try {
      final list = await ref.read(sismikRepositoryProvider).cariSiswaSholat(q);
      if (!mounted) return;
      setState(() {
        _searchResults = list;
        _searchingSiswa = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _searchingSiswa = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal mencari siswa: $e')));
    }
  }

  Future<void> _catatManual(Map<String, dynamic> siswa) async {
    final sesiInfo = (_statusData['sesi_info'] as Map<String, dynamic>?) ??
        const <String, dynamic>{};
    final isPutri = siswa['putri'] == true ||
        (siswa['jk']?.toString().toLowerCase().startsWith('p') ?? false);
    final isJumat = _statusData['is_jumat'] == true;

    final options = <AuroraPickerOption<String>>[];
    for (final entry in sesiInfo.entries) {
      final k = entry.key;
      final info = entry.value as Map<String, dynamic>;
      if (k == 'halangan' && !isPutri) continue;
      if (k == 'jumat' && (isPutri || !isJumat)) continue;
      if (k == 'dzuhur' && !isPutri && isJumat) continue;
      options.add(
        AuroraPickerOption<String>(
          value: k,
          label: info['label']?.toString() ?? k,
          subtitle:
              '${info['jam_mulai'] ?? '-'} – ${info['jam_selesai'] ?? '-'}',
          badge: _statusSesiLabel(info['status']?.toString() ?? ''),
          icon: k == 'halangan' ? Icons.spa_rounded : Icons.mosque_rounded,
        ),
      );
    }

    if (options.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada sesi sholat yang berlaku untuk siswa ini hari ini.')),
      );
      return;
    }

    final chosen = await showAuroraOptionPickerModal<String>(
      context: context,
      title: 'Catat Presensi Sholat Manual',
      subtitle: '${siswa['nama'] ?? '-'} · ${siswa['rombel'] ?? '-'}',
      options: options,
      headerIcon: Icons.edit_note_rounded,
      accentColor: AppTheme.emerald,
      searchable: false,
    );
    if (chosen == null || !mounted) return;

    final siswaId = (siswa['id'] as num?)?.toInt() ?? 0;
    try {
      final res = await ref
          .read(sismikRepositoryProvider)
          .catatManualSholat(siswaId: siswaId, sesi: chosen);
      if (!mounted) return;
      final ok = res['status'] == 'ok';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['pesan']?.toString() ?? 'Pencatatan selesai.'),
          backgroundColor: ok ? AppTheme.emerald : AppTheme.accentAmber,
        ),
      );
      if (ok) {
        await _checkStatus(silent: true);
        await _searchSiswa();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal mencatat: $e')));
    }
  }

  String _statusSesiLabel(String st) {
    return switch (st) {
      'aktif' => 'Aktif',
      'toleransi' => 'Toleransi',
      'belum_mulai' => 'Belum Mulai',
      'selesai' => 'Selesai',
      'libur' => 'Libur',
      'nonaktif' => 'Nonaktif',
      _ => st,
    };
  }

  @override
  Widget build(BuildContext context) {
    final sesiInfo = (_statusData['sesi_info'] as Map<String, dynamic>?) ??
        const <String, dynamic>{};
    final libur = _statusData['libur']?.toString();
    final hariLabel = _statusData['hari_ini_label']?.toString() ?? '';
    final riwayat = (_statusData['riwayat_hari_ini'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Petugas Scan Sholat',
        subtitle: hariLabel.isNotEmpty ? hariLabel : 'Mode Petugas Presensi',
        gradient: AppTheme.sismikGradient,
        actions: [
          AuroraGlassIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh Status',
            onPressed: () => _checkStatus(silent: true),
          ),
        ],
      ),
      body: ResponsiveBodyFrame(
        child: _checking
            ? const Center(child: CircularProgressIndicator())
            : _statusError != null && !_isPetugas
                ? Padding(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          EmptyModernState(
                            icon: Icons.cloud_off_rounded,
                            title: 'Data Petugas Belum Siap',
                            subtitle: _statusError!,
                            color: AppTheme.accentAmber,
                          ),
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: () => _checkStatus(),
                            icon: const Icon(Icons.refresh_rounded, size: 17),
                            label: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    ),
                  )
                : !_isPetugas
                ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: EmptyModernState(
                      icon: Icons.admin_panel_settings_outlined,
                      title: 'Akses Khusus Petugas Presensi Sholat',
                      subtitle:
                          'Halaman ini hanya aktif untuk siswa atau guru yang ditunjuk admin sebagai petugas scan presensi sholat.',
                      color: AppTheme.accentAmber,
                    ),
                  )
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                        child: Column(
                          children: [
                            if (libur != null && libur.isNotEmpty)
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppTheme.accentAmber
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppTheme.accentAmber
                                        .withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Text(
                                  'Hari ini libur: $libur',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF92400E),
                                  ),
                                ),
                              ),
                            if (sesiInfo.isNotEmpty)
                              SizedBox(
                                height: 56,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: sesiInfo.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (_, idx) {
                                    final entry =
                                        sesiInfo.entries.elementAt(idx);
                                    final info =
                                        entry.value as Map<String, dynamic>;
                                    final st = info['status']?.toString() ?? '';
                                    final isLive =
                                        st == 'aktif' || st == 'toleransi';
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: isLive
                                              ? AppTheme.emerald
                                                  .withValues(alpha: 0.45)
                                              : AppTheme.cardBorder,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                '${info['label'] ?? entry.key}',
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppTheme.ink,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                '(${info['hadir'] ?? 0})',
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppTheme.secondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                          Text(
                                            '${info['jam_mulai'] ?? '-'}–${info['jam_selesai'] ?? '-'} · ${_statusSesiLabel(st)}',
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w600,
                                              color: isLive
                                                  ? AppTheme.emerald
                                                  : AppTheme.muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(color: AppTheme.cardBorder),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _PetugasTabBtn(
                                      label: 'Scan QR',
                                      icon: Icons.qr_code_scanner_rounded,
                                      active: _tabIndex == 0,
                                      onTap: () => _switchTab(0),
                                    ),
                                  ),
                                  Expanded(
                                    child: _PetugasTabBtn(
                                      label: 'Manual',
                                      icon: Icons.person_search_rounded,
                                      active: _tabIndex == 1,
                                      onTap: () => _switchTab(1),
                                    ),
                                  ),
                                  Expanded(
                                    child: _PetugasTabBtn(
                                      label: 'Riwayat (${riwayat.length})',
                                      icon: Icons.history_rounded,
                                      active: _tabIndex == 2,
                                      onTap: () => _switchTab(2),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: _tabIndex == 0
                            ? _buildScannerView()
                            : (_tabIndex == 1
                                ? _buildManualView()
                                : _buildRiwayatView(riwayat)),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _buildScannerView() {
    final ctrl = _scannerController;
    return Column(
      children: [
        Expanded(
          flex: 3,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            clipBehavior: Clip.antiAlias,
            child: _checkingPerm
                ? const Center(child: CircularProgressIndicator())
                : (!_cameraPermGranted || ctrl == null)
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.no_photography_rounded,
                                size: 42,
                                color: AppTheme.muted,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _cameraPermPermanentlyDenied
                                    ? 'Izin kamera ditolak permanen.\nAktifkan izin kamera melalui Pengaturan Aplikasi Android, atau gunakan tab Manual.'
                                    : 'Izin kamera diperlukan untuk memindai QR presensi sholat.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppTheme.muted,
                                ),
                              ),
                              const SizedBox(height: 14),
                              FilledButton.icon(
                                onPressed: _cameraPermPermanentlyDenied
                                    ? openAppSettings
                                    : () => _ensureCameraPermission(),
                                icon: Icon(
                                  _cameraPermPermanentlyDenied
                                      ? Icons.settings_rounded
                                      : Icons.camera_alt_rounded,
                                  size: 16,
                                ),
                                label: Text(
                                  _cameraPermPermanentlyDenied
                                      ? 'Buka Pengaturan Izin'
                                      : 'Izinkan Kamera',
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : Stack(
                        children: [
                          MobileScanner(
                            key: ValueKey('sholat_qr_$_scannerKey'),
                            controller: ctrl,
                            onDetect: _onDetect,
                            errorBuilder: (_, error) {
                              final detail = error.errorDetails?.message;
                              final isPermErr = error.errorCode ==
                                  MobileScannerErrorCode.permissionDenied;
                              return Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.videocam_off_rounded,
                                        size: 38,
                                        color: AppTheme.muted,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Kamera tidak dapat diakses (${error.errorCode.name})'
                                        '${detail != null && detail.isNotEmpty ? '\n$detail' : ''}'
                                        '\nGunakan tab Manual atau coba buka ulang kamera.',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.muted,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        alignment: WrapAlignment.center,
                                        children: [
                                          FilledButton.icon(
                                            onPressed: _restartCamera,
                                            icon: const Icon(
                                              Icons.refresh_rounded,
                                              size: 16,
                                            ),
                                            label: const Text(
                                              'Coba Buka Kamera Lagi',
                                            ),
                                          ),
                                          if (isPermErr)
                                            OutlinedButton.icon(
                                              onPressed: openAppSettings,
                                              icon: const Icon(
                                                Icons.settings_rounded,
                                                size: 16,
                                              ),
                                              label: const Text(
                                                'Buka Pengaturan',
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _ScannerOverlayBtn(
                                  icon: Icons.flash_on_rounded,
                                  tooltip: 'Lampu Kilat',
                                  onTap: () => ctrl.toggleTorch(),
                                ),
                                const SizedBox(width: 8),
                                _ScannerOverlayBtn(
                                  icon: Icons.cameraswitch_rounded,
                                  tooltip: 'Ganti Kamera',
                                  onTap: () => ctrl.switchCamera(),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_processing) const LinearProgressIndicator(),
                if (_processing) const SizedBox(height: 8),
                if (_lastStudentInfo != null) ...[
                  Text(
                    _lastStudentInfo!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                Text(
                  _lastResult ?? 'Arahkan kamera ke QR presensi sholat siswa',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: _resultColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildManualView() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: AppTheme.cardBorder),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onSubmitted: (_) => _searchSiswa(),
                  decoration: const InputDecoration(
                    hintText: 'Cari nama / NISN siswa muslim...',
                    isDense: true,
                    border: InputBorder.none,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: _searchingSiswa ? null : _searchSiswa,
                icon: const Icon(Icons.search_rounded, size: 17),
                label: const Text('Cari'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (_searchingSiswa)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_searchResults.isEmpty)
          const EmptyModernState(
            icon: Icons.person_search_rounded,
            title: 'Pencatatan Manual Siswa Muslim',
            subtitle:
                'Cari siswa untuk mencatat presensi sholat atau halangan secara manual sesuai ketentuan sesi hari ini.',
            color: AppTheme.secondary,
          )
        else
          ..._searchResults.map((s) {
            final rombel = s['rombel']?.toString() ?? '-';
            final sudah = (s['sudah'] as List? ?? const [])
                .map((e) => e.toString())
                .toList();
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.cardBorder),
              ),
              child: ListTile(
                onTap: () => _catatManual(s),
                title: Text(
                  s['nama']?.toString() ?? '-',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  'NISN ${s['nisn'] ?? '-'} · $rombel${sudah.isNotEmpty ? ' · Tercatat: ${sudah.join(", ")}' : ''}',
                  style: const TextStyle(fontSize: 11, color: AppTheme.muted),
                ),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.emerald.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Catat',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.emerald,
                    ),
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildRiwayatView(List<Map<String, dynamic>> riwayat) {
    if (riwayat.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          EmptyModernState(
            icon: Icons.history_rounded,
            title: 'Belum Ada Scan Hari Ini',
            subtitle: 'Hasil pemindaian atau input manual hari ini akan tampil di sini.',
            color: AppTheme.primary,
          ),
        ],
      );
    }
    return RefreshIndicator(
      onRefresh: _checkStatus,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
        itemCount: riwayat.length,
        itemBuilder: (_, idx) {
          final r = riwayat[idx];
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.secondary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    r['waktu']?.toString() ?? '-',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 11.5,
                      color: AppTheme.secondary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r['nama']?.toString() ?? '-',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                      Text(
                        '${r['rombel'] ?? '-'} · ${r['sesi_label'] ?? r['sesi'] ?? '-'} (${r['metode'] ?? 'qr'})',
                        style: const TextStyle(
                          fontSize: 10.8,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PetugasTabBtn extends StatelessWidget {
  const _PetugasTabBtn({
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
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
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
              size: 14,
              color: active ? Colors.white : AppTheme.muted,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : AppTheme.muted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScannerOverlayBtn extends StatelessWidget {
  const _ScannerOverlayBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(icon, size: 18, color: Colors.white),
          ),
        ),
      ),
    );
  }
}
