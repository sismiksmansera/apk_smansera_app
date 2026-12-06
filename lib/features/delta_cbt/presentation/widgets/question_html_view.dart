import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../data/delta_repository.dart';

class QuestionHtmlView extends StatefulWidget {
  const QuestionHtmlView({
    super.key,
    required this.htmlContent,
    this.minHeight = 80,
  });

  final String htmlContent;
  final double minHeight;

  @override
  State<QuestionHtmlView> createState() => _QuestionHtmlViewState();
}

class _QuestionHtmlViewState extends State<QuestionHtmlView> {
  late final WebViewController _controller;
  double _contentHeight = 120;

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
          if (h != null && h > 20 && mounted) {
            setState(() => _contentHeight = h + 12);
          }
        },
      );
    _loadHtml();
  }

  @override
  void didUpdateWidget(covariant QuestionHtmlView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.htmlContent != widget.htmlContent) {
      _loadHtml();
    }
  }

  Future<void> _loadHtml() async {
    final resolvedHtml = await _resolveOfflineImages(widget.htmlContent);
    final doc = '''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0">
  <link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/katex@0.16.11/dist/katex.min.css">
  <script defer src="https://cdn.jsdelivr.net/npm/katex@0.16.11/dist/katex.min.js"></script>
  <script defer src="https://cdn.jsdelivr.net/npm/katex@0.16.11/dist/contrib/auto-render.min.js"
    onload="try{renderMathInElement(document.body,{delimiters:[{left:'\$\$',right:'\$\$',display:true},{left:'\$',right:'\$',display:false}]});}catch(e){}notifyHeight();"></script>
  <style>
    body { margin: 0; padding: 4px 0; font-family: sans-serif; font-size: 15px; line-height: 1.55; color: #1e293b; }
    img { max-width: 100%; height: auto; border-radius: 8px; margin: 6px 0; }
    table { border-collapse: collapse; width: 100%; margin: 8px 0; }
    th, td { border: 1px solid #cbd5e1; padding: 6px; font-size: 13px; }
  </style>
</head>
<body>
  <div id="wrap">$resolvedHtml</div>
  <script>
    function notifyHeight() {
      var h = document.getElementById('wrap').scrollHeight;
      HeightChannel.postMessage(String(h));
    }
    window.addEventListener('load', notifyHeight);
    setTimeout(notifyHeight, 250);
  </script>
</body>
</html>
''';
    await _controller.loadHtmlString(doc);
  }

  Future<String> _resolveOfflineImages(String html) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final imgDir = Directory(p.join(dir.path, 'delta_exam_images'));
      final imgRegex = RegExp(r'''src=["']([^"']+)["']''', caseSensitive: false);
      var out = html;
      for (final m in imgRegex.allMatches(html)) {
        final raw = m.group(1);
        if (raw == null || raw.isEmpty || raw.startsWith('data:')) continue;
        final fullUrl = raw.startsWith('http') ? raw : '${DeltaRepository.deltaHost}$raw';
        final fileName = fullUrl.hashCode.toUnsigned(32).toRadixString(16);
        final file = File(p.join(imgDir.path, fileName));
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          final b64 = base64Encode(bytes);
          out = out.replaceAll(raw, 'data:image/png;base64,$b64');
        } else if (!raw.startsWith('http')) {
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
    return SizedBox(
      height: _contentHeight.clamp(widget.minHeight, 900),
      child: WebViewWidget(controller: _controller),
    );
  }
}
