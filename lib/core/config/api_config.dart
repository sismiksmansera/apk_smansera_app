enum BackendService { sismik, delta, pustaka }

class ApiConfig {
  static const String sismikBaseUrl = 'https://sismik.smansera.app/api';
  static String get sismikOrigin =>
      sismikBaseUrl.replaceFirst(RegExp(r'/api/?$'), '');
  static const String deltaBaseUrl = 'https://delta.smansera.app/api';
  static const String pustakaBaseUrl = 'https://pustaka.smansera.app/api';

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 25);

  static String baseUrlFor(BackendService service) {
    switch (service) {
      case BackendService.sismik:
        return sismikBaseUrl;
      case BackendService.delta:
        return deltaBaseUrl;
      case BackendService.pustaka:
        return pustakaBaseUrl;
    }
  }
}
