import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../data/sismik_repository.dart';

class SiswaSholatQrScreen extends ConsumerStatefulWidget {
  const SiswaSholatQrScreen({super.key});

  @override
  ConsumerState<SiswaSholatQrScreen> createState() => _SiswaSholatQrScreenState();
}

class _SiswaSholatQrScreenState extends ConsumerState<SiswaSholatQrScreen> {
  String _selectedSesi = 'dzuhur';
  Map<String, dynamic>? _tokenData;
  String? _error;
  bool _loading = false;

  static const _sesiOptions = [
    ('duha', 'Duha'),
    ('dzuhur', 'Dzuhur'),
    ('jumat', "Jum'at"),
    ('halangan', 'Halangan'),
  ];

  @override
  void initState() {
    super.initState();
    _loadToken();
  }

  Future<void> _loadToken() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ref.read(sismikRepositoryProvider).fetchSholatToken(_selectedSesi);
      setState(() {
        _tokenData = data;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _tokenData?['status']?.toString();
    final qr = _tokenData?['qr']?.toString();
    final pesan = _tokenData?['pesan']?.toString();

    return Scaffold(
      appBar: const AuroraGlassAppBar(title: 'QR Presensi Sholat', gradient: AppTheme.sismikGradient),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            children: _sesiOptions
                .map(
                  (opt) => ChoiceChip(
                    label: Text(opt.$2),
                    selected: _selectedSesi == opt.$1,
                    onSelected: (_) {
                      setState(() => _selectedSesi = opt.$1);
                      _loadToken();
                    },
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 20),
          if (_loading)
            const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
          else if (_error != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            )
          else if (status == 'aktif' && qr != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    QrImageView(
                      data: qr,
                      version: QrVersions.auto,
                      size: 220,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Tunjukkan QR ke petugas scan\nSesi berakhir pukul ${_tokenData?['sesi_selesai'] ?? '-'}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _loadToken,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Perbarui QR'),
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      status == 'hadir' ? Icons.check_circle : Icons.info_outline,
                      size: 48,
                      color: status == 'hadir' ? Colors.green : Colors.orange,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      pesan ?? 'Status sesi belum tersedia.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: _loadToken, child: const Text('Muat Ulang')),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
