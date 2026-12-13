import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../auth/domain/auth_state.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/sismik_repository.dart';
import '../../../core/utils/app_clock.dart';

class GuruPoinScreen extends ConsumerStatefulWidget {
  const GuruPoinScreen({super.key});

  @override
  ConsumerState<GuruPoinScreen> createState() => _GuruPoinScreenState();
}

class _GuruPoinScreenState extends ConsumerState<GuruPoinScreen> {
  final _searchCtrl = TextEditingController();
  final _ketCtrl = TextEditingController();

  List<Map<String, dynamic>> _siswaResults = [];
  List<Map<String, dynamic>> _butirList = [];
  Map<String, dynamic>? _selectedSiswa;
  final Set<int> _selectedButirIds = {};
  bool _loadingButir = true;
  bool _searching = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadButir();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _ketCtrl.dispose();
    super.dispose();
  }

  String get _prefix =>
      ref.read(authControllerProvider).user?.role == UserRole.guruBk
          ? '/guru-bk'
          : '/guru';

  Future<void> _loadButir() async {
    try {
      final prefix = _prefix;
      final res = await ref.read(sismikRepositoryProvider).fetchGuruSection(
            '$prefix/poin/butir',
            'sismik:${prefix == '/guru-bk' ? 'guru_bk' : 'guru'}:poin_butir',
          );
      final list = (res.data['butir'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _butirList = list;
          _loadingButir = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingButir = false);
    }
  }

  Future<void> _cariSiswa() async {
    final q = _searchCtrl.text.trim();
    if (q.length < 2) return;
    setState(() => _searching = true);
    try {
      final resp = await ref.read(apiClientsProvider).sismik.get<dynamic>(
            '$_prefix/poin/cari-siswa',
            queryParameters: {'q': q},
          );
      final list = (resp.data is List ? resp.data as List : const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mounted) {
        setState(() {
          _siswaResults = list;
          _searching = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _searching = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _submit() async {
    if (_selectedSiswa == null || _selectedButirIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih siswa dan minimal 1 butir poin.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final res = await ref.read(sismikRepositoryProvider).submitPoinIndisipliner(
            siswaIds: [(_selectedSiswa!['id'] as num).toInt()],
            butirIds: _selectedButirIds.toList(),
            tanggal: DateFormat('yyyy-MM-dd').format(AppClock.now()),
            keterangan: _ketCtrl.text.trim(),
            endpointPrefix: _prefix,
          );
      if (mounted) {
        setState(() {
          _selectedButirIds.clear();
          _ketCtrl.clear();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.syncedImmediately
                  ? 'Catatan poin berhasil disimpan.'
                  : 'Offline: catatan poin masuk antrean sync.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AuroraGlassAppBar(title: 'Catat Poin Indisipliner', gradient: AppTheme.sismikGradient),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onSubmitted: (_) => _cariSiswa(),
                  decoration: const InputDecoration(
                    labelText: 'Cari Nama / NISN Siswa',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _searching ? null : _cariSiswa,
                child: const Text('Cari'),
              ),
            ],
          ),
          if (_siswaResults.isNotEmpty) ...[
            const SizedBox(height: 10),
            ..._siswaResults.map((s) {
              final selected = _selectedSiswa?['id'] == s['id'];
              return Card(
                color: selected ? Colors.amber.shade50 : Colors.white,
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  title: Text(s['nama']?.toString() ?? '-', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${s['kelas'] ?? '-'} • Net poin: ${s['net'] ?? 0}'),
                  trailing: selected ? const Icon(Icons.check_circle, color: Colors.amber) : null,
                  onTap: () => setState(() => _selectedSiswa = s),
                ),
              );
            }),
          ],
          const SizedBox(height: 14),
          const Text('Pilih Butir Pelanggaran / Apresiasi', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (_loadingButir)
            const Center(child: CircularProgressIndicator())
          else
            ..._butirList.take(30).map((b) {
              final id = (b['id'] as num).toInt();
              final checked = _selectedButirIds.contains(id);
              return CheckboxListTile(
                value: checked,
                title: Text(b['uraian']?.toString() ?? '-', style: const TextStyle(fontSize: 13.5)),
                subtitle: Text('${b['jenis']} • ${b['poin']} poin'),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _selectedButirIds.add(id);
                  } else {
                    _selectedButirIds.remove(id);
                  }
                }),
              );
            }),
          const SizedBox(height: 10),
          TextField(
            controller: _ketCtrl,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Keterangan (opsional)'),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _saving ? null : _submit,
            icon: const Icon(Icons.save_outlined),
            label: Text(_saving ? 'Menyimpan...' : 'Simpan Catatan Poin'),
          ),
        ],
      ),
    );
  }
}
