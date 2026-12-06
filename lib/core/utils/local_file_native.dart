import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<String?> resolveCachePath(String subdir, String filename) async {
  final dir = await getApplicationDocumentsDirectory();
  final sub = Directory(p.join(dir.path, subdir));
  if (!await sub.exists()) {
    await sub.create(recursive: true);
  }
  return p.join(sub.path, filename);
}

Future<bool> cachedFileExists(String path) async {
  final f = File(path);
  return await f.exists() && await f.length() > 0;
}

Future<Uint8List?> readCachedFileBytes(String path) async {
  final f = File(path);
  if (!await f.exists()) return null;
  return f.readAsBytes();
}

Future<void> writeCachedFileBytes(String path, Uint8List bytes) async {
  await File(path).writeAsBytes(bytes, flush: true);
}
