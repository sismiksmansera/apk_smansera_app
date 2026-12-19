import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../../../core/widgets/offline_snapshot_banner.dart';
import '../../sismik/data/sismik_repository.dart';
import '../../sismik/presentation/guru_bk_widgets.dart';
import '../data/delta_repository.dart';
import 'student_akb_exam_screen.dart';

class StudentAkbScreen extends ConsumerStatefulWidget {
  const StudentAkbScreen({super.key});

  @override
  ConsumerState<StudentAkbScreen> createState() => _StudentAkbScreenState();
}

class _StudentAkbScreenState extends ConsumerState<StudentAkbScreen> {
  int _tab = 1; // 0 = Sesi Aktif, 1 = Rekap & Hasil (default untuk Hasil AKB)
  bool _loading = true;
  String? _error;

  bool _sesiCached = false;
  DateTime? _sesiCachedAt;
  List<Map<String, dynamic>> _sesiWaktu = const [];

  bool _rekapCached = false;
  DateTime? _rekapCachedAt;
  Map<String, dynamic> _ringkasan = const {};
  List<Map<String, dynamic>> _mapel = const [];

  final Set<int> _expandedMapel = {};
  final Set<int> _expandedSesi = {};

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(deltaRepositoryProvider);
      final results = await Future.wait([
        repo.fetchAkbSesiWaktu(),
        repo.fetchAkbRekap(),
      ]);
      final sesiRes = results[0];
      final rekapRes = results[1];

      final rekapData = safeJsonMap(rekapRes.data['data'] ?? rekapRes.data);
      final mapelList = safeJsonMapList(rekapData['mapel']);

      if (!mounted) return;
      setState(() {
        _sesiCached = sesiRes.fromCache;
        _sesiCachedAt = sesiRes.cachedAt;
        _sesiWaktu = safeJsonMapList(sesiRes.data['data']);

        _rekapCached = rekapRes.fromCache;
        _rekapCachedAt = rekapRes.cachedAt;
        _ringkasan = safeJsonMap(rekapData['ringkasan']);
        _mapel = mapelList;
        if (_expandedMapel.isEmpty && mapelList.isNotEmpty) {
          _expandedMapel.add(safeJsonInt(mapelList.first['subject_id']));
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  String _fmtDateTime(dynamic raw) {
    if (raw == null) return '-';
    final dt = DateTime.tryParse(raw.toString())?.toLocal();
    if (dt == null) return raw.toString();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${months[dt.month - 1]} ${dt.year} $hh:$mm';
  }

  Future<void> _openSesiWaktu(Map<String, dynamic> waktu) async {
    final waktuId = safeJsonInt(waktu['id']);
    var verified = waktu['sudah_verifikasi'] == true;

    if (!verified) {
      final tokenCtrl = TextEditingController();
      bool verifying = false;
      String? tokenErr;

      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Text('Masukkan Token Sesi'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  waktu['nama']?.toString() ?? 'Sesi AKB',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: tokenCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: 'Token Pengawas',
                    hintText: 'Contoh: AKB2026',
                    errorText: tokenErr,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: verifying ? null : () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: verifying
                    ? null
                    : () async {
                        final t = tokenCtrl.text.trim();
                        if (t.isEmpty) {
                          setDialogState(
                              () => tokenErr = 'Token wajib diisi.');
                          return;
                        }
                        setDialogState(() {
                          verifying = true;
                          tokenErr = null;
                        });
                        try {
                          final res = await ref
                              .read(deltaRepositoryProvider)
                              .verifyAkbToken(waktuId, t);
                          if (!ctx.mounted) return;
                          if (res['success'] == true) {
                            Navigator.pop(ctx, true);
                          } else {
                            setDialogState(() {
                              verifying = false;
                              tokenErr = res['message']?.toString() ??
                                  'Token tidak valid.';
                            });
                          }
                        } catch (e) {
                          if (!ctx.mounted) return;
                          setDialogState(() {
                            verifying = false;
                            tokenErr = e.toString();
                          });
                        }
                      },
                child: Text(verifying ? 'Memeriksa...' : 'Masuk Sesi'),
              ),
            ],
          ),
        ),
      );
      tokenCtrl.dispose();
      if (ok != true) return;
      verified = true;
    }

