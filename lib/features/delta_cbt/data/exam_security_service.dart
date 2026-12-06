import 'package:flutter/services.dart';

class ExamSecurityService {
  static const _channel = MethodChannel('id.sch.smansera.smansera_app/security');

  Future<void> enableSecureMode() async {
    try {
      await _channel.invokeMethod<bool>('enableSecure');
    } catch (_) {}
  }

  Future<void> disableSecureMode() async {
    try {
      await _channel.invokeMethod<bool>('disableSecure');
    } catch (_) {}
  }
}
