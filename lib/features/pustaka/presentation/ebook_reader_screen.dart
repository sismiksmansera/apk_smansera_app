import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';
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
  File? _pdfFile;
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
    try {
      final file = await ref.read(pustakaRepositoryProvider).getOrDownloadPdf(widget.assetId);
      if (mounted) {
        setState(() {
          _pdfFile = file;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (_totalPages > 0)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Text('Hal $_currentPage/$_totalPages'),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!, textAlign: TextAlign.center),
                  ),
                )
              : PdfViewer.file(
                  _pdfFile!.path,
                  controller: _pdfController,
                  params: PdfViewerParams(
                    onPageChanged: (pageNumber) {
                      final page = pageNumber ?? 1;
                      final total = _pdfController.pageCount;
                      setState(() {
                        _currentPage = page;
                        _totalPages = total;
                      });
                      _syncProgress(page, total);
                    },
                  ),
                ),
    );
  }
}
