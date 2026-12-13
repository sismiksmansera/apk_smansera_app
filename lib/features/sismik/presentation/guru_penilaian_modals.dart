import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/config/api_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../data/sismik_repository.dart';
import '../../../core/utils/app_clock.dart';

/// Format nilai ringkas untuk statistik (mis. 72 atau 63.2).
String formatStatNilai(dynamic raw) {
  final val = double.tryParse(raw?.toString() ?? '') ?? 0;
  if (val == val.roundToDouble()) {
    return val.toInt().toString();
  }
  return val.toStringAsFixed(1);
}

/// Format nilai detail sesi seperti DECIMAL(5,2) pada SISMIK web (mis. 80.00).
String formatDetailNilai(dynamic raw) {
  final val = double.tryParse(raw?.toString() ?? '') ?? 0;
  return val.toStringAsFixed(2);
}

String _resolveStudentPhotoUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  if (trimmed.contains('/api/media')) {
    return trimmed.startsWith('/')
        ? '${ApiConfig.sismikOrigin}$trimmed'
        : trimmed;
  }
  final storageMatch = RegExp(r'/storage/(.+)$').firstMatch(trimmed);
  if (storageMatch != null && storageMatch.group(1) != null) {
    final rel = storageMatch.group(1)!.replaceFirst(RegExp(r'^/+'), '');
    return '${ApiConfig.sismikOrigin}/api/media?path=${Uri.encodeComponent(rel)}';
  }
  if (trimmed.startsWith('/')) {
    return '${ApiConfig.sismikOrigin}$trimmed';
  }
  return trimmed;
}

String _studentInitials(Map<String, dynamic> siswa) {
  final given = siswa['initials']?.toString().trim() ?? '';
  if (given.isNotEmpty) return given;
  final nama = siswa['nama']?.toString().trim() ?? '';
  if (nama.isEmpty) return 'S';
  final parts =
      nama.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).take(2).toList();
  return parts.map((e) => e[0].toUpperCase()).join();
}

/// Tampilkan modal pratinjau foto siswa secara utuh dari tengah layar.
void showStudentPhotoPreview(
  BuildContext context,
  Map<String, dynamic> siswa,
) {
  final resolvedUrl =
      _resolveStudentPhotoUrl(siswa['foto_path']?.toString() ?? '');
  final fotoExists = siswa['foto_exists'] == true && resolvedUrl.isNotEmpty;
  final nama = siswa['nama']?.toString() ?? 'Siswa';
  final nisn = siswa['nisn']?.toString() ?? '';
  final nis = siswa['nis']?.toString() ?? '';
  final initials = _studentInitials(siswa);
  final identityParts = <String>[
    if (nisn.isNotEmpty && nisn != '-') 'NISN $nisn',
    if (nis.isNotEmpty && nis != '-') 'NIS $nis',
  ];

  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppTheme.secondary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.person_rounded,
                      size: 18,
                      color: AppTheme.secondary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nama,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink,
                          ),
                        ),
                        if (identityParts.isNotEmpty)
                          Text(
                            identityParts.join(' • '),
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.muted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppTheme.muted,
                    ),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
            if (fotoExists)
              InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: Image.network(
                    resolvedUrl,
                    width: double.infinity,
                    fit: BoxFit.contain,
                    loadingBuilder: (_, child, progress) {
                      if (progress == null) return child;
                      return const SizedBox(
                        height: 240,
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppTheme.secondary,
                          ),
                        ),
                      );
                    },
                    errorBuilder: (_, __, ___) => _MissingStudentPhotoView(
                      initials: initials,
                      message: 'Foto gagal dimuat',
                    ),
                  ),
                ),
              )
            else
              _MissingStudentPhotoView(
                initials: initials,
                message: 'Belum ada foto siswa di SISMIK',
              ),
          ],
        ),
      ),
    ),
  );
}

class _MissingStudentPhotoView extends StatelessWidget {
  const _MissingStudentPhotoView({
    required this.initials,
    required this.message,
  });

  final String initials;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 220,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0A2E52), Color(0xFF0F4C81), Color(0xFF0891B2)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 78,
            height: 78,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.45),
                width: 2,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.88),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Avatar foto siswa (dengan fallback inisial).
