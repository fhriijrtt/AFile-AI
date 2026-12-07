import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../core/models.dart';
import '../services/gemini_organizer_service.dart';
import '../services/plan_executor_service.dart';
import '../services/settings_service.dart';
import '../services/storage_scanner_service.dart';
import 'dialogs.dart';
import 'settings_page.dart';

class _Target {
  final String path;
  final String label;
  const _Target(this.path, this.label);
}

class AiPage extends StatefulWidget {
  const AiPage({super.key});

  @override
  State<AiPage> createState() => _AiPageState();
}

class _AiPageState extends State<AiPage> {
  final _scanner = StorageScannerService();
  final _gemini = GeminiOrganizerService();
  final _executor = PlanExecutorService();

  List<StorageRoot> _roots = [];
  final List<_Target> _targets = [];
  final Set<String> _chosen = {};
  bool _hasKey = false;
  bool _working = false;
  String _status = '';
  AuditScan? _scan;
  OrganizerPlan? _plan;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final roots = await _scanner.detectRoots();
    final key = await SettingsService.getApiKey();
    final targets = <_Target>[];
    for (final r in roots) {
      if (r.removable) {
        targets.add(_Target(r.path, '${r.label} (semua)'));
      }
      for (final name in const ['Download', 'Documents', 'Pictures', 'DCIM', 'Movies']) {
        final path = p.join(r.path, name);
        if (await Directory(path).exists()) {
          targets.add(_Target(path, '${r.label}/$name'));
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _roots = roots;
      _hasKey = key != null;
      _targets
        ..clear()
        ..addAll(targets);
      _chosen
        ..clear()
        ..addAll(targets
            .where((t) => RegExp(r'/(Download|Documents|Pictures)$').hasMatch(t.path))
            .map((t) => t.path));
    });
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsPage()));
    final key = await SettingsService.getApiKey();
    if (mounted) setState(() => _hasKey = key != null);
  }

  Future<void> _runAudit() async {
    final key = await SettingsService.getApiKey();
    if (key == null) {
      setState(() => _hasKey = false);
      if (mounted) showSnack(context, 'Masukkan API key Gemini dulu');
      return;
    }
    if (_chosen.isEmpty) {
      showSnack(context, 'Pilih minimal satu folder');
      return;
    }
    setState(() {
      _working = true;
      _plan = null;
      _status = 'Memindai...';
    });
    try {
      final scan = await _scanner.scanForAudit(
        _chosen.toList(),
        onProgress: (s) {
          if (mounted) setState(() => _status = s);
        },
      );
      if (mounted) setState(() => _status = 'Menganalisis ${scan.entries.length} item dengan Gemini...');
      final plan = await _gemini.buildPlan(apiKey: key, scan: scan);
      if (!mounted) return;
      setState(() {
        _scan = scan;
        _plan = plan;
      });
    } catch (e) {
      if (mounted) showSnack(context, e.toString());
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  int get _selectedCount => _plan?.actions.where((a) => a.selected).length ?? 0;

  Future<void> _execute() async {
    final plan = _plan;
    if (plan == null) return;
    final chosen = plan.actions.where((a) => a.selected).toList();
    if (chosen.isEmpty) return;
    final deletes = chosen.where((a) => a.type == ActionType.delete).length;
    final ok = await confirmDialog(
      context,
      title: 'Konfirmasi & Eksekusi',
      message: 'Jalankan ${chosen.length} aksi?'
          '${deletes > 0 ? '\n$deletes file akan dipindah ke Sampah (bisa di-Undo di Riwayat).' : ''}',
      okLabel: 'Eksekusi',
    );
    if (!ok) return;

    setState(() => _working = true);
    final res = await _executor.execute(chosen);
    if (!mounted) return;
    setState(() {
      _working = false;
      plan.actions.removeWhere((a) => a.selected && !res.errors.any((e) => e.startsWith(p.basename(a.path))));
      if (plan.actions.isEmpty) _plan = null;
    });
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Selesai'),
        content: SingleChildScrollView(
          child: Text(
            '${res.success} aksi berhasil.'
            '${res.errors.isEmpty ? '' : '\n\nGagal:\n${res.errors.join('\n')}'}',
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    );
  }

  IconData _icon(ActionType t) {
    switch (t) {
      case ActionType.move:
        return Icons.drive_file_move;
      case ActionType.delete:
        return Icons.delete_outline;
      case ActionType.createFolder:
        return Icons.create_new_folder;
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Asisten AI'),
        actions: [
          IconButton(
            tooltip: 'Pengaturan API key',
            icon: const Icon(Icons.settings),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: Column(
        children: [
          if (_working) const LinearProgressIndicator(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                if (!_hasKey) _keyCard(),
                if (plan == null) ..._setupSection() else ..._planSection(plan),
              ],
            ),
          ),
          if (plan != null && plan.actions.isNotEmpty)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _working || _selectedCount == 0 ? null : _execute,
                    icon: const Icon(Icons.play_arrow),
                    label: Text('Konfirmasi & Eksekusi ($_selectedCount)'),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _keyCard() => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('API key Gemini belum diisi', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text('Masuk ke Pengaturan dan masukkan API key Gemini milikmu untuk memakai fitur AI.'),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: _openSettings,
                icon: const Icon(Icons.key),
                label: const Text('Buka Pengaturan'),
              ),
            ],
          ),
        ),
      );

  List<Widget> _setupSection() => [
        const SizedBox(height: 8),
        const Text('Pilih folder yang diaudit', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (_roots.isEmpty) const Text('Penyimpanan tidak ditemukan / izin belum diberikan.'),
        Wrap(
          spacing: 8,
          children: [
            for (final t in _targets)
              FilterChip(
                label: Text(t.label),
                selected: _chosen.contains(t.path),
                onSelected: _working
                    ? null
                    : (v) => setState(() => v ? _chosen.add(t.path) : _chosen.remove(t.path)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Hanya metadata (nama, ukuran, tanggal, path) yang dikirim ke Gemini, bukan isi file. '
          'Duplikat dideteksi lokal dengan MD5.',
          style: TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _working ? null : _runAudit,
          icon: const Icon(Icons.auto_awesome),
          label: const Text('Scan & Audit dengan AI'),
        ),
        if (_working && _status.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 12), child: Text(_status)),
      ];

  List<Widget> _planSection(OrganizerPlan plan) {
    final scan = _scan;
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Rencana AI (dry-run)', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(plan.summary.isEmpty ? 'Tidak ada ringkasan.' : plan.summary),
              if (scan != null)
                Text(
                  '${scan.entries.length} item dipindai • ${scan.duplicateGroups.length} grup duplikat',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              const SizedBox(height: 4),
              const Text('Belum ada file yang diubah. Centang aksi lalu tekan "Konfirmasi & Eksekusi".',
                  style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ),
      Row(
        children: [
          TextButton(
            onPressed: () => setState(() {
              for (final a in plan.actions) {
                a.selected = true;
              }
            }),
            child: const Text('Pilih semua'),
          ),
          TextButton(
            onPressed: () => setState(() {
              for (final a in plan.actions) {
                a.selected = false;
              }
            }),
            child: const Text('Kosongkan'),
          ),
          const Spacer(),
          TextButton(
            onPressed: () => setState(() => _plan = null),
            child: const Text('Scan ulang'),
          ),
        ],
      ),
      if (plan.actions.isEmpty)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: Text('AI tidak menemukan yang perlu dirapikan.')),
        ),
      for (final a in plan.actions)
        Card(
          child: CheckboxListTile(
            value: a.selected,
            onChanged: (v) => setState(() => a.selected = v ?? false),
            secondary: Icon(_icon(a.type)),
            title: Text(
              '${actionTypeLabel(a.type)}: ${a.type == ActionType.createFolder ? a.path : p.basename(a.path)}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              [
                if (a.type == ActionType.move) '→ ${a.destination}',
                if (a.type != ActionType.createFolder) 'Dari: ${a.path}',
                a.reason,
              ].join('\n'),
            ),
            isThreeLine: true,
          ),
        ),
    ];
  }
}
