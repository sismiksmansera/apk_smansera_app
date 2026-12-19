import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/api_config.dart';
import '../../../core/database/app_database.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/sync/sync_engine.dart';
import '../../../core/utils/local_file_helper.dart';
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
    if (kIsWeb) return;
    try {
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
        final path = await resolveCachePath('delta_exam_images', fileName);
        if (path != null && !(await cachedFileExists(path))) {
          try {
            await clients.delta.download(url, path);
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

  // ==================== GURU DELTA ====================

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
    required Uint8List bytes,
    required String filename,
    int? sessionId,
  }) async {
    return uploadOmrFiles(
      files: [(bytes: bytes, filename: filename)],
      sessionId: sessionId,
      varian: 'qr',
      asyncJob: false,
    );
  }

  Future<Map<String, dynamic>> uploadOmrFiles({
    required List<({Uint8List bytes, String filename})> files,
    String varian = 'umum',
    int? sessionId,
    bool asyncJob = true,
    Map<String, List<int>>? halamanPerFile,
    bool timpaUlang = false,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    final formData = FormData();
    for (final f in files) {
      final lower = f.filename.toLowerCase();
      final DioMediaType mediaType;
      if (lower.endsWith('.pdf')) {
        mediaType = DioMediaType('application', 'pdf');
      } else if (lower.endsWith('.png')) {
        mediaType = DioMediaType('image', 'png');
      } else if (lower.endsWith('.webp')) {
        mediaType = DioMediaType('image', 'webp');
      } else {
        mediaType = DioMediaType('image', 'jpeg');
      }
      formData.files.add(
        MapEntry(
          'files',
          MultipartFile.fromBytes(
            f.bytes,
            filename: f.filename,
            contentType: mediaType,
          ),
        ),
      );
    }
    if (halamanPerFile != null && halamanPerFile.isNotEmpty) {
      formData.fields.add(
        MapEntry('halamanPerFile', jsonEncode(halamanPerFile)),
      );
    }
    if (timpaUlang) {
      formData.fields.add(const MapEntry('timpaUlang', '1'));
    }
    final String path;
    if (varian == 'qr') {
      path = '/teacher/sessions/omr/baca-gambar';
    } else {
      path = sessionId != null
          ? '/teacher/sessions/$sessionId/omr-umum/baca-gambar'
          : '/teacher/sessions/omr-umum/baca-gambar';
    }
    final resp = await clients.delta.post<dynamic>(
      path,
      queryParameters: asyncJob ? {'async': '1'} : null,
      data: formData,
      onSendProgress: onSendProgress,
    );
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> fetchOmrJobStatus(String jobId) async {
    final resp = await clients.delta.get<dynamic>(
      '/teacher/sessions/omr/status/$jobId',
    );
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> cekIdentitasOmrUmum({
    int? sessionId,
    String? nisn,
    String? kodeSoal,
  }) async {
    final path = sessionId != null
        ? '/teacher/sessions/$sessionId/omr-umum/cek-identitas'
        : '/teacher/sessions/omr-umum/cek-identitas';
    final resp = await clients.delta.post<dynamic>(
      path,
      data: {
        if (nisn != null) 'nisn': nisn,
        if (kodeSoal != null) 'kodeSoal': kodeSoal,
      },
    );
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> fetchOmrUmumRiwayat({
    int? sessionId,
    String? status,
    String? q,
    int limit = 100,
  }) async {
    final path = sessionId != null
        ? '/teacher/sessions/$sessionId/omr-umum/riwayat'
        : '/teacher/sessions/omr-umum/riwayat';
    final resp = await clients.delta.get<dynamic>(
      path,
      queryParameters: {
        'limit': limit,
        if (status != null && status.isNotEmpty) 'status': status,
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
      },
    );
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> updateOmrUmumDraft(
    int logId,
    Map<String, dynamic> body, {
    int? sessionId,
  }) async {
    final path = sessionId != null
        ? '/teacher/sessions/$sessionId/omr-umum/riwayat/$logId'
        : '/teacher/sessions/omr-umum/riwayat/$logId';
    final resp = await clients.delta.patch<dynamic>(path, data: body);
    return safeJsonMap(resp.data);
  }

  Future<void> deleteOmrUmumLog(int logId) async {
    await clients.delta.delete<dynamic>('/teacher/sessions/omr-umum/riwayat/$logId');
  }

  Future<void> clearOmrUmumRiwayat({int? sessionId}) async {
    final path = sessionId != null
        ? '/teacher/sessions/$sessionId/omr-umum/riwayat/bersihkan'
        : '/teacher/sessions/omr-umum/riwayat/bersihkan';
    await clients.delta.delete<dynamic>(path);
  }

  Future<Map<String, dynamic>> submitOmrResults({
    required String varian,
    required List<Map<String, dynamic>> hasil,
    bool kirimSismik = false,
    String modeKonflik = 'timpa',
  }) async {
    final path = varian == 'qr'
        ? '/teacher/sessions/omr/submit'
        : '/teacher/sessions/omr-umum/submit';
    final resp = await clients.delta.post<dynamic>(
      path,
      data: {
        'hasil': hasil,
        'modeKonflik': modeKonflik,
        if (varian != 'qr') 'kirimSismik': kirimSismik,
      },
    );
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> kirimSismikUlangOmr(List<int> ids) async {
    final resp = await clients.delta.post<dynamic>(
      '/teacher/sessions/omr-umum/kirim-sismik-ulang',
      data: {'ids': ids},
    );
    return safeJsonMap(resp.data);
  }

  // ==================== BANK SOAL GURU ====================

  Future<Map<String, dynamic>> fetchBankSoal({
    int? subjectId,
    String? creator,
  }) async {
    final resp = await clients.delta.get<dynamic>(
      '/teacher/bank-soal',
      queryParameters: {
        if (subjectId != null) 'subject_id': subjectId,
        if (creator != null && creator.isNotEmpty) 'creator': creator,
      },
    );
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> fetchBankSoalUsage() async {
    final resp = await clients.delta.get<dynamic>('/teacher/bank-soal/usage');
    return safeJsonMap(resp.data);
  }

  Future<List<Map<String, dynamic>>> fetchTopicTree(int subjectId) async {
    final resp = await clients.delta.get<dynamic>(
      '/teacher/bank-soal/topic-tree',
      queryParameters: {'subject_id': subjectId},
    );
    return safeJsonMapList(resp.data);
  }

  Future<Map<String, dynamic>> createBankSoal(Map<String, dynamic> data) async {
    final resp = await clients.delta.post<dynamic>('/teacher/bank-soal', data: data);
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> updateBankSoal(int id, Map<String, dynamic> data) async {
    final resp = await clients.delta.put<dynamic>('/teacher/bank-soal/$id', data: data);
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> deleteBankSoal(int id) async {
    final resp = await clients.delta.delete<dynamic>('/teacher/bank-soal/$id');
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> fetchExamQuestions(int examId) async {
    final resp = await clients.delta.get<dynamic>('/teacher/bank-soal/$examId/questions');
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> fetchAnalisisButirKategori(int examId) async {
    final resp = await clients.delta.get<dynamic>('/teacher/bank-soal/$examId/analisis-butir');
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> fetchQuestionDetail(int questionId) async {
    final resp = await clients.delta.get<dynamic>('/teacher/bank-soal/questions/$questionId');
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> fetchQuestionAnalisis(int questionId) async {
    final resp = await clients.delta.get<dynamic>('/teacher/bank-soal/questions/$questionId/analisis');
    return safeJsonMap(resp.data);
  }

  Future<List<Map<String, dynamic>>> fetchQuestionKoreksi(int questionId) async {
    final resp = await clients.delta.get<dynamic>('/teacher/bank-soal/questions/$questionId/koreksi');
    return safeJsonMapList(resp.data is Map ? resp.data['koreksi'] : resp.data);
  }

  Future<List<Map<String, dynamic>>> submitQuestionKoreksi(
    int questionId, {
    required String catatan,
    int? examId,
  }) async {
    final resp = await clients.delta.post<dynamic>(
      '/teacher/bank-soal/questions/$questionId/koreksi',
      data: {
        'catatan': catatan,
        if (examId != null) 'exam_id': examId,
      },
    );
    return safeJsonMapList(resp.data is Map ? resp.data['koreksi'] : resp.data);
  }

  Future<void> resolveQuestionKoreksi(int koreksiId, {String? balasan}) async {
    await clients.delta.patch<dynamic>(
      '/teacher/bank-soal/koreksi/$koreksiId/selesai',
      data: {if (balasan != null && balasan.isNotEmpty) 'balasan': balasan},
    );
  }

  Future<Map<String, dynamic>> fetchKatalogPilihan(int examId) async {
    final resp = await clients.delta.get<dynamic>(
      '/teacher/bank-soal/katalog/pilihan',
      queryParameters: {'exam_id': examId},
    );
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> createQuestion(Map<String, dynamic> data) async {
    final resp = await clients.delta.post<dynamic>('/teacher/bank-soal/questions', data: data);
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> updateQuestion(int id, Map<String, dynamic> data) async {
    final resp = await clients.delta.put<dynamic>('/teacher/bank-soal/questions/$id', data: data);
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> deleteQuestion(int id, {int? examId}) async {
    final resp = await clients.delta.delete<dynamic>(
      '/teacher/bank-soal/questions/$id',
      queryParameters: {
        if (examId != null) 'exam_id': examId,
      },
    );
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> bulkDeleteQuestions(int examId, List<int> ids) async {
    final resp = await clients.delta.post<dynamic>(
      '/teacher/bank-soal/questions/bulk-delete',
      data: {'exam_id': examId, 'question_ids': ids},
    );
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> duplicateQuestion(int id) async {
    final resp = await clients.delta.post<dynamic>('/teacher/bank-soal/questions/$id/duplicate');
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> generatePembahasan(int id) async {
    final resp = await clients.delta.post<dynamic>('/teacher/bank-soal/questions/$id/generate-pembahasan');
    return safeJsonMap(resp.data);
  }

  Future<List<Map<String, dynamic>>> fetchCopySources(int examId) async {
    final resp = await clients.delta.get<dynamic>('/teacher/bank-soal/$examId/copy-questions');
    return safeJsonMapList(resp.data is Map ? resp.data['exams'] ?? resp.data['data'] : resp.data);
  }

  Future<List<Map<String, dynamic>>> fetchCopySourceQuestions(int examId, int sourceId) async {
    final resp = await clients.delta.get<dynamic>('/teacher/bank-soal/$examId/copy-questions/$sourceId');
    return safeJsonMapList(resp.data is Map ? resp.data['questions'] ?? resp.data['data'] : resp.data);
  }

  Future<Map<String, dynamic>> storeCopyQuestions(int examId, List<int> ids) async {
    final resp = await clients.delta.post<dynamic>(
      '/teacher/bank-soal/$examId/copy-questions',
      data: {'question_ids': ids},
    );
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> importQuestions({
    required int examId,
    required String format,
    required String tipe,
    required String mode,
    required Uint8List bytes,
    required String filename,
  }) async {
    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: filename),
      'exam_id': examId.toString(),
      'format': format,
      'tipe': tipe,
      'mode': mode,
    });
    final resp = await clients.delta.post<dynamic>('/teacher/bank-soal/import', data: formData);
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> importAnswerKey({
    required int examId,
    required Uint8List bytes,
    required String filename,
  }) async {
    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: filename),
      'exam_id': examId.toString(),
    });
    final resp = await clients.delta.post<dynamic>('/teacher/bank-soal/import-answer-key', data: formData);
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> uploadQuestionImage({
    required Uint8List bytes,
    required String filename,
  }) async {
    final formData = FormData.fromMap({
      'image': MultipartFile.fromBytes(bytes, filename: filename),
    });
    final resp = await clients.delta.post<dynamic>('/teacher/bank-soal/upload-image', data: formData);
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> fetchMetadataRingkasan(int examId) async {
    final resp = await clients.delta.get<dynamic>('/teacher/bank-soal/$examId/metadata-ringkasan');
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> renameMetadataBulk(
    int examId, {
    required String field,
    required dynamic dari,
    required dynamic ke,
  }) async {
    final resp = await clients.delta.patch<dynamic>(
      '/teacher/bank-soal/$examId/metadata-bulk',
      data: {'field': field, 'dari': dari, 'ke': ke},
    );
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> fetchAiFormData() async {
    final resp = await clients.delta.get<dynamic>('/teacher/bank-soal/ai/form-data');
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> generateAiQuestions(Map<String, dynamic> data) async {
    final resp = await clients.delta.post<dynamic>('/teacher/bank-soal/ai/generate', data: data);
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> storeAiQuestions(Map<String, dynamic> data) async {
    final resp = await clients.delta.post<dynamic>('/teacher/bank-soal/ai/store', data: data);
    return safeJsonMap(resp.data);
  }

  // ==================== SESI UJIAN GURU ====================

  Future<List<Map<String, dynamic>>> fetchTeacherSessions({
    String? activityId,
  }) async {
    final resp = await clients.delta.get<dynamic>(
      '/teacher/sessions',
      queryParameters: {
        if (activityId != null && activityId.isNotEmpty && activityId != 'none')
          'activity_id': activityId,
      },
    );
    return safeJsonMapList(
      resp.data is Map ? resp.data['sessions'] ?? resp.data['data'] : resp.data,
    );
  }

  Future<List<Map<String, dynamic>>> fetchTeacherActivities() async {
    final resp = await clients.delta.get<dynamic>('/teacher/sessions/activities');
    return safeJsonMapList(
      resp.data is Map ? resp.data['activities'] ?? resp.data['data'] : resp.data,
    );
  }

  Future<Map<String, dynamic>> fetchSessionCreateData() async {
    final resp = await clients.delta.get<dynamic>('/teacher/sessions/create-data');
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> fetchSessionDetail(int id) async {
    final resp = await clients.delta.get<dynamic>('/teacher/sessions/$id');
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> createSession(Map<String, dynamic> data) async {
    final resp = await clients.delta.post<dynamic>('/teacher/sessions', data: data);
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> updateSession(int id, Map<String, dynamic> data) async {
    final resp = await clients.delta.put<dynamic>('/teacher/sessions/$id', data: data);
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> copySession(int id) async {
    final resp = await clients.delta.post<dynamic>('/teacher/sessions/$id/copy');
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> toggleSessionStatus(int id) async {
    final resp = await clients.delta.post<dynamic>('/teacher/sessions/$id/toggle-status');
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> deleteSession(int id) async {
    final resp = await clients.delta.delete<dynamic>('/teacher/sessions/$id');
    return safeJsonMap(resp.data);
  }

  Future<List<Map<String, dynamic>>> fetchAllTeachers() async {
    final resp = await clients.delta.get<dynamic>('/teacher/sessions/teachers');
    return safeJsonMapList(
      resp.data is Map ? resp.data['teachers'] ?? resp.data['data'] : resp.data,
    );
  }

  Future<List<Map<String, dynamic>>> fetchSessionShares(int id) async {
    final resp = await clients.delta.get<dynamic>('/teacher/sessions/$id/shares');
    return safeJsonMapList(
      resp.data is Map ? resp.data['shares'] ?? resp.data['data'] : resp.data,
    );
  }

  Future<Map<String, dynamic>> addSessionShare(int id, String nip) async {
    final resp = await clients.delta.post<dynamic>(
      '/teacher/sessions/$id/share',
      data: {'nip': nip},
    );
    return safeJsonMap(resp.data);
  }

  Future<void> removeSessionShare(int id, String nip) async {
    await clients.delta.delete<dynamic>('/teacher/sessions/$id/share/$nip');
  }

  // ==================== MONITOR SESI & TURUNANNYA ====================

  Future<Map<String, dynamic>> fetchSessionMonitor(int id) async {
    final resp = await clients.delta.get<dynamic>('/teacher/sessions/$id/monitor');
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> postSessionAction(
    int id,
    String action, {
    int? studentId,
    Map<String, dynamic>? body,
  }) async {
    final path = studentId != null
        ? '/teacher/sessions/$id/$action/$studentId'
        : '/teacher/sessions/$id/$action';
    final resp = await clients.delta.post<dynamic>(path, data: body ?? {});
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> sendAllToSismik(
    int id,
    Map<String, dynamic> body,
  ) async {
    final resp = await clients.delta.post<dynamic>(
      '/teacher/sessions/$id/send-all-to-sismik',
      data: body,
    );
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> recalculateAllKunciTerbaru(int id) async {
    final resp = await clients.delta.post<dynamic>(
      '/teacher/sessions/$id/recalculate-all-kunci-terbaru',
      data: {},
    );
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> fetchStudentSessionDetail(
    int sessionId,
    int studentId,
  ) async {
    final resp = await clients.delta.get<dynamic>(
      '/teacher/sessions/$sessionId/student/$studentId',
    );
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> sendStudentScoreToSismik(
    int sessionId,
    int studentId,
  ) async {
    final resp = await clients.delta.post<dynamic>(
      '/teacher/sessions/$sessionId/student/$studentId/send-to-sismik',
      data: {},
    );
    return safeJsonMap(resp.data);
  }

  Future<Map<String, dynamic>> fetchAnalisisKategori(
    int sessionId, {
    String? rombel,
  }) async {
    final resp = await clients.delta.get<dynamic>(
      '/teacher/sessions/$sessionId/analisis-kategori',
      queryParameters: {
        if (rombel != null && rombel.isNotEmpty && rombel != 'semua')
          'rombel': rombel,
      },
    );
    return safeJsonMap(resp.data);
  }

  Future<List<Map<String, dynamic>>> fetchAnalisisKategoriDetail(
    int sessionId,
    int examId, {
    String? rombel,
  }) async {
    final resp = await clients.delta.get<dynamic>(
      '/teacher/sessions/$sessionId/analisis-kategori/$examId',
      queryParameters: {
        if (rombel != null && rombel.isNotEmpty && rombel != 'semua')
          'rombel': rombel,
      },
    );
    return safeJsonMapList(resp.data);
  }

  Future<List<Map<String, dynamic>>> fetchAnalisisSoalSiswa(
    int sessionId,
    int questionId, {
    String? rombel,
  }) async {
    final resp = await clients.delta.get<dynamic>(
      '/teacher/sessions/$sessionId/analisis-soal/$questionId/siswa',
      queryParameters: {
        if (rombel != null && rombel.isNotEmpty && rombel != 'semua')
          'rombel': rombel,
      },
    );
    return safeJsonMapList(resp.data);
  }

  Future<Uint8List> downloadSessionResultsExcel(int sessionId) async {
    final resp = await clients.delta.get<List<int>>(
      '/teacher/sessions/$sessionId/export-results',
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(resp.data ?? const []);
  }

  // ==================== LATIHAN HARIAN SISWA ====================

  Future<CachedResult<Map<String, dynamic>>> fetchLatihanTree({
    String apiPath = '/auth/guest/latihan/harian',
  }) {
    return offline.fetchJsonWithCache(
      service: BackendService.delta,
      endpoint: apiPath,
      cacheKey: 'delta:latihan:tree:$apiPath',
    );
  }

  Future<Map<String, dynamic>> fetchLatihanSessionDetail(
    int sessionId, {
    String apiPath = '/auth/guest/latihan/harian',
  }) async {
    final res = await offline.fetchJsonWithCache(
      service: BackendService.delta,
      endpoint: '$apiPath/$sessionId',
      cacheKey: 'delta:latihan:detail:$sessionId',
    );
    return res.data;
  }

  Future<List<Map<String, dynamic>>> fetchLatihanExamQuestions({
    required int examId,
    required int sessionId,
  }) async {
    final res = await offline.fetchJsonWithCache(
      service: BackendService.delta,
      endpoint: '/auth/guest/exam-questions/$examId',
      cacheKey: 'delta:latihan:q:$sessionId:$examId',
      queryParameters: {'session_id': sessionId},
    );
    return safeJsonMapList(res.data['questions']);
  }

  Future<List<Map<String, dynamic>>> fetchLatihanKlaim(int sessionId) async {
    final resp = await clients.delta.get<Map<String, dynamic>>(
      '/auth/latihan/klaim',
      queryParameters: {'session_id': sessionId},
    );
    final data = resp.data ?? const <String, dynamic>{};
    if (data['success'] == true) {
      return safeJsonMapList(data['klaim']);
    }
    return const [];
  }

  Future<Map<String, dynamic>> submitLatihanKlaim({
    required int sessionId,
    required int questionId,
    required String jenis,
    required String alasan,
    required String pertanyaanSnapshot,
    required String jawabanSiswaSnapshot,
  }) async {
    final resp = await clients.delta.post<Map<String, dynamic>>(
      '/auth/latihan/klaim',
      data: {
        'session_id': sessionId,
        'question_id': questionId,
        'jenis': jenis,
        'alasan': alasan,
        'pertanyaan_snapshot': pertanyaanSnapshot,
        'jawaban_siswa_snapshot': jawabanSiswaSnapshot,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchLatihanModul(
    int moduleId, {
    String apiPath = '/auth/guest/latihan/harian',
  }) async {
    final res = await offline.fetchJsonWithCache(
      service: BackendService.delta,
      endpoint: '$apiPath/modul/$moduleId',
      cacheKey: 'delta:latihan:modul:$moduleId',
    );
    return res.data;
  }

  // ==================== STUDENT AKB ====================

  Future<CachedResult<Map<String, dynamic>>> fetchAkbRekap() async {
    return offline.fetchJsonWithCache(
      service: BackendService.delta,
      endpoint: '/student/akb/rekap',
      cacheKey: 'delta:student:akb:rekap',
    );
  }

  Future<CachedResult<Map<String, dynamic>>> fetchAkbSesiWaktu() async {
    return offline.fetchJsonWithCache(
      service: BackendService.delta,
      endpoint: '/student/akb/sesi-waktu',
      cacheKey: 'delta:student:akb:sesi-waktu',
    );
  }

  Future<Map<String, dynamic>> verifyAkbToken(int waktuId, String token) async {
    final resp = await clients.delta.post<Map<String, dynamic>>(
      '/student/akb/sesi-waktu/$waktuId/token',
      data: {'token': token},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchAkbSesiSoal(int sesiWaktuId) async {
    final resp = await clients.delta.get<Map<String, dynamic>>(
      '/student/akb/sesi',
      queryParameters: {'sesi_waktu_id': sesiWaktuId},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> startAkbPercobaan({
    required int sesiSoalId,
    required int sesiWaktuId,
  }) async {
    final resp = await clients.delta.post<Map<String, dynamic>>(
      '/student/akb/sesi/$sesiSoalId/mulai',
      data: {'sesi_waktu_id': sesiWaktuId},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchAkbSoal(int percobaanId) async {
    final resp = await clients.delta.get<Map<String, dynamic>>(
      '/student/akb/percobaan/$percobaanId/soal',
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> saveAkbJawaban({
    required int percobaanId,
    required int questionId,
    required String jawaban,
  }) async {
    final resp = await clients.delta.post<Map<String, dynamic>>(
      '/student/akb/percobaan/$percobaanId/jawab',
      data: {'question_id': questionId, 'jawaban': jawaban},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> toggleAkbRagu({
    required int percobaanId,
    required int questionId,
  }) async {
    final resp = await clients.delta.post<Map<String, dynamic>>(
      '/student/akb/percobaan/$percobaanId/ragu',
      data: {'question_id': questionId},
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> submitAkbPercobaan(int percobaanId) async {
    final resp = await clients.delta.post<Map<String, dynamic>>(
      '/student/akb/percobaan/$percobaanId/kumpulkan',
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchAkbStatus(int percobaanId) async {
    final resp = await clients.delta.get<Map<String, dynamic>>(
      '/student/akb/percobaan/$percobaanId/status',
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchAkbHasil(int percobaanId) async {
    final resp = await clients.delta.get<Map<String, dynamic>>(
      '/student/akb/percobaan/$percobaanId/hasil',
    );
    return resp.data ?? const <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> fetchAkbKlaim(int percobaanId) async {
    final resp = await clients.delta.get<Map<String, dynamic>>(
      '/student/akb/percobaan/$percobaanId/klaim',
    );
    final data = resp.data ?? const <String, dynamic>{};
    if (data['success'] == true) {
      return safeJsonMapList(data['klaim']);
    }
    return const [];
  }

  Future<Map<String, dynamic>> submitAkbKlaim({
    required int percobaanId,
    required int questionId,
    required String jenis,
    required String alasan,
  }) async {
    final resp = await clients.delta.post<Map<String, dynamic>>(
      '/student/akb/percobaan/$percobaanId/klaim',
      data: {
        'question_id': questionId,
        'jenis': jenis,
        'alasan': alasan,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  // ==================== HASIL ASESMEN PERIODIK SISWA ====================

  Future<CachedResult<Map<String, dynamic>>> fetchStudentPeriodicResults() async {
    try {
      final resp = await clients.delta.get<Map<String, dynamic>>(
        '/student/periodic-results',
      );
      final data = resp.data ?? const <String, dynamic>{};
      return CachedResult(data: data, fromCache: false);
    } on DioException {
      // Fallback ke data nilai_asesmen_sekolah di SISMIK jika delta_backend
      // belum ter-update (404) atau sedang offline.
      final sismikRes = await offline.fetchJsonWithCache(
        service: BackendService.sismik,
        endpoint: '/siswa/nilai',
        cacheKey: 'sismik:siswa:nilai',
      );
      return CachedResult(
        data: _transformSismikAsesmenToPeriodic(sismikRes.data),
        fromCache: sismikRes.fromCache,
        cachedAt: sismikRes.cachedAt,
      );
    }
  }

  Map<String, dynamic> _transformSismikAsesmenToPeriodic(
    Map<String, dynamic> sismikRaw,
  ) {
    final root = safeJsonMap(sismikRaw['data'] ?? sismikRaw);
    final byMapel = safeJsonMapList(root['nilai_asesmen_sekolah']);
    final grouped = <String, Map<String, dynamic>>{};

    double totalSkor = 0;
    int totalSesi = 0;
    int totalLulus = 0;

    for (final m in byMapel) {
      final mapel = m['mata_pelajaran']?.toString() ?? '-';
      final asesmenList = safeJsonMapList(m['asesmen']);
      for (final a in asesmenList) {
        final jenis = a['jenis_asesmen']?.toString() ?? 'Asesmen Periodik';
        final namaKegiatan =
            (a['nama_kegiatan']?.toString().trim().isNotEmpty ?? false)
                ? a['nama_kegiatan'].toString().trim()
                : jenis;
        final semester = a['semester']?.toString() ?? '-';
        final tp = a['tahun_pelajaran']?.toString() ?? '-';
        final key = '$namaKegiatan|$tp|$semester';

        final act = grouped.putIfAbsent(key, () {
          return {
            'activity_id': key.hashCode,
            'nama_kegiatan': namaKegiatan,
            'jenis_ujian': jenis,
            'semester': semester,
            'tahun_pelajaran': tp,
            'sessions': <Map<String, dynamic>>[],
          };
        });

        final nilai = (a['nilai'] is num)
            ? (a['nilai'] as num).toDouble()
            : double.tryParse(a['nilai']?.toString() ?? '0') ?? 0.0;
        totalSesi += 1;
        totalSkor += nilai;
        final lulus = nilai >= 75;
        if (lulus) totalLulus += 1;

        (act['sessions'] as List<Map<String, dynamic>>).add({
          'session_id': safeJsonInt(a['id']),
          'nama_sesi': namaKegiatan,
          'mata_pelajaran': mapel,
          'mode': 'online',
          'show_result': true,
          'show_answer_detail': false,
          'total_soal': 0,
          'dijawab': 0,
          'skor': nilai,
          'lulus': lulus,
        });
      }
    }

    final activities = grouped.values.toList();
    return {
      'success': true,
      'ringkasan': {
        'total_kegiatan': activities.length,
        'total_sesi': totalSesi,
        'total_lulus': totalLulus,
        'rata_rata': totalSesi > 0
            ? double.parse((totalSkor / totalSesi).toStringAsFixed(2))
            : 0,
      },
      'data': activities,
    };
  }

  Future<Map<String, dynamic>> fetchStudentAnswerDetail(int sessionId) async {
    final resp = await clients.delta.get<Map<String, dynamic>>(
      '/student/exam/$sessionId/answer-detail',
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
