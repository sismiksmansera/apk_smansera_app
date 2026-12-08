import 'dart:js_interop';

@JS('window.open')
external void _jsWindowOpen(String url, String target);

bool openExternalPrintUrl(String url) {
  _jsWindowOpen(url, '_blank');
  return true;
}
