import 'dart:typed_data';

Future<String?> resolveCachePath(String subdir, String filename) async => null;

Future<bool> cachedFileExists(String path) async => false;

Future<Uint8List?> readCachedFileBytes(String path) async => null;

Future<void> writeCachedFileBytes(String path, Uint8List bytes) async {}
