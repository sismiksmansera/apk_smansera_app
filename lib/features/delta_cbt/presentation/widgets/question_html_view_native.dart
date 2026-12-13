import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../../core/utils/local_file_helper.dart';
import '../../data/delta_repository.dart';
import 'question_html_doc.dart';

class QuestionHtmlView extends StatefulWidget {
  const QuestionHtmlView({
    super.key,
    required this.htmlContent,
    this.minHeight = 40,
  });

  final String htmlContent;
  final double minHeight;

  @override
  State<QuestionHtmlView> createState() => _QuestionHtmlViewState();
}

class _QuestionHtmlViewState extends State<QuestionHtmlView> {
  late final WebViewController _controller;
  late double _contentHeight;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _contentHeight = widget.minHeight;
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..addJavaScriptChannel(
        'HeightChannel',
        onMessageReceived: (msg) {
          final h = double.tryParse(msg.message);
          if (h != null && h > 10 && mounted) {
            final target = (h + 8).clamp(widget.minHeight, 2400.0);
            if (!_ready || (_contentHeight - target).abs() > 1) {
              setState(() {
                _contentHeight = target;
                _ready = true;
              });
            }
          }
        },
      );
    _loadHtml();
  }

  @override
  void didUpdateWidget(covariant QuestionHtmlView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.htmlContent != widget.htmlContent) {
      setState(() => _ready = false);
      _loadHtml();
    }
  }

  Future<void> _loadHtml() async {
    final resolvedHtml = await _resolveOfflineImages(widget.htmlContent);
    final doc = buildQuestionHtmlDocument(resolvedHtml);
    await _controller.loadHtmlString(doc);
  }

  Future<String> _resolveOfflineImages(String html) async {
    try {
      final imgRegex = RegExp(r'''src=["']([^"']+)["']''', caseSensitive: false);
      var out = html;
      for (final m in imgRegex.allMatches(html)) {
        final raw = m.group(1);
        if (raw == null || raw.isEmpty || raw.startsWith('data:')) continue;
        final fullUrl = raw.startsWith('http')
            ? raw
            : '${DeltaRepository.deltaHost}${raw.startsWith('/') ? raw : '/$raw'}';
        final fileName = fullUrl.hashCode.toUnsigned(32).toRadixString(16);
        final path = await resolveCachePath('delta_exam_images', fileName);
        if (path != null) {
          final bytes = await readCachedFileBytes(path);
          if (bytes != null) {
            final b64 = base64Encode(bytes);
            out = out.replaceAll(raw, 'data:image/png;base64,$b64');
            continue;
          }
        }
        if (!raw.startsWith('http')) {
          out = out.replaceAll(raw, fullUrl);
        }
      }
      return out;
    } catch (_) {
      return html;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      height: _contentHeight,
      width: double.infinity,
      child: AnimatedOpacity(
        opacity: _ready ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        child: WebViewWidget(controller: _controller),
      ),
    );
  }
}
