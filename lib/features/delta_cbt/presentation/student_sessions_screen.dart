import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/delta_repository.dart';
import 'student_exam_runner_screen.dart';

class StudentSessionsScreen extends ConsumerStatefulWidget {
  const StudentSessionsScreen({super.key});

  @override
  ConsumerState<StudentSessionsScreen> createState() =>
      _StudentSessionsScreenState();
}

class _StudentSessionsScreenState extends ConsumerState<StudentSessionsScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref.read(deltaRepositoryProvider).fetchStudentSessions();
  }

  Future<void> _enterSession(Map<String, dynamic> session) async {
    final sessionId = (session['id'] as num).toInt();
    final title = session['nama_sesi']?.toString() ?? 'Ujian CBT';
    final status = session['pivot_status']?.toString() ?? session['status']?.toString();

    if (status == 'mengerjakan') {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => StudentExamRunnerScreen(
            sessionId: sessionId,
            title: title,
            sessionToken: session['active_session_token']?.toString(),
          ),
        ),
      );
      return;
    }

    final tokenCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Masuk: $title'),
        content: TextField(
          controller: tokenCtrl,
          decoration: const InputDecoration(labelText: 'Token Ujian'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Mulai')),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    try {
      final res = await ref.read(deltaRepositoryProvider).verifyExamToken(
            sessionId: sessionId,
            token: tokenCtrl.text,
          );
      if (res['success'] == true && mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => StudentExamRunnerScreen(
              sessionId: sessionId,
              title: title,
              sessionToken: res['active_session_token']?.toString(),
            ),
          ),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message']?.toString() ?? 'Token tidak valid')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(title: 'Sesi Ujian Delta CBT', gradient: AppTheme.deltaGradient),
      body: FutureBuilder<CachedResult<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('${snapshot.error}'));
          }
          final result = snapshot.data!;
          final activities = (result.data['activities'] as List? ?? const [])
              .whereType<Map<String, dynamic>>()
              .toList();
          final flatSessions = <Map<String, dynamic>>[];
          for (final act in activities) {
            final actName = act['nama_kegiatan']?.toString() ?? 'Ujian';
            for (final s in (act['sessions'] as List? ?? const [])) {
              if (s is Map<String, dynamic>) {
                flatSessions.add({...s, '_activity_name': actName});
              }
            }
          }
          if (flatSessions.isEmpty && result.data['sessions'] is List) {
            flatSessions.addAll(
              (result.data['sessions'] as List).whereType<Map<String, dynamic>>(),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => setState(_load),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                OfflineSnapshotBanner(
                  fromCache: result.fromCache,
                  cachedAt: result.cachedAt,
                ),
                if (flatSessions.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Belum ada sesi ujian aktif.'),
                    ),
                  )
                else
                  ...flatSessions.map(
                    (s) => Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.assignment)),
                        title: Text(
                          s['nama_sesi']?.toString() ?? 'Sesi Ujian',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${s['_activity_name'] ?? 'Ujian'} • ${s['durasi'] ?? '-'} menit • Status: ${s['pivot_status'] ?? s['status'] ?? '-'}',
                        ),
                        trailing: const Icon(Icons.play_arrow),
                        onTap: () => _enterSession(s),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
