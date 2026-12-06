import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../../core/config/api_config.dart';
import '../../../core/database/app_database.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/sync/sync_engine.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../sismik/data/sismik_repository.dart';

class DeltaRepository {
  DeltaRepository({
    required this.offline,
    required this.clients,
    required this.db,
    required this.connectivity,
    required this.syncEngine,
  });

  final OfflineRepository offline;
  final ApiClientBundle clients;
  final AppDatabase db;
  final ConnectivityService connectivity;
  final SyncEngine syncEngine;

  static const String deltaHost = 'https://delta.smansera.app';

  // ==================== SISWA UJIAN ====================

  Future<CachedResult<Map<String, dynamic>>> fetchStudentSessions() {
    return offline.fetchJsonWithCache(
      service: BackendService.delta,
      endpoint: '/student/sessions',
      cacheKey: 'delta:student:sessions',
    );
  }

  Future<Map<String, dynamic>> verifyExamToken({
    required int sessionId,
    required String token,
  }) async {
    final resp = await clients.delta.post<Map<String, dynamic>>(
      '/student/verify-token',
      data: {'exam_session_id': sessionId, 'token': token.trim()},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> prefetchExamPacket({
    required int sessionId,
    String? sessionToken,
  }) async {
    final cacheKey = 'delta:exam:$sessionId:packet';
    final online = await connectivity.isOnline();
    if (online) {
      try {
        final resp = await clients.delta.get<Map<String, dynamic>>(
          '/student/exam/$sessionId/questions',
          options: Options(
            headers: {
              if (sessionToken != null && sessionToken.isNotEmpty)
                'x-session-token': sessionToken,
            },
          ),
        );
        final data = resp.data ?? const <String, dynamic>{};
        if (data['success'] == true) {
          await db.putCache(
            cacheKey: cacheKey,
            service: BackendService.delta.name,
            dataJson: jsonEncode(data),
          );
          await _prefetchQuestionImages(data['questions'] as List? ?? const []);
        }
        return data;
      } catch (_) {
        // Fallback ke snapshot lokal
      }
    }

    final cached = await db.getCache(cacheKey);
    if (cached != null) {
      return jsonDecode(cached.dataJson) as Map<String, dynamic>;
    }
    throw Exception('Paket soal belum diunduh dan perangkat sedang offline.');
  }

  Future<void> _prefetchQuestionImages(List<dynamic> questions) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final imgDir = Directory(p.join(dir.path, 'delta_exam_images'));
      if (!await imgDir.exists()) {
        await imgDir.create(recursive: true);
      }

      final imgRegex = RegExp(r'''src=["']([^"']+)["']''', caseSensitive: false);
      final urls = <String>{};

      for (final q in questions) {
        if (q is! Map) continue;
        final htmlSources = <String>[
          q['pertanyaan']?.toString() ?? '',
          q['soal']?.toString() ?? '',
          for (final opt in (q['options'] as List? ?? const []))
            if (opt is Map) (opt['teks_opsi']?.toString() ?? opt['teks']?.toString() ?? ''),
        ];
        for (final html in htmlSources) {
          for (final m in imgRegex.allMatches(html)) {
            final raw = m.group(1);
            if (raw != null && raw.isNotEmpty && !raw.startsWith('data:')) {
              urls.add(raw.startsWith('http') ? raw : '$deltaHost$raw');
            }
          }
        }
      }

      for (final url in urls) {
        final fileName = url.hashCode.toUnsigned(32).toRadixString(16);
        final file = File(p.join(imgDir.path, fileName));
        if (!await file.exists()) {
          try {
            await clients.delta.download(url, file.path);
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  Future<void> saveLocalExamAnswers(
    int sessionId,
    Map<int, String> answers,
    Set<int> flagged,
  ) async {
    await db.putCache(
      cacheKey: 'delta:exam:$sessionId:local_state',
      service: BackendService.delta.name,
      dataJson: jsonEncode({
        'answers': answers.map((k, v) => MapEntry(k.toString(), v)),
        'flagged': flagged.toList(),
      }),
    );
  }

  Future<({Map<int, String> answers, Set<int> flagged})> loadLocalExamAnswers(
    int sessionId,
  ) async {
    final entry = await db.getCache('delta:exam:$sessionId:local_state');
    if (entry == null) return (answers: <int, String>{}, flagged: <int>{});
    final map = jsonDecode(entry.dataJson) as Map<String, dynamic>;
    final rawAns = (map['answers'] as Map<String, dynamic>?) ?? const {};
    final answers = <int, String>{};
    for (final e in rawAns.entries) {
      final qid = int.tryParse(e.key);
      if (qid != null) answers[qid] = e.value.toString();
    }
    final flagged = ((map['flagged'] as List?) ?? const [])
        .map((e) => (e as num).toInt())
        .toSet();
    return (answers: answers, flagged: flagged);
  }

  Future<bool> saveOrQueueAnswer({
    required int sessionId,
    required int questionId,
    required String jawaban,
    bool? isFlagged,
    String? sessionToken,
  }) async {
    final online = await connectivity.isOnline();
    if (online) {
      try {
        final resp = await clients.delta.post<Map<String, dynamic>>(
          '/student/exam/$sessionId/save-answer',
          data: {'question_id': questionId, 'jawaban': jawaban},
          options: Options(
            headers: {
              if (sessionToken != null && sessionToken.isNotEmpty)
                'x-session-token': sessionToken,
            },
          ),
        );
        if (resp.data?['success'] == true) {
          return true;
        }
      } catch (_) {}
    }

    await syncEngine.enqueue(
      service: BackendService.delta,
      method: 'POST',
      endpoint: '/student/exam/$sessionId/sync-answers',
      payload: {
        'answers': [
          {
            'question_id': questionId,
            'jawaban': jawaban,
            if (isFlagged != null) 'is_flagged': isFlagged,
          }
        ],
      },
      entityKey: 'delta_answer:$sessionId:$questionId',
      priority: 1,
    );
    return false;
  }

  Future<Map<String, dynamic>> flushAndSubmitExam({
    required int sessionId,
    required Map<int, String> answers,
    required Set<int> flagged,
    String? sessionToken,
  }) async {
    final headers = <String, String>{
      if (sessionToken != null && sessionToken.isNotEmpty)
        'x-session-token': sessionToken,
    };

    final batch = <Map<String, dynamic>>[];
    final allQids = {...answers.keys, ...flagged};
    for (final qid in allQids) {
      batch.add({
        'question_id': qid,
        if (answers.containsKey(qid)) 'jawaban': answers[qid],
        'is_flagged': flagged.contains(qid),
      });
    }

    if (batch.isNotEmpty) {
      await clients.delta.post<Map<String, dynamic>>(
        '/student/exam/$sessionId/sync-answers',
        data: {'answers': batch},
        options: Options(headers: headers),
      );
    }

    final submitResp = await clients.delta.post<Map<String, dynamic>>(
      '/student/exam/$sessionId/submit',
      options: Options(headers: headers),
    );
    return submitResp.data ?? const <String, dynamic>{};
  }

  Future<void> lockStudentExam(int sessionId) async {
    try {
      await clients.delta.post('/student/exam/$sessionId/lock');
    } catch (_) {}
  }

  // ==================== LATIHAN, MODUL, AKB ====================

  Future<CachedResult<Map<String, dynamic>>> fetchLatihan(String jenis) {
    return offline.fetchJsonWithCache(
      service: BackendService.delta,
      endpoint: '/auth/guest/latihan/$jenis',
      cacheKey: 'delta:latihan:$jenis',
    );
  }

  Future<CachedResult<Map<String, dynamic>>> fetchStudentModuls() {
    return offline.fetchJsonWithCache(
      service: BackendService.delta,
      endpoint: '/student/modul',
      cacheKey: 'delta:student:modul',
    );
  }

  Future<CachedResult<Map<String, dynamic>>> fetchAkbList() {
    return offline.fetchJsonWithCache(
      service: BackendService.delta,
      endpoint: '/student/akb/sesi-waktu',
      cacheKey: 'delta:student:akb',
    );
  }

  // ==================== GURU DELTA CBT ====================

  Future<CachedResult<Map<String, dynamic>>> fetchTeacherSection(
    String endpoint,
    String cacheKey,
  ) {
    return offline.fetchJsonWithCache(
      service: BackendService.delta,
      endpoint: endpoint,
      cacheKey: cacheKey,
    );
  }

  Future<Map<String, dynamic>> uploadOmrScan({
    required String imagePath,
    int? sessionId,
  }) async {
    final formData = FormData.fromMap({
      'files': await MultipartFile.fromFile(imagePath, filename: p.basename(imagePath)),
      if (sessionId != null) 'session_id': sessionId,
    });
    final resp = await clients.delta.post<Map<String, dynamic>>(
      '/teacher/sessions/omr/baca-gambar',
      data: formData,
    );
    return resp.data ?? const <String, dynamic>{};
  }
}

final deltaRepositoryProvider = Provider<DeltaRepository>((ref) {
  return DeltaRepository(
    offline: ref.watch(offlineRepositoryProvider),
    clients: ref.watch(apiClientsProvider),
    db: ref.watch(appDatabaseProvider),
    connectivity: ref.watch(connectivityServiceProvider),
    syncEngine: ref.watch(syncEngineProvider.notifier),
  );
});
