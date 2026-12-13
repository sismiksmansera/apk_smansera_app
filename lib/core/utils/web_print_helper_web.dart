import 'dart:js_interop';

import 'package:web/web.dart' as web;

@JS('window.open')
external void _jsWindowOpen(String url, String target);

bool openExternalPrintUrl(String url) {
  _jsWindowOpen(url, '_blank');
  return true;
}

bool openHtmlPrintWindow(String html) {
  final blob = web.Blob(
    <JSAny>[html.toJS].toJS,
    web.BlobPropertyBag(type: 'text/html;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  _jsWindowOpen(url, '_blank');
  return true;
}
