import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/sync/offline_repository.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../data/sismik_repository.dart';
import '../../../core/utils/app_clock.dart';

class SiswaPengaduanScreen extends ConsumerStatefulWidget {
  const SiswaPengaduanScreen({super.key});

  @override
  ConsumerState<SiswaPengaduanScreen> createState() => _SiswaPengaduanScreenState();
}

class _SiswaPengaduanScreenState extends ConsumerState<SiswaPengaduanScreen> {
  final _subyekCtrl = TextEditingController();
  final _lokasiCtrl = TextEditingController();
  final _deskripsiCtrl = TextEditingController();
  String _kategori = 'Fasilitas';
  bool _submitting = false;
  Future<CachedResult<Map<String, dynamic>>>? _listFuture;

  @override
  void initState() {
    super.initState();
    _loadList();
  }

  void _loadList() {
    _listFuture = ref.read(sismikRepositoryProvider).fetchSiswaSection(
          '/siswa/pengaduan',
          'sismik:siswa:pengaduan',
        );
  }

  @override
  void dispose() {
    _subyekCtrl.dispose();
    _lokasiCtrl.dispose();
    _deskripsiCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_subyekCtrl.text.trim().isEmpty || _deskripsiCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Subyek terlapor dan deskripsi wajib diisi.')),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).submitPengaduan(
            kategori: _kategori,
            subyekTerlapor: _subyekCtrl.text.trim(),
            tanggalKejadian: DateFormat('yyyy-MM-dd').format(AppClock.now()),
            lokasiKejadian: _lokasiCtrl.text.trim(),
            deskripsi: _deskripsiCtrl.text.trim(),
          );
      if (mounted) {
        _subyekCtrl.clear();
        _lokasiCtrl.clear();
        _deskripsiCtrl.clear();
        setState(_loadList);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.syncedImmediately
                  ? 'Pengaduan berhasil dikirim.'
                  : 'Offline: pengaduan masuk antrean sync otomatis.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _delete(int id) async {
    try {
      await ref.read(sismikRepositoryProvider).deletePengaduan(id);
      setState(_loadList);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(title: 'Pengaduan Siswa', gradient: AppTheme.sismikGradient),
      body: RefreshIndicator(
        onRefresh: () async => setState(_loadList),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Buat Pengaduan Baru',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const SizedBox(height: 12),
                    AuroraPickerField<String>(
                      label: 'Kategori Pengaduan',
                      valueText: _kategori,
                      placeholder: 'Pilih Kategori',
                      prefixIcon: Icons.category_rounded,
                      accentColor: const Color(0xFFD97706),
                      currentValue: _kategori,
                      modalTitle: 'Pilih Kategori Pengaduan',
                      searchable: false,
                      options: const [
                        'Fasilitas',
                        'Akademik',
                        'Pembelajaran',
                        'Perundungan',
                        'Lainnya',
                      ]
                          .map(
                            (e) => AuroraPickerOption<String>(
                              value: e,
                              label: e,
                              icon: Icons.label_outline_rounded,
                              accentColor: const Color(0xFFD97706),
                            ),
                          )
                          .toList(),
                      onSelected: (v) => setState(() => _kategori = v),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _subyekCtrl,
                      decoration: const InputDecoration(labelText: 'Subyek / Pihak Terlapor'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _lokasiCtrl,
                      decoration: const InputDecoration(labelText: 'Lokasi Kejadian (opsional)'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _deskripsiCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Deskripsi Pengaduan'),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _submitting ? null : _submit,
                      icon: const Icon(Icons.send_rounded),
                      label: Text(_submitting ? 'Mengirim...' : 'Kirim Pengaduan'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Riwayat Pengaduan Saya',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const SizedBox(height: 10),
            FutureBuilder<CachedResult<Map<String, dynamic>>>(
              future: _listFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Text('${snapshot.error}');
                }
                final result = snapshot.data!;
                final list = (result.data['pengaduan'] as List? ?? const [])
                    .whereType<Map<String, dynamic>>()
                    .toList();
                return Column(
                  children: [
                    OfflineSnapshotBanner(
                      fromCache: result.fromCache,
                      cachedAt: result.cachedAt,
                    ),
                    if (list.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('Belum ada riwayat pengaduan.'),
                        ),
                      )
                    else
                      ...list.map((p) {
                        final id = (p['id'] as num).toInt();
                        final status = p['status']?.toString() ?? 'Menunggu';
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            title: Text(
                              '${p['kategori'] ?? '-'} • ${p['subyek_terlapor'] ?? '-'}',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${p['deskripsi'] ?? ''}\nStatus: $status • ${p['tanggal_kejadian'] ?? ''}',
                            ),
                            isThreeLine: true,
                            trailing: status == 'Menunggu'
                                ? IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                                    onPressed: () => _delete(id),
                                  )
                                : null,
                          ),
                        );
                      }),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