class PenilaianStudentAvatar extends StatelessWidget {
  const PenilaianStudentAvatar({
    super.key,
    required this.fotoExists,
    required this.fotoPath,
    required this.initials,
    this.size = 42,
    this.backgroundColor,
    this.textColor = Colors.white,
    this.borderColor,
    this.onTap,
  });

  final bool fotoExists;
  final String fotoPath;
  final String initials;
  final double size;
  final Color? backgroundColor;
  final Color textColor;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? Colors.white.withValues(alpha: 0.22);
    final resolvedUrl = _resolveStudentPhotoUrl(fotoPath);
    final avatar = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: Border.all(
          color: borderColor ?? Colors.white.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: fotoExists && resolvedUrl.isNotEmpty
          ? Image.network(
              resolvedUrl,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Text(
                initials,
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.w700,
                  fontSize: size * 0.36,
                ),
              ),
            )
          : Text(
              initials,
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.w700,
                fontSize: size * 0.36,
              ),
            ),
    );
    if (onTap == null) return avatar;
    return GestureDetector(onTap: onTap, child: avatar);
  }
}

/// Bottom sheet untuk Tambah Nilai (per siswa) atau Edit Nilai (satu entri).
Future<bool?> showTambahEditNilaiSheet({
  required BuildContext context,
  required WidgetRef ref,
  required Map<String, dynamic> siswa,
  required String mapel,
  required String namaRombel,
  required String minDate,
  required String maxDate,
  Map<String, dynamic>? existingNilai,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _TambahEditNilaiSheet(
      ref: ref,
      siswa: siswa,
      mapel: mapel,
      namaRombel: namaRombel,
      minDate: minDate,
      maxDate: maxDate,
      existingNilai: existingNilai,
    ),
  );
}

class _TambahEditNilaiSheet extends StatefulWidget {
  const _TambahEditNilaiSheet({
    required this.ref,
    required this.siswa,
    required this.mapel,
    required this.namaRombel,
    required this.minDate,
    required this.maxDate,
    this.existingNilai,
  });

  final WidgetRef ref;
  final Map<String, dynamic> siswa;
  final String mapel;
  final String namaRombel;
  final String minDate;
  final String maxDate;
  final Map<String, dynamic>? existingNilai;

  @override
  State<_TambahEditNilaiSheet> createState() => _TambahEditNilaiSheetState();
}

