import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/pustaka_repository.dart';

class EbookReaderScreen extends ConsumerStatefulWidget {
  const EbookReaderScreen({
    super.key,
    required this.assetId,
    required this.title,
  });

  final int assetId;
  final String title;

  @override
  ConsumerState<EbookReaderScreen> createState() => _EbookReaderScreenState();
}

class _EbookReaderScreenState extends ConsumerState<EbookReaderScreen> {
  final _pdfController = PdfViewerController();
  String? _pdfPath;
  Uint8List? _pdfBytes;
  String? _error;
  bool _loading = true;
  int _currentPage = 1;
  int _totalPages = 0;

  @override
  void initState() {
    super.initState();
    _prepareFile();
  }

  Future<void> _prepareFile() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(pustakaRepositoryProvider);
      if (kIsWeb) {
        final bytes = await repo.fetchPdfBytes(widget.assetId);
        if (!mounted) return;
        setState(() {
          _pdfBytes = bytes;
          _loading = false;
        });
      } else {
        final path = await repo.getOrDownloadPdfPath(widget.assetId);
        if (!mounted) return;
        setState(() {
          _pdfPath = path;
          _loading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _syncProgress(int page, int total) {
    ref.read(pustakaRepositoryProvider).syncReadingProgress(
          assetId: widget.assetId,
          halaman: page,
          totalHalaman: total,
          detik: 15,
        );
  }

  Future<void> _jumpToPage() async {
    if (_totalPages <= 0) return;
    final ctrl = TextEditingController(text: '$_currentPage');
    final target = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Loncat ke Halaman'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'Nomor halaman (1 – $_totalPages)',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final n = int.tryParse(ctrl.text.trim());
              if (n != null && n >= 1 && n <= _totalPages) {
                Navigator.pop(ctx, n);
              }
            },
            child: const Text('Buka'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (target != null) {
      await _pdfController.goToPage(pageNumber: target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final params = PdfViewerParams(
      onPageChanged: (pageNumber) {
        final page = pageNumber ?? 1;
        final total = _pdfController.pageCount;
        if (!mounted) return;
        setState(() {
          _currentPage = page;
          _totalPages = total;
        });
        _syncProgress(page, total);
      },
    );

    return Scaffold(
      backgroundColor: const Color(0xFFE2E8F0),
      appBar: AuroraGlassAppBar(
        title: widget.title,
        subtitle: _totalPages > 0
            ? 'Halaman $_currentPage dari $_totalPages'
            : 'Pembaca E-Book PDF',
        gradient: AppTheme.pustakaGradient,
        actions: [
          if (!_loading && _error == null)
            IconButton(
              tooltip: 'Muat Ulang',
              onPressed: _prepareFile,
              icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            ),
        ],
      ),
      body: _loading
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text(
                    'Memuat dokumen E-Book...',
                    style: TextStyle(color: AppTheme.muted, fontSize: 13),
                  ),
                ],
              ),
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Icon(
                            Icons.picture_as_pdf_outlined,
                            color: Color(0xFFDC2626),
                            size: 32,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Gagal Membuka E-Book',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.muted,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _prepareFile,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: kIsWeb
                          ? PdfViewer.data(
                              _pdfBytes!,
                              sourceName: 'asset_${widget.assetId}.pdf',
                              controller: _pdfController,
                              params: params,
                            )
                          : PdfViewer.file(
                              _pdfPath!,
                              controller: _pdfController,
                              params: params,
                            ),
                    ),
                    _buildBottomControls(),
                  ],
                ),
    );
  }

  Widget _buildBottomControls() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppTheme.cardBorder)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            IconButton(
              tooltip: 'Halaman Sebelumnya',
              onPressed: _currentPage > 1
                  ? () => _pdfController.goToPage(pageNumber: _currentPage - 1)
                  : null,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: _jumpToPage,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.cardBorder),
                  ),
                  child: Text(
                    _totalPages > 0
                        ? 'Hal $_currentPage / $_totalPages'
                        : 'Memuat...',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Halaman Berikutnya',
              onPressed: (_totalPages > 0 && _currentPage < _totalPages)
                  ? () => _pdfController.goToPage(pageNumber: _currentPage + 1)
                  : null,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Perkecil',
              onPressed: () => _pdfController.zoomDown(),
              icon: const Icon(Icons.zoom_out_rounded, size: 20),
            ),
            IconButton(
              tooltip: 'Perbesar',
              onPressed: () => _pdfController.zoomUp(),
              icon: const Icon(Icons.zoom_in_rounded, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}
