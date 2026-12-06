import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../data/delta_repository.dart';

class TeacherOmrScanScreen extends ConsumerStatefulWidget {
  const TeacherOmrScanScreen({super.key});

  @override
  ConsumerState<TeacherOmrScanScreen> createState() => _TeacherOmrScanScreenState();
}

class _TeacherOmrScanScreenState extends ConsumerState<TeacherOmrScanScreen> {
  final _picker = ImagePicker();
  XFile? _selectedImage;
  Uint8List? _imageBytes;
  bool _uploading = false;
  Map<String, dynamic>? _result;
  String? _error;

  Future<void> _pick(ImageSource source) async {
    final file = await _picker.pickImage(source: source, imageQuality: 90);
    if (file != null) {
      final bytes = await file.readAsBytes();
      setState(() {
        _selectedImage = file;
        _imageBytes = bytes;
        _result = null;
        _error = null;
      });
    }
  }

  Future<void> _upload() async {
    if (_selectedImage == null || _imageBytes == null) return;
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      final res = await ref.read(deltaRepositoryProvider).uploadOmrScan(
            bytes: _imageBytes!,
            filename: _selectedImage!.name,
          );
      setState(() {
        _result = res;
        _uploading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _uploading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(title: 'OMR / Scan LJK Kamera', gradient: AppTheme.deltaGradient),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pick(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('Kamera'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Galeri'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_imageBytes != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                _imageBytes!,
                height: 240,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _uploading ? null : _upload,
              icon: const Icon(Icons.document_scanner_outlined),
              label: Text(_uploading ? 'Memproses LJK...' : 'Baca LJK Sekarang'),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          if (_result != null) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text('Hasil OMR:\n$_result'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