class _TambahEditNilaiSheetState extends State<_TambahEditNilaiSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _materiCtrl;
  late final TextEditingController _nilaiCtrl;
  late final TextEditingController _ketCtrl;
  late DateTime _tanggal;
  bool _saving = false;

  bool get _isEdit => widget.existingNilai != null;

  @override
  void initState() {
    super.initState();
    final ex = widget.existingNilai;
    _materiCtrl = TextEditingController(
      text: ex?['materi']?.toString() ?? '',
    );
    final rawNilai = ex?['nilai'];
    _nilaiCtrl = TextEditingController(
      text: rawNilai == null ? '' : formatStatNilai(rawNilai),
    );
    _ketCtrl = TextEditingController(
      text: ex?['keterangan']?.toString() ?? '',
    );
    _tanggal = DateTime.tryParse(ex?['tanggal']?.toString() ?? '') ??
        _clampDate(AppClock.now());
  }

  DateTime _clampDate(DateTime dt) {
    final minDt = DateTime.tryParse(widget.minDate);
    final maxDt = DateTime.tryParse(widget.maxDate);
    if (minDt != null && dt.isBefore(minDt)) return minDt;
    if (maxDt != null && dt.isAfter(maxDt)) return maxDt;
    return dt;
  }

  @override
  void dispose() {
    _materiCtrl.dispose();
    _nilaiCtrl.dispose();
    _ketCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final minDt = DateTime.tryParse(widget.minDate) ?? DateTime(2020);
    final maxDt = DateTime.tryParse(widget.maxDate) ?? DateTime(2035);
    final initial = _tanggal.isBefore(minDt)
        ? minDt
        : (_tanggal.isAfter(maxDt) ? maxDt : _tanggal);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: minDt,
      lastDate: maxDt,
    );
    if (picked != null && mounted) {
      setState(() => _tanggal = picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final parsed = double.tryParse(_nilaiCtrl.text.trim().replaceAll(',', '.'));
    if (parsed == null || parsed < 0 || parsed > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nilai harus berupa angka 0 sampai 100')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final repo = widget.ref.read(sismikRepositoryProvider);
      final tanggalStr = DateFormat('yyyy-MM-dd').format(_tanggal);
      if (_isEdit) {
        final idVal = int.tryParse(widget.existingNilai!['id'].toString()) ?? 0;
        final res = await repo.updateNilai(
          id: idVal,
          nilai: parsed,
          materi: _materiCtrl.text.trim(),
          keterangan: _ketCtrl.text.trim(),
          tanggalPenilaian: tanggalStr,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.syncedImmediately
                  ? 'Nilai berhasil diperbarui.'
                  : 'Offline: perubahan masuk antrean sinkronisasi.',
            ),
          ),
        );
      } else {
        final siswaId = int.tryParse(
              (widget.siswa['siswa_id'] ?? widget.siswa['id']).toString(),
            ) ??
            0;
        final res = await repo.tambahNilaiSiswa(
          namaRombel: widget.namaRombel,
          mapel: widget.mapel,
          siswaId: siswaId,
          tanggalPenilaian: tanggalStr,
          materi: _materiCtrl.text.trim(),
          nilai: parsed,
          keterangan: _ketCtrl.text.trim(),
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.syncedImmediately
                  ? 'Nilai berhasil ditambahkan.'
                  : 'Offline: nilai disimpan lokal & akan disinkronkan.',
            ),
          ),
        );
      }
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final siswaName = widget.siswa['nama']?.toString() ?? '-';
    final nisn = widget.siswa['nisn']?.toString() ?? '-';

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 16),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: (_isEdit ? AppTheme.accentAmber : const Color(0xFF2563EB))
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      _isEdit ? Icons.edit_rounded : Icons.add_circle_outline_rounded,
                      size: 18,
                      color: _isEdit ? AppTheme.accentAmber : const Color(0xFF2563EB),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isEdit ? 'Edit Nilai Siswa' : 'Tambah Nilai Siswa',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          '$siswaName (NISN: $nisn)',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(10),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Tanggal Penilaian',
                    prefixIcon: Icon(Icons.calendar_today_rounded, size: 17),
                    isDense: true,
                  ),
                  child: Text(
                    DateFormat('dd MMM yyyy').format(_tanggal),
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _materiCtrl,
                decoration: const InputDecoration(
                  labelText: 'Materi / Topik *',
                  hintText: 'Contoh: ASTS 1 / Tugas Praktik',
                  isDense: true,
                ),
                maxLines: 2,
                style: const TextStyle(fontSize: 12.5),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Materi wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _nilaiCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Nilai (0 - 100) *',
                  hintText: '0 - 100',
                  isDense: true,
                ),
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                validator: (v) {
                  final n = double.tryParse((v ?? '').trim().replaceAll(',', '.'));
                  if (n == null || n < 0 || n > 100) {
                    return 'Masukkan angka antara 0 dan 100';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _ketCtrl,
                decoration: const InputDecoration(
                  labelText: 'Keterangan (Opsional)',
                  hintText: 'Catatan tambahan',
                  isDense: true,
                ),
                maxLines: 2,
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _saving ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor:
                      _isEdit ? AppTheme.accentAmber : const Color(0xFF2563EB),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                ),
                icon: _saving
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(_isEdit ? Icons.save_rounded : Icons.add_rounded, size: 17),
                label: Text(
                  _saving
                      ? 'Menyimpan...'
                      : (_isEdit ? 'Simpan Perubahan' : 'Simpan Nilai'),
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Halaman Input Penilaian Kelas (Klasikal / Individu), selaras dengan `/guru/input-penilaian` di web.
class GuruInputPenilaianPage extends ConsumerStatefulWidget {
  const GuruInputPenilaianPage({
    super.key,
    required this.idRombel,
    required this.namaRombel,
    required this.tipeRombel,
    required this.mapel,
    required this.minDate,
    required this.maxDate,
  });

  final dynamic idRombel;
  final String namaRombel;
  final String tipeRombel;
  final String mapel;
  final String minDate;
  final String maxDate;

  @override
  ConsumerState<GuruInputPenilaianPage> createState() =>
      _GuruInputPenilaianPageState();
}

class _GuruInputPenilaianPageState extends ConsumerState<GuruInputPenilaianPage> {
  bool _loading = true;
  bool _saving = false;
  String _jenis = 'klasikal';
  late DateTime _tanggal;
  final _materiCtrl = TextEditingController();
  final _jamKeCtrl = TextEditingController();
  final _bulkNilaiCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();

  List<Map<String, dynamic>> _siswaList = [];
  final Map<int, TextEditingController> _nilaiCtrls = {};
  final Map<int, TextEditingController> _ketCtrls = {};

  @override
  void initState() {
    super.initState();
    _tanggal = _clampDate(AppClock.now());
    _loadSiswa();
  }

  DateTime _clampDate(DateTime dt) {
    final minDt = DateTime.tryParse(widget.minDate);
    final maxDt = DateTime.tryParse(widget.maxDate);
    if (minDt != null && dt.isBefore(minDt)) return minDt;
    if (maxDt != null && dt.isAfter(maxDt)) return maxDt;
    return dt;
  }

  @override
  void dispose() {
    _materiCtrl.dispose();
    _jamKeCtrl.dispose();
    _bulkNilaiCtrl.dispose();
    _searchCtrl.dispose();
    for (final c in _nilaiCtrls.values) {
      c.dispose();
    }
    for (final c in _ketCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadSiswa() async {
    setState(() => _loading = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchInputPenilaianSiswa(
            idRombel: widget.idRombel,
            namaMapel: widget.mapel,
            tipeRombel: widget.tipeRombel,
          );
      final raw = (res['siswa_list'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      for (final s in raw) {
        final id = int.tryParse((s['siswa_id'] ?? s['id']).toString()) ?? 0;
        _nilaiCtrls.putIfAbsent(id, () => TextEditingController());
        _ketCtrls.putIfAbsent(id, () => TextEditingController());
      }
      if (mounted) {
        setState(() {
          _siswaList = raw;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat siswa: $e')),
        );
      }
    }
  }

  Future<void> _pickDate() async {
    final minDt = DateTime.tryParse(widget.minDate) ?? DateTime(2020);
    final maxDt = DateTime.tryParse(widget.maxDate) ?? DateTime(2035);
    final initial = _tanggal.isBefore(minDt)
        ? minDt
        : (_tanggal.isAfter(maxDt) ? maxDt : _tanggal);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: minDt,
      lastDate: maxDt,
    );
    if (picked != null && mounted) {
      setState(() => _tanggal = picked);
    }
  }

  void _applyBulkNilai() {
    final v = _bulkNilaiCtrl.text.trim();
    if (v.isEmpty) return;
    final parsed = double.tryParse(v.replaceAll(',', '.'));
    if (parsed == null || parsed < 0 || parsed > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nilai klasikal harus antara 0 - 100')),
      );
      return;
    }
    for (final c in _nilaiCtrls.values) {
      c.text = formatStatNilai(parsed);
    }
    setState(() {});
  }

  Future<void> _save() async {
    if (_materiCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Materi / topik penilaian wajib diisi')),
      );
      return;
    }

    final nilaiData = <Map<String, dynamic>>[];
    for (final s in _siswaList) {
      final id = int.tryParse((s['siswa_id'] ?? s['id']).toString()) ?? 0;
      final txt = _nilaiCtrls[id]?.text.trim().replaceAll(',', '.') ?? '';
      if (_jenis == 'individu' && txt.isEmpty) {
        continue;
      }
      double? parsedNilai;
      if (txt.isNotEmpty) {
        parsedNilai = double.tryParse(txt);
        if (parsedNilai == null || parsedNilai < 0 || parsedNilai > 100) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Nilai ${s['nama']} tidak valid (harus 0 - 100)',
              ),
            ),
          );
          return;
        }
      }
      nilaiData.add({
        'siswa_id': id,
        'nis': s['nis'] ?? '',
        'nisn': s['nisn'] ?? '',
        'nama_siswa': s['nama'] ?? '',
        'nilai': parsedNilai,
        'keterangan': _ketCtrls[id]?.text.trim() ?? '',
      });
    }

    if (nilaiData.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Minimal isi nilai 1 siswa untuk mode Individu')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).submitPenilaian(
        payload: {
          'jenis_penilaian': _jenis,
          'tanggal_penilaian': DateFormat('yyyy-MM-dd').format(_tanggal),
          'materi': _materiCtrl.text.trim(),
          'nama_rombel': widget.namaRombel,
          'mapel': widget.mapel,
          'jam_ke': _jamKeCtrl.text.trim(),
          'nilai_data': nilaiData,
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.syncedImmediately
                ? 'Penilaian berhasil disimpan (${nilaiData.length} siswa).'
                : 'Offline: penilaian masuk antrean sinkronisasi.',
          ),
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = _siswaList.where((s) {
      if (q.isEmpty) return true;
      final nama = (s['nama'] ?? '').toString().toLowerCase();
      final nisn = (s['nisn'] ?? '').toString().toLowerCase();
      return nama.contains(q) || nisn.contains(q);
    }).toList();

    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Input Penilaian Kelas',
        subtitle: '${widget.mapel} · ${widget.namaRombel}',
        gradient: AppTheme.sismikGradient,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Jenis Penilaian',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF334155),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: _JenisToggleButton(
                                    label: 'Klasikal',
                                    icon: Icons.groups_rounded,
                                    selected: _jenis == 'klasikal',
                                    onTap: () => setState(() => _jenis = 'klasikal'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _JenisToggleButton(
                                    label: 'Individu',
                                    icon: Icons.person_rounded,
                                    selected: _jenis == 'individu',
                                    onTap: () => setState(() => _jenis = 'individu'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _jenis == 'klasikal'
                                  ? 'Klasikal: siswa yang nilainya dikosongkan akan disimpan dengan nilai 0 (kecuali sudah ada).'
                                  : 'Individu: hanya siswa yang diisi nilainya yang disimpan.',
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: InkWell(
                                    onTap: _pickDate,
                                    borderRadius: BorderRadius.circular(10),
                                    child: InputDecorator(
                                      decoration: const InputDecoration(
                                        labelText: 'Tanggal',
                                        isDense: true,
                                        prefixIcon: Icon(
                                          Icons.calendar_today_rounded,
                                          size: 16,
                                        ),
                                      ),
                                      child: Text(
                                        DateFormat('dd MMM yyyy').format(_tanggal),
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 2,
                                  child: TextField(
                                    controller: _jamKeCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Jam Ke',
                                      hintText: '1-2',
                                      isDense: true,
                                    ),
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _materiCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Materi / Topik *',
                                hintText: 'Contoh: Ulangan Harian Bab 2',
                                isDense: true,
                              ),
                              maxLines: 2,
                              style: const TextStyle(fontSize: 12),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _bulkNilaiCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: const InputDecoration(
                                      labelText: 'Isi Nilai Serentak',
                                      hintText: '0 - 100',
                                      isDense: true,
                                    ),
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  onPressed: _applyBulkNilai,
                                  child: const Text(
                                    'Terapkan Semua',
                                    style: TextStyle(fontSize: 11.5),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'Cari nama atau NISN siswa...',
                          prefixIcon: Icon(Icons.search_rounded, size: 18),
                          isDense: true,
                        ),
                        style: const TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Text(
                            'Daftar Siswa',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD1FAE5),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${filtered.length} Siswa',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF059669),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...filtered.map((s) {
                        final id =
                            int.tryParse((s['siswa_id'] ?? s['id']).toString()) ?? 0;
                        final fotoExists = s['foto_exists'] == true;
                        final fotoPath = s['foto_path']?.toString() ?? '';
                        final initials = s['initials']?.toString() ?? '?';
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.cardBorder),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              PenilaianStudentAvatar(
                                fotoExists: fotoExists,
                                fotoPath: fotoPath,
                                initials: initials,
                                size: 36,
                                backgroundColor: AppTheme.primary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s['nama']?.toString() ?? '-',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0F172A),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      'NISN: ${s['nisn'] ?? '-'}',
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        SizedBox(
                                          width: 86,
                                          child: TextField(
                                            controller: _nilaiCtrls[id],
                                            keyboardType:
                                                const TextInputType.numberWithOptions(
                                              decimal: true,
                                            ),
                                            decoration: const InputDecoration(
                                              labelText: 'Nilai',
                                              hintText: '0-100',
                                              isDense: true,
                                              contentPadding: EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 8,
                                              ),
                                            ),
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: TextField(
                                            controller: _ketCtrls[id],
                                            decoration: const InputDecoration(
                                              labelText: 'Keterangan',
                                              hintText: 'Opsional',
                                              isDense: true,
                                              contentPadding: EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 8,
                                              ),
                                            ),
                                            style: const TextStyle(fontSize: 11.5),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: AppTheme.cardBorder)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF16A34A),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        icon: _saving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save_rounded, size: 18),
                        label: Text(
                          _saving ? 'Menyimpan...' : 'Simpan Penilaian',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _JenisToggleButton extends StatelessWidget {
  const _JenisToggleButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF16A34A) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? const Color(0xFF16A34A) : AppTheme.cardBorder,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : const Color(0xFF64748B),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : const Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet untuk Kelola Sesi Penilaian (Edit Sesi atau Hapus Sesi),
/// meniru `openEditSesiModal` dan `openSesiModal` di SISMIK web.
Future<bool?> showSesiNilaiSheet({
  required BuildContext context,
  required WidgetRef ref,
  required dynamic idRombel,
  required String namaRombel,
  required String tipeRombel,
  required String mapel,
  required String minDate,
  required String maxDate,
  required bool isEditMode,
  VoidCallback? onChanged,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _SesiNilaiSheet(
      ref: ref,
      idRombel: idRombel,
      namaRombel: namaRombel,
      tipeRombel: tipeRombel,
      mapel: mapel,
      minDate: minDate,
      maxDate: maxDate,
      isEditMode: isEditMode,
      onChanged: onChanged,
    ),
  );
}

class _SesiNilaiSheet extends StatefulWidget {
  const _SesiNilaiSheet({
    required this.ref,
    required this.idRombel,
    required this.namaRombel,
    required this.tipeRombel,
    required this.mapel,
    required this.minDate,
    required this.maxDate,
    required this.isEditMode,
    this.onChanged,
  });

  final WidgetRef ref;
  final dynamic idRombel;
  final String namaRombel;
  final String tipeRombel;
  final String mapel;
  final String minDate;
  final String maxDate;
  final bool isEditMode;
  final VoidCallback? onChanged;

  @override
  State<_SesiNilaiSheet> createState() => _SesiNilaiSheetState();
}

class _SesiNilaiSheetState extends State<_SesiNilaiSheet> {
  bool _loading = true;
  bool _changed = false;
  List<Map<String, dynamic>> _sesiList = [];

  @override
  void initState() {
    super.initState();
    _loadSesi();
  }

  Future<void> _loadSesi() async {
    setState(() => _loading = true);
    try {
      final res = await widget.ref.read(sismikRepositoryProvider).fetchSesiNilai(
            mapel: widget.mapel,
            namaRombel: widget.namaRombel,
          );
      final raw = (res['data'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _sesiList = raw;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat sesi: $e')),
        );
      }
    }
  }

  Future<void> _confirmDeleteSesi(Map<String, dynamic> sesi) async {
    final materi = sesi['materi']?.toString() ?? '';
    final tanggal = sesi['tanggal_penilaian']?.toString() ?? '';
    final formatted = sesi['tanggal_formatted']?.toString() ?? tanggal;
    final jumlah = sesi['jumlah_siswa'] ?? 0;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Sesi Penilaian', style: TextStyle(fontSize: 15)),
        content: Text(
          'Hapus sesi "${materi.isEmpty ? "(Tanpa materi)" : materi}" tanggal $formatted?\n\n'
          'Ini akan menghapus $jumlah data nilai siswa secara permanen.',
          style: const TextStyle(fontSize: 12.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus Sesi'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await widget.ref.read(sismikRepositoryProvider).deleteSesiNilai(
            mapel: widget.mapel,
            namaRombel: widget.namaRombel,
            tanggal: tanggal,
            materi: materi,
          );
      _changed = true;
      widget.onChanged?.call();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sesi penilaian berhasil dihapus.')),
        );
      }
      await _loadSesi();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus sesi: $e')),
        );
      }
    }
  }

  Future<void> _openEditor(Map<String, dynamic> sesi) async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => _EditSesiPage(
          idRombel: widget.idRombel,
          namaRombel: widget.namaRombel,
          tipeRombel: widget.tipeRombel,
          mapel: widget.mapel,
          tanggalAsal: sesi['tanggal_penilaian']?.toString() ?? '',
          materiAsal: sesi['materi']?.toString() ?? '',
          minDate: widget.minDate,
          maxDate: widget.maxDate,
        ),
      ),
    );
    if (updated == true) {
      _changed = true;
      widget.onChanged?.call();
      await _loadSesi();
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent =
        widget.isEditMode ? const Color(0xFF2563EB) : const Color(0xFFDC2626);
    return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        builder: (_, scrollCtrl) => Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              decoration: BoxDecoration(
                color: accent,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  Icon(
                    widget.isEditMode ? Icons.edit_calendar_rounded : Icons.delete_sweep_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.isEditMode ? 'Edit Sesi Nilai' : 'Hapus Sesi Nilai',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          '${widget.mapel} · ${widget.namaRombel}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () => Navigator.pop(context, _changed),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _sesiList.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Belum ada sesi penilaian klasikal pada periode ini.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                            ),
                          ),
                        )
                      : ListView.separated(
                          controller: scrollCtrl,
                          padding: const EdgeInsets.all(14),
                          itemCount: _sesiList.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, idx) {
                            final s = _sesiList[idx];
                            final materi = s['materi']?.toString() ?? '';
                            final tgl = s['tanggal_formatted']?.toString() ??
                                s['tanggal_penilaian']?.toString() ??
                                '-';
                            final jumlah = s['jumlah_siswa'] ?? 0;
                            final rata = s['rata_rata'] ?? '-';
                            final ket = s['keterangan']?.toString() ?? '';
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppTheme.cardBorder),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          materi.isEmpty ? '(Tanpa materi)' : materi,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF0F172A),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '$tgl · $jumlah siswa · Rata-rata $rata${ket.isNotEmpty ? ' · $ket' : ''}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  if (widget.isEditMode)
                                    FilledButton.tonalIcon(
                                      onPressed: () => _openEditor(s),
                                      icon: const Icon(Icons.edit_rounded, size: 15),
                                      label: const Text('Edit', style: TextStyle(fontSize: 11.5)),
                                    )
                                  else
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: const Color(0xFFEF4444),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                      ),
                                      onPressed: () => _confirmDeleteSesi(s),
                                      icon: const Icon(Icons.delete_outline, size: 15),
                                      label: const Text('Hapus', style: TextStyle(fontSize: 11.5)),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
    );
  }
}

