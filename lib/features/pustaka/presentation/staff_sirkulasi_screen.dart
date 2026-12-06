import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../data/pustaka_repository.dart';

class StaffSirkulasiScreen extends ConsumerStatefulWidget {
  const StaffSirkulasiScreen({super.key});

  @override
  ConsumerState<StaffSirkulasiScreen> createState() => _StaffSirkulasiScreenState();
}

class _StaffSirkulasiScreenState extends ConsumerState<StaffSirkulasiScreen> {
  final _anggotaCtrl = TextEditingController();
  final _barcodeCtrl = TextEditingController();
  Map<String, dynamic>? _member;
  String? _statusMsg;
  bool _busy = false;

  @override
  void dispose() {
    _anggotaCtrl.dispose();
    _barcodeCtrl.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    if (_anggotaCtrl.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final res = await ref.read(pustakaRepositoryProvider).lookupMember(_anggotaCtrl.text.trim());
      setState(() {
        _member = res['member'] as Map<String, dynamic>?;
        _statusMsg = null;
        _busy = false;
      });
    } catch (e) {
      setState(() {
        _statusMsg = e.toString();
        _busy = false;
      });
    }
  }

  Future<void> _scanBarcodeInto(TextEditingController target) async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const _BarcodeScannerModal()),
    );
    if (code != null && code.isNotEmpty) {
      target.text = code;
    }
  }

  Future<void> _borrow() async {
    if (_member == null || _barcodeCtrl.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final res = await ref.read(pustakaRepositoryProvider).borrowItem(
            memberId: (_member!['id'] as num).toInt(),
            barcode: _barcodeCtrl.text.trim(),
          );
      setState(() {
        _statusMsg = res['message']?.toString();
        _busy = false;
      });
      _barcodeCtrl.clear();
    } catch (e) {
      setState(() {
        _statusMsg = e.toString();
        _busy = false;
      });
    }
  }

  Future<void> _returnItem() async {
    if (_barcodeCtrl.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final res = await ref.read(pustakaRepositoryProvider).returnItem(
            barcode: _barcodeCtrl.text.trim(),
          );
      setState(() {
        _statusMsg = res['message']?.toString();
        _busy = false;
      });
      _barcodeCtrl.clear();
    } catch (e) {
      setState(() {
        _statusMsg = e.toString();
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(
        title: 'Sirkulasi Staf (Scan Barcode)',
        gradient: AppTheme.pustakaGradient,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _anggotaCtrl,
                  decoration: const InputDecoration(
                    labelText: 'NISN / NIP Anggota',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                onPressed: () => _scanBarcodeInto(_anggotaCtrl),
                icon: const Icon(Icons.qr_code_scanner),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _busy ? null : _lookup,
                child: const Text('Cari'),
              ),
            ],
          ),
          if (_member != null) ...[
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(_member!['nama_snapshot']?.toString() ?? '-'),
                subtitle: Text('${_member!['tipe_user']} • ${_member!['kelas_snapshot'] ?? '-'}'),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _barcodeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Barcode Eksemplar Buku',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                onPressed: () => _scanBarcodeInto(_barcodeCtrl),
                icon: const Icon(Icons.qr_code_scanner),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: (_busy || _member == null) ? null : _borrow,
                  icon: const Icon(Icons.upload_outlined),
                  label: const Text('Pinjamkan'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _returnItem,
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Kembalikan'),
                ),
              ),
            ],
          ),
          if (_statusMsg != null) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(_statusMsg!),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BarcodeScannerModal extends StatelessWidget {
  const _BarcodeScannerModal();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(title: 'Scan Barcode / QR', gradient: AppTheme.pustakaGradient),
      body: MobileScanner(
        onDetect: (capture) {
          final code = capture.barcodes.firstOrNull?.rawValue;
          if (code != null && code.isNotEmpty) {
            Navigator.of(context).pop(code);
          }
        },
      ),
    );
  }
}