    if (!mounted || !verified) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _StudentAkbSesiListScreen(waktu: waktu),
      ),
    );
    _loadAll();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surface,
      appBar: AuroraGlassAppBar(
        title: 'Hasil AKB',
        subtitle: 'Rekap kompetensi & sesi aktif AKB',
        actions: [
          IconButton(
            onPressed: _loadAll,
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.black12),
              ),
              child: Row(
                children: [
                  _buildTabButton(
                    index: 0,
                    label: 'Sesi Aktif',
                    badge: _sesiWaktu.isNotEmpty ? '${_sesiWaktu.length}' : null,
                    icon: Icons.play_circle_outline_rounded,
                  ),
                  _buildTabButton(
                    index: 1,
                    label: 'Rekap & Hasil',
                    icon: Icons.analytics_outlined,
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: _loadAll,
                                child: const Text('Coba Lagi'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadAll,
                        child: _tab == 0 ? _buildSesiTab() : _buildRekapTab(),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabButton({
    required int index,
    required String label,
    required IconData icon,
    String? badge,
  }) {
    final active = _tab == index;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _tab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? AppTheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: active ? Colors.white : AppTheme.muted,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: active ? Colors.white : AppTheme.muted,
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: active
                        ? Colors.white.withValues(alpha: 0.25)
                        : AppTheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: active ? Colors.white : AppTheme.primary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSesiTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      children: [
        if (_sesiCached)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: OfflineSnapshotBanner(
              fromCache: _sesiCached,
              cachedAt: _sesiCachedAt,
            ),
          ),
        if (_sesiWaktu.isEmpty)
          ModernCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              child: Column(
                children: [
                  Icon(
                    Icons.event_available_outlined,
                    size: 46,
                    color: AppTheme.primary.withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Belum Ada Sesi AKB Aktif',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Saat jadwal Asesmen AKB dibuka oleh pengawas, sesi akan muncul di sini. Anda tetap dapat melihat hasil sebelumnya di tab Rekap & Hasil.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.muted,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          ..._sesiWaktu.map((w) {
            final verified = w['sudah_verifikasi'] == true;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ModernCard(
                onTap: () => _openSesiWaktu(w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            w['nama']?.toString() ?? 'Sesi AKB',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: verified
                                ? const Color(0xFFD1FAE5)
                                : const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            verified ? 'Terverifikasi' : 'Perlu Token',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: verified
                                  ? const Color(0xFF065F46)
                                  : const Color(0xFFB45309),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if ((w['keterangan']?.toString() ?? '').isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        w['keterangan'].toString(),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(Icons.schedule_rounded,
                            size: 14, color: AppTheme.muted),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            '${_fmtDateTime(w['waktu_mulai'])} – ${_fmtDateTime(w['waktu_selesai'])}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.muted,
                            ),
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded,
                            color: AppTheme.primary),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildRekapTab() {
    final totalSesi = safeJsonInt(_ringkasan['sesi_soal']);
    final tuntas = safeJsonInt(_ringkasan['tuntas']);
    final percobaan = safeJsonInt(_ringkasan['percobaan']);
    final rataRata = (_ringkasan['rata_rata'] ?? 0).toString();
    final totalSkor = (_ringkasan['total_skor'] ?? 0).toString();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        if (_rekapCached)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: OfflineSnapshotBanner(
              fromCache: _rekapCached,
              cachedAt: _rekapCachedAt,
            ),
          ),
        HeroAuroraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Ringkasan Capaian AKB',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _kpiBox('Sesi Tuntas', '$tuntas/$totalSesi'),
                  const SizedBox(width: 8),
                  _kpiBox('Percobaan', '$percobaan'),
                  const SizedBox(width: 8),
                  _kpiBox('Rata-Rata', rataRata),
                  const SizedBox(width: 8),
                  _kpiBox('Total Skor', totalSkor),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_mapel.isEmpty)
          const ModernCard(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  'Belum ada riwayat pengerjaan AKB.',
                  style: TextStyle(color: AppTheme.muted),
                ),
              ),
            ),
          )
        else
          ..._mapel.map((m) {
            final sid = safeJsonInt(m['subject_id']);
            final expanded = _expandedMapel.contains(sid);
            final sesiList = safeJsonMapList(m['sesi']);
            final rankRombel = m['peringkat_rombel'];
            final totalRombel = m['total_peserta_rombel'];
            final rankUmum = m['peringkat_umum'];
            final totalUmum = m['total_peserta_umum'];

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ModernCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () {
                        setState(() {
                          if (expanded) {
                            _expandedMapel.remove(sid);
                          } else {
                            _expandedMapel.add(sid);
                          }
                        });
                      },
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m['subject_name']?.toString() ??
                                      'Mata Pelajaran',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    if (rankRombel != null)
                                      _miniBadge(
                                        'Rombel #$rankRombel/$totalRombel',
                                        const Color(0xFFE0E7FF),
                                        const Color(0xFF3730A3),
                                      ),
                                    if (rankUmum != null)
                                      _miniBadge(
                                        'Umum #$rankUmum/$totalUmum',
                                        const Color(0xFFFEF3C7),
                                        const Color(0xFF92400E),
                                      ),
                                    _miniBadge(
                                      '${m['tuntas'] ?? 0}/${sesiList.length} Tuntas',
                                      const Color(0xFFD1FAE5),
                                      const Color(0xFF065F46),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            expanded
                                ? Icons.expand_less_rounded
                                : Icons.expand_more_rounded,
                            color: AppTheme.muted,
                          ),
                        ],
                      ),
                    ),
                    if (expanded) ...[
                      const Divider(height: 20),
                      ...sesiList.map((s) => _buildRekapSesiItem(s)),
                    ],
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _kpiBox(String label, String value) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _miniBadge(String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        ),
      );

  Widget _buildRekapSesiItem(Map<String, dynamic> s) {
    final sesiId = safeJsonInt(s['sesi_soal_id']);
    final terakhir = safeJsonMap(s['terakhir']);
    final percobaanList = safeJsonMapList(s['percobaan']);
    final terakhirId = safeJsonInt(terakhir['percobaan_id']);
    final tuntas = terakhir['tuntas'] == true || terakhir['tuntas'] == 1;
    final showHistory = _expandedSesi.contains(sesiId);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s['nama_sesi']?.toString() ?? 'Sesi Soal',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
              ),
              if (terakhir.isNotEmpty)
                _miniBadge(
                  tuntas ? 'Tuntas (${terakhir['skor']})' : 'Skor ${terakhir['skor']}',
                  tuntas ? const Color(0xFFD1FAE5) : const Color(0xFFFEE2E2),
                  tuntas ? const Color(0xFF065F46) : const Color(0xFF991B1B),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'KKM ${s['kkm'] ?? 0} • ${s['jumlah_percobaan'] ?? 0}x percobaan • Terbaik: ${s['skor_terbaik'] ?? 0}',
            style: const TextStyle(
              fontSize: 11.5,
              color: AppTheme.muted,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (terakhirId > 0)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              StudentAkbHasilScreen(percobaanId: terakhirId),
                        ),
                      );
                    },
                    icon: const Icon(Icons.menu_book_rounded, size: 15),
                    label: const Text(
                      'Jawaban & Pembahasan',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              if (percobaanList.length > 1) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Riwayat Percobaan',
                  onPressed: () {
                    setState(() {
                      if (showHistory) {
                        _expandedSesi.remove(sesiId);
                      } else {
                        _expandedSesi.add(sesiId);
                      }
                    });
                  },
                  icon: Icon(
                    showHistory ? Icons.history_toggle_off : Icons.history,
                    color: AppTheme.primary,
                  ),
                ),
              ],
            ],
          ),
          if (showHistory && percobaanList.isNotEmpty) ...[
            const Divider(height: 16),
            ...percobaanList.map((p) {
              final pid = safeJsonInt(p['percobaan_id']);
              final done = p['status'] == 'selesai';
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Percobaan #${p['percobaan_ke']} • Skor ${p['skor'] ?? 0}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '${p['nama_sesi_waktu'] ?? ''} • Benar ${p['benar'] ?? 0}/${p['total_soal'] ?? 0}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: done
                    ? const Icon(Icons.chevron_right_rounded, size: 18)
                    : null,
                onTap: done && pid > 0
                    ? () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                StudentAkbHasilScreen(percobaanId: pid),
                          ),
                        );
                      }
                    : null,
              );
            }),
          ],
        ],
      ),
    );
  }
}