class _EditSesiPage extends ConsumerStatefulWidget {
  const _EditSesiPage({
    required this.idRombel,
    required this.namaRombel,
    required this.tipeRombel,
    required this.mapel,
    required this.tanggalAsal,
    required this.materiAsal,
    required this.minDate,
    required this.maxDate,
  });

  final dynamic idRombel;
  final String namaRombel;
  final String tipeRombel;
  final String mapel;
  final String tanggalAsal;
  final String materiAsal;
  final String minDate;
  final String maxDate;

  @override
  ConsumerState<_EditSesiPage> createState() => _EditSesiPageState();
}

class _EditSesiPageState extends ConsumerState<_EditSesiPage> {
  bool _loading = true;
  bool _saving = false;
  bool _isCbt = false;
  late DateTime _tanggal;
  final _materiCtrl = TextEditingController();
  final _ketCtrl = TextEditingController();
  List<Map<String, dynamic>> _siswaList = [];
  final Map<int, TextEditingController> _nilaiCtrls = {};

  @override
  void initState() {
    super.initState();
    _tanggal = DateTime.tryParse(widget.tanggalAsal) ?? AppClock.now();
    _loadDetail();
  }

  @override
  void dispose() {
    _materiCtrl.dispose();
    _ketCtrl.dispose();
    for (final c in _nilaiCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadDetail() async {
    try {
      final res = await ref.read(sismikRepositoryProvider).fetchSesiDetail(
            idRombel: widget.idRombel,
            mapel: widget.mapel,
            namaRombel: widget.namaRombel,
            tanggal: widget.tanggalAsal,
            materi: widget.materiAsal,
            tipeRombel: widget.tipeRombel,
          );
      final sesi = (res['sesi'] as Map<String, dynamic>?) ?? const {};
      final ket = sesi['keterangan']?.toString() ?? '';
      _materiCtrl.text = sesi['materi']?.toString() ?? widget.materiAsal;
      _ketCtrl.text = ket;
      _isCbt = ket.toUpperCase().contains('CBT') ||
          ket.toUpperCase().contains('DELTA');
      final list = (res['siswa'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      for (final s in list) {
        final id = int.tryParse(s['siswa_id'].toString()) ?? 0;
        final val = s['nilai'];
        _nilaiCtrls[id] = TextEditingController(
          text: val == null ? '' : formatStatNilai(val),
        );
      }
      if (mounted) {
        setState(() {
          _siswaList = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat detail sesi: $e')),
        );
      }
    }
  }

  Future<void> _pickDate() async {
    final minDt = DateTime.tryParse(widget.minDate) ?? DateTime(2020);
    final maxDt = DateTime.tryParse(widget.maxDate) ?? DateTime(2035);
    final initial = _tanggal.isBefore(minDt)
        ? minDt
        : (_tanggal.isAfter(maxDt) ? maxDt : _tanggal);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: minDt,
      lastDate: maxDt,
    );
    if (picked != null && mounted) {
      setState(() => _tanggal = picked);
    }
  }

  Future<void> _save() async {
    final nilaiPayload = <String, dynamic>{};
    for (final s in _siswaList) {
      final id = int.tryParse(s['siswa_id'].toString()) ?? 0;
      final txt = _nilaiCtrls[id]?.text.trim().replaceAll(',', '.') ?? '';
      if (txt.isEmpty) {
        nilaiPayload[id.toString()] = null;
      } else {
        final n = double.tryParse(txt);
        if (n == null || n < 0 || n > 100) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Nilai ${s['nama']} harus antara 0 - 100')),
          );
          return;
        }
        nilaiPayload[id.toString()] = n;
      }
    }

    setState(() => _saving = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).updateSesiNilai({
        'id_rombel': widget.idRombel,
        'tipe_rombel': widget.tipeRombel,
        'mapel': widget.mapel,
        'nama_rombel': widget.namaRombel,
        'tanggal_lama': widget.tanggalAsal,
        'materi_lama': widget.materiAsal,
        'tanggal': DateFormat('yyyy-MM-dd').format(_tanggal),
        'materi': _materiCtrl.text.trim(),
        'keterangan': _ketCtrl.text.trim(),
        'nilai': nilaiPayload,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ?? 'Sesi berhasil diperbarui.',
          ),
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memperbarui sesi: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuroraGlassAppBar(
        title: 'Edit Sesi Penilaian',
        subtitle: '${widget.mapel} · ${widget.namaRombel}',
        gradient: AppTheme.sismikGradient,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(14),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.cardBorder),
                        ),
                        child: Column(
                          children: [
                            InkWell(
                              onTap: _pickDate,
                              borderRadius: BorderRadius.circular(10),
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Tanggal Penilaian',
                                  isDense: true,
                                  prefixIcon: Icon(Icons.calendar_today_rounded, size: 16),
                                ),
                                child: Text(
                                  DateFormat('dd MMM yyyy').format(_tanggal),
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _materiCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Materi / Topik',
                                isDense: true,
                              ),
                              style: const TextStyle(fontSize: 12.5),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _ketCtrl,
                              enabled: !_isCbt,
                              decoration: InputDecoration(
                                labelText: 'Keterangan',
                                helperText: _isCbt
                                    ? 'Keterangan sinkron CBT tidak dapat diubah.'
                                    : null,
                                isDense: true,
                              ),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Nilai Siswa (kosongkan untuk menghapus nilai siswa dari sesi ini)',
                        style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                      ),
                      const SizedBox(height: 8),
                      ..._siswaList.map((s) {
                        final id = int.tryParse(s['siswa_id'].toString()) ?? 0;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.cardBorder),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s['nama']?.toString() ?? '-',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      'NISN: ${s['nisn'] ?? '-'}',
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: 82,
                                child: TextField(
                                  controller: _nilaiCtrls[id],
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  textAlign: TextAlign.center,
                                  decoration: const InputDecoration(
                                    hintText: '-',
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 8,
                                    ),
                                  ),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: AppTheme.cardBorder)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        icon: _saving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save_rounded, size: 18),
                        label: Text(
                          _saving ? 'Menyimpan...' : 'Simpan Perubahan Sesi',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
