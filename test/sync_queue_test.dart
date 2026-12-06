import 'dart:convert';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smansera_app/core/database/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('sync queue stores and orders pending items by priority and creation', () async {
    await db.enqueueSync(
      clientUuid: 'uuid-low-prio',
      service: 'pustaka',
      method: 'POST',
      endpoint: '/digital/1/progres',
      payloadJson: jsonEncode({'halaman': 3}),
      priority: 20,
    );

    await db.enqueueSync(
      clientUuid: 'uuid-high-prio',
      service: 'delta',
      method: 'POST',
      endpoint: '/student/exam/1/save-answer',
      payloadJson: jsonEncode({'question_id': 9, 'jawaban': 'A'}),
      priority: 1,
    );

    final pending = await db.getPendingQueue();
    expect(pending.length, 2);
    expect(pending.first.clientUuid, 'uuid-high-prio');
    expect(pending.last.clientUuid, 'uuid-low-prio');

    await db.markSyncedAndDelete(pending.first.id);
    final remaining = await db.getPendingQueue();
    expect(remaining.length, 1);
    expect(remaining.first.clientUuid, 'uuid-low-prio');
  });

  test('local cache upsert and read works offline', () async {
    await db.putCache(
      cacheKey: 'sismik:siswa:dashboard',
      service: 'sismik',
      dataJson: jsonEncode({'nama': 'Siswa Uji'}),
    );

    final entry = await db.getCache('sismik:siswa:dashboard');
    expect(entry, isNotNull);
    expect(jsonDecode(entry!.dataJson)['nama'], 'Siswa Uji');
  });
}
