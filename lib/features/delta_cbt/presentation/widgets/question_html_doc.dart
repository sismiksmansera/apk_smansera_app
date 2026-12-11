import '../../data/delta_repository.dart';

/// Membangun dokumen HTML lengkap dengan KaTeX ($, $$, \(...\), \[...\]),
/// styling gambar/SVG/tabel responsif seperti DELTA Web, dan ResizeObserver.
String buildQuestionHtmlDocument(
  String rawHtml, {
  String? messageChannelId,
}) {
  var html = rawHtml.trim();

  // Normalisasi URL gambar relatif ke host DELTA.
  html = html.replaceAllMapped(
    RegExp(r'''(src\s*=\s*["'])(?!https?:|data:)([^"']+)(["'])''',
        caseSensitive: false),
    (m) {
      final prefix = m.group(1)!;
      final path = m.group(2)!;
      final suffix = m.group(3)!;
      final normalized = path.startsWith('/') ? path : '/$path';
      return '$prefix${DeltaRepository.deltaHost}$normalized$suffix';
    },
  );

  // Pertahankan baris baru untuk teks polos (pembahasan / soal non-HTML block).
  final hasBlockTag = RegExp(
    r'<\s*(p|div|table|ul|ol|li|br|h[1-6]|blockquote|pre)\b',
    caseSensitive: false,
  ).hasMatch(html);
  if (!hasBlockTag && html.contains('\n')) {
    html = html.replaceAll('\r\n', '\n').replaceAll('\n', '<br>');
  }

  final postHeightJs = messageChannelId != null
      ? "try{window.parent.postMessage({type:'delta_html_height',id:'$messageChannelId',height:h},'*');}catch(e){}"
      : "try{HeightChannel.postMessage(String(h));}catch(e){}";

  return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0">
  <link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/katex@0.16.11/dist/katex.min.css">
  <script src="https://cdn.jsdelivr.net/npm/katex@0.16.11/dist/katex.min.js"></script>
  <script src="https://cdn.jsdelivr.net/npm/katex@0.16.11/dist/contrib/auto-render.min.js"></script>
  <style>
    * { box-sizing: border-box; }
    html, body {
      margin: 0;
      padding: 0;
      background: transparent;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      font-size: 14.5px;
      line-height: 1.6;
      color: #0f172a;
      overflow-x: hidden;
    }
    #wrap {
      padding: 2px 0;
      word-wrap: break-word;
      overflow-wrap: break-word;
    }
    p { margin: 0 0 8px 0; }
    p:last-child { margin-bottom: 0; }
    img:not(.katex *), svg:not(.katex *) {
      max-width: 100% !important;
      height: auto !important;
      object-fit: contain;
      display: block;
      margin: 8px 0;
      border-radius: 8px;
    }
    table {
      border-collapse: collapse;
      width: 100%;
      margin: 8px 0;
      display: block;
      overflow-x: auto;
    }
    th, td {
      border: 1px solid #cbd5e1;
      padding: 6px 8px;
      font-size: 13px;
      text-align: left;
    }
    th {
      background: #f1f5f9;
      font-weight: 700;
    }
    .katex { font-size: 1.05em; }
    .katex-display {
      overflow-x: auto;
      overflow-y: hidden;
      padding: 4px 0;
      margin: 6px 0;
    }
    ul, ol { margin: 4px 0 8px 0; padding-left: 20px; }
  </style>
</head>
<body>
  <div id="wrap">$html</div>
  <script>
    function renderAllMath() {
      var wrap = document.getElementById('wrap');
      if (!wrap) return;
      if (typeof renderMathInElement === 'function') {
        try {
          renderMathInElement(wrap, {
            delimiters: [
              {left: '\$\$', right: '\$\$', display: true},
              {left: '\\\\[', right: '\\\\]', display: true},
              {left: '\\\\(', right: '\\\\)', display: false},
              {left: '\$', right: '\$', display: false}
            ],
            throwOnError: false,
            strict: false
          });
        } catch (e) {}
      }
    }
    function notifyHeight() {
      var wrap = document.getElementById('wrap');
      if (!wrap) return;
      var h = Math.ceil(wrap.getBoundingClientRect().height || wrap.scrollHeight || 40);
      $postHeightJs
    }
    renderAllMath();
    notifyHeight();
    window.addEventListener('load', function() {
      renderAllMath();
      notifyHeight();
      var imgs = document.querySelectorAll('img');
      for (var i = 0; i < imgs.length; i++) {
        imgs[i].addEventListener('load', notifyHeight);
      }
    });
    if (typeof ResizeObserver !== 'undefined') {
      new ResizeObserver(notifyHeight).observe(document.getElementById('wrap'));
    }
    setTimeout(function() { renderAllMath(); notifyHeight(); }, 180);
    setTimeout(function() { renderAllMath(); notifyHeight(); }, 600);
  </script>
</body>
</html>
''';
}
