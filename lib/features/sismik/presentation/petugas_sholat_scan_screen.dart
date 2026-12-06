import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../data/sismik_repository.dart';

class PetugasSholatScanScreen extends ConsumerStatefulWidget {
  const PetugasSholatScanScreen({super.key});

  @override
  ConsumerState<PetugasSholatScanScreen> createState() => _PetugasSholatScanScreenState();
}

class _PetugasSholatScanScreenState extends ConsumerState<PetugasSholatScanScreen> {
  bool _checking = true;
  bool _isPetugas = false;
  bool _processing = false;
  String? _lastResult;
  Color _resultColor = Colors.black87;

  @override
  void initState() {
    super.initState();
    _checkStatus();
  }

  Future<void> _checkStatus() async {
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchPetugasSholatStatus();
      setState(() {
        _isPetugas = res['is_petugas'] == true;
        _checking = false;
      });
    } catch (e) {
      setState(() {
        _checking = false;
        _lastResult = e.toString();
        _resultColor = Colors.red;
      });
    }
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_processing) return;
    final code = capture.barcodes.firstOrNull?.rawValue;
    if (code == null || code.isEmpty) return;

    setState(() => _processing = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).prosesScanSholat(code);
      final st = res['status']?.toString();
      setState(() {
        _lastResult = res['pesan']?.toString() ?? 'Scan selesai';
        _resultColor = st == 'ok' || st == 'sukses'
            ? Colors.green.shade800
            : (st == 'duplikat' ? Colors.orange.shade800 : Colors.red.shade800);
      });
    } catch (e) {
      setState(() {
        _lastResult = e.toString();
        _resultColor = Colors.red.shade800;
      });
    } finally {
      await Future<void>.delayed(const Duration(seconds: 2));
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(title: 'Scan QR Presensi Sholat', gradient: AppTheme.sismikGradient),
      body: _checking
          ? const Center(child: CircularProgressIndicator())
          : !_isPetugas
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Anda tidak terdaftar sebagai petugas scan presensi sholat.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      flex: 3,
                      child: MobileScanner(onDetect: _onDetect),
                    ),
                    Expanded(
                      flex: 2,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_processing) const LinearProgressIndicator(),
                              const SizedBox(height: 12),
                              Text(
                                _lastResult ?? 'Arahkan kamera ke QR presensi sholat siswa',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: _resultColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