// ============================================================================
// DAFTAR SESI SOAL DALAM SATU SESI WAKTU AKB
// ============================================================================

class _StudentAkbSesiListScreen extends ConsumerStatefulWidget {
  const _StudentAkbSesiListScreen({required this.waktu});

  final Map<String, dynamic> waktu;

  @override
  ConsumerState<_StudentAkbSesiListScreen> createState() =>
      _StudentAkbSesiListScreenState();
}

class _StudentAkbSesiListScreenState
    extends ConsumerState<_StudentAkbSesiListScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _sesiList = const [];
  int? _startingSesiId;

  int get _waktuId => safeJsonInt(widget.waktu['id']);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res =
          await ref.read(deltaRepositoryProvider).fetchAkbSesiSoal(_waktuId);
      if (!mounted) return;
      if (res['success'] != true) {
        setState(() {
          _loading = false;
          _error = res['message']?.toString() ?? 'Gagal memuat daftar sesi soal.';
        });
        return;
      }
      setState(() {
        _sesiList = safeJsonMapList(res['data']);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _startSesi(int sesiSoalId) async {
    if (_startingSesiId != null) return;
    setState(() => _startingSesiId = sesiSoalId);
    try {
      final res = await ref.read(deltaRepositoryProvider).startAkbPercobaan(
            sesiSoalId: sesiSoalId,
            sesiWaktuId: _waktuId,
          );
      if (!mounted) return;
      setState(() => _startingSesiId = null);
      if (res['success'] == true) {
        final percobaanId = safeJsonInt(res['percobaan_id']);
        if (percobaanId > 0) {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  StudentAkbKerjakanScreen(percobaanId: percobaanId),
            ),
          );
          _load();
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message']?.toString() ?? 'Tidak dapat memulai sesi ini.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _startingSesiId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memulai sesi: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final s in _sesiList) {
      final subj = s['subject_name']?.toString() ?? 'Tanpa Mata Pelajaran';
      grouped.putIfAbsent(subj, () => []).add(s);
    }

    return Scaffold(
      backgroundColor: AppTheme.surface,
      appBar: AuroraGlassAppBar(
        title: widget.waktu['nama']?.toString() ?? 'Daftar Sesi AKB',
        subtitle: 'Pilih paket asesmen untuk dikerjakan',
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!, textAlign: TextAlign.center),
                  ),
                )
              : grouped.isEmpty
                  ? const Center(
                      child: Text(
                        'Belum ada paket soal yang tersedia pada sesi waktu ini.',
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                      children: grouped.entries.map((entry) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding:
                                  const EdgeInsets.only(top: 6, bottom: 8),
                              child: Text(
                                entry.key,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: AppTheme.primary,
                                ),
                              ),
                            ),
                            ...entry.value.map(_buildSesiCard),
                          ],
                        );
                      }).toList(),
                    ),
    );
  }

  Widget _buildSesiCard(Map<String, dynamic> s) {
    final sesiSoalId = safeJsonInt(s['sesi_soal_id']);
    final statusIni = s['status_di_sesi_ini']?.toString();
    final percobaanId = safeJsonInt(s['percobaan_id']);
    final sudahTuntas = s['sudah_tuntas'] == true;
    final wajib = s['wajib'] == true;
    final menungguWajib = s['menunggu_wajib'] == true;
    final topikPath = safeJsonMapList(s['topik_path'])
        .map((t) => t['nama']?.toString() ?? '')
        .where((n) => n.isNotEmpty)
        .join(' › ');
    final starting = _startingSesiId == sesiSoalId;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ModernCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (topikPath.isNotEmpty) ...[
              Text(
                topikPath,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.muted,
                ),
              ),
              const SizedBox(height: 4),
            ],
            Row(
              children: [
                Expanded(
                  child: Text(
                    s['nama_sesi']?.toString() ?? 'Sesi AKB',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                ),
                if (sudahTuntas)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD1FAE5),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'Tuntas',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF065F46),
                      ),
                    ),
                  )
                else if (wajib)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'Wajib',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF92400E),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Durasi ${s['durasi'] ?? 0} menit • KKM ${s['kkm'] ?? 0}',
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.muted,
              ),
            ),
            if (menungguWajib) ...[
              const SizedBox(height: 6),
              const Text(
                'Selesaikan sesi wajib terlebih dahulu sebelum membuka sesi ini.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: Color(0xFFB45309),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                if (statusIni == 'selesai' && percobaanId > 0) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                StudentAkbHasilScreen(percobaanId: percobaanId),
                          ),
                        );
                      },
                      icon: const Icon(Icons.visibility_outlined, size: 16),
                      label: const Text('Lihat Hasil'),
                    ),
                  ),
                ] else if (statusIni == 'sedang_dikerjakan' &&
                    percobaanId > 0) ...[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => StudentAkbKerjakanScreen(
                                percobaanId: percobaanId),
                          ),
                        );
                        _load();
                      },
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('Lanjutkan Ujian'),
                    ),
                  ),
                ] else ...[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: (menungguWajib || starting)
                          ? null
                          : () => _startSesi(sesiSoalId),
                      icon: starting
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.play_circle_fill_rounded,
                              size: 18),
                      label: Text(starting ? 'Menyiapkan...' : 'Mulai Ujian'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
