import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/sismik_repository.dart';

class SiswaFormulirListScreen extends ConsumerStatefulWidget {
  const SiswaFormulirListScreen({super.key});

  @override
  ConsumerState<SiswaFormulirListScreen> createState() =>
      _SiswaFormulirListScreenState();
}

class _SiswaFormulirListScreenState
    extends ConsumerState<SiswaFormulirListScreen> {
  Future<CachedResult<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref.read(sismikRepositoryProvider).fetchSiswaSection(
          '/siswa/formulir',
          'sismik:siswa:formulir',
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(title: 'Formulir Dinamis', gradient: AppTheme.sismikGradient),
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
          final list = (result.data['formulirs'] as List? ?? const [])
              .whereType<Map<String, dynamic>>()
              .toList();

          return RefreshIndicator(
            onRefresh: () async => setState(_load),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                OfflineSnapshotBanner(
                  fromCache: result.fromCache,
                  cachedAt: result.cachedAt,
                ),
                if (list.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Belum ada formulir aktif saat ini.'),
                    ),
                  )
                else
                  ...list.map((f) {
                    final slug = f['slug']?.toString() ?? '';
                    final judul = f['judul']?.toString() ?? 'Formulir';
                    final sudah = f['sudah_diisi'] == true;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Icon(
                            sudah ? Icons.check_circle : Icons.assignment_outlined,
                          ),
                        ),
                        title: Text(judul, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(sudah ? 'Sudah diisi' : 'Belum diisi'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => _SiswaFormulirFillScreen(
                              slug: slug,
                              title: judul,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SiswaFormulirFillScreen extends ConsumerStatefulWidget {
  const _SiswaFormulirFillScreen({required this.slug, required this.title});

  final String slug;
  final String title;

  @override
  ConsumerState<_SiswaFormulirFillScreen> createState() =>
      _SiswaFormulirFillScreenState();
}

class _SiswaFormulirFillScreenState
    extends ConsumerState<_SiswaFormulirFillScreen> {
  bool _loading = true;
  bool _submitting = false;
  List<Map<String, dynamic>> _questions = [];
  final Map<String, TextEditingController> _controllers = {};

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadDetail() async {
    try {
      final resp = await ref
          .read(apiClientsProvider)
          .sismik
          .get<Map<String, dynamic>>('/siswa/formulir/${widget.slug}');
      final f = (resp.data?['formulir'] as Map<String, dynamic>?) ?? const {};
      final qs = (f['pertanyaan'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      for (final q in qs) {
        final key = 'q_${q['id']}';
        _controllers[key] = TextEditingController();
      }
      if (mounted) {
        setState(() {
          _questions = qs;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      final answers = <String, dynamic>{};
      for (final e in _controllers.entries) {
        answers[e.key] = e.value.text;
      }
      final res = await ref.read(sismikRepositoryProvider).submitFormulir(
            slug: widget.slug,
            answers: answers,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.syncedImmediately
                  ? 'Formulir berhasil dikirim.'
                  : 'Offline: formulir masuk antrean sync.',
            ),
          ),
        );
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuroraGlassAppBar(title: widget.title, gradient: AppTheme.sismikGradient),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ..._questions.map((q) {
                  final key = 'q_${q['id']}';
                  final label = q['pertanyaan']?.toString() ?? 'Pertanyaan';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: TextField(
                      controller: _controllers[key],
                      decoration: InputDecoration(labelText: label),
                    ),
                  );
                }),
                FilledButton.icon(
                  onPressed: _submitting ? null : _submit,
                  icon: const Icon(Icons.send),
                  label: Text(_submitting ? 'Mengirim...' : 'Kirim Formulir'),
                ),
              ],
            ),
    );
  }
}
