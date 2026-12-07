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
  String? _error;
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
      _error = null;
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
      if (mounted) setState(() => _error = e.toString());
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
        return Icons.drive_file_move_rounded;
      case ActionType.delete:
        return Icons.delete_outline_rounded;
      case ActionType.createFolder:
        return Icons.create_new_folder_rounded;
    }
  }

  Color _tint(BuildContext context, ActionType t) {
    final cs = Theme.of(context).colorScheme;
    switch (t) {
      case ActionType.move:
        return cs.primary;
      case ActionType.delete:
        return cs.error;
      case ActionType.createFolder:
        return cs.tertiary;
    }
  }

  IconData _targetIcon(String label) {
    if (label.contains('(semua)')) return Icons.sd_card_rounded;
    if (label.endsWith('Download')) return Icons.download_rounded;
    if (label.endsWith('Documents')) return Icons.description_rounded;
    if (label.endsWith('Pictures')) return Icons.image_rounded;
    if (label.endsWith('DCIM')) return Icons.photo_camera_rounded;
    if (label.endsWith('Movies')) return Icons.movie_rounded;
    return Icons.folder_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Asisten AI'),
        actions: [
          IconButton(
            tooltip: 'Pengaturan AI',
            icon: const Icon(Icons.tune_rounded),
            onPressed: _openSettings,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: _working ? const LinearProgressIndicator() : const SizedBox(height: 0, width: double.infinity),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (!_hasKey) _keyCard(),
                if (_error != null) _errorCard(_error!),
                if (plan == null) ..._setupSection() else ..._planSection(plan),
              ],
            ),
          ),
          if (plan != null && plan.actions.isNotEmpty)
            SafeArea(
              top: false,
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  border: Border(
                    top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: _working || _selectedCount == 0 ? null : _execute,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text('Konfirmasi & Eksekusi ($_selectedCount)'),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _keyCard() {
    final cs = Theme.of(context).colorScheme;
    return Card.filled(
      color: cs.tertiaryContainer,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.key_rounded, color: cs.onTertiaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('API key belum diisi',
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(color: cs.onTertiaryContainer, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('Masukkan API key Gemini milikmu di Pengaturan untuk memakai fitur AI.',
                      style: TextStyle(color: cs.onTertiaryContainer)),
                  const SizedBox(height: 8),
                  FilledButton.tonal(
                    onPressed: _openSettings,
                    child: const Text('Buka Pengaturan'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorCard(String message) {
    final cs = Theme.of(context).colorScheme;
    return Card.filled(
      color: cs.errorContainer,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline_rounded, color: cs.onErrorContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Audit gagal',
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(color: cs.onErrorContainer, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(message, style: TextStyle(color: cs.onErrorContainer)),
                    ],
                  ),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                children: [
                  TextButton(
                    onPressed: _openSettings,
                    child: Text('Pengaturan', style: TextStyle(color: cs.onErrorContainer)),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _error = null),
                    child: Text('Tutup', style: TextStyle(color: cs.onErrorContainer)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hero() {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [cs.primaryContainer, cs.tertiaryContainer],
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(16)),
            child: Icon(Icons.auto_awesome_rounded, color: cs.onPrimary, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Rapikan penyimpanan',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700, color: cs.onPrimaryContainer)),
                const SizedBox(height: 2),
                Text('AI menyusun rencana, kamu yang memutuskan.',
                    style: TextStyle(color: cs.onPrimaryContainer)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _setupSection() {
    final cs = Theme.of(context).colorScheme;
    return [
      _hero(),
      Row(
        children: [
          Expanded(
            child: Text('Folder yang diaudit',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
          Text('${_chosen.length}/${_targets.length}', style: Theme.of(context).textTheme.labelLarge),
        ],
      ),
      const SizedBox(height: 12),
      if (_roots.isEmpty) const Text('Penyimpanan tidak ditemukan / izin belum diberikan.'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final t in _targets)
            FilterChip(
              avatar: Icon(_targetIcon(t.label), size: 18),
              showCheckmark: false,
              label: Text(t.label),
              selected: _chosen.contains(t.path),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              onSelected: _working
                  ? null
                  : (v) => setState(() => v ? _chosen.add(t.path) : _chosen.remove(t.path)),
            ),
        ],
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lock_outline_rounded, size: 18, color: cs.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Hanya metadata (nama, ukuran, tanggal, path) yang dikirim ke Gemini, bukan isi file. '
                'Duplikat dideteksi lokal dengan MD5.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      SizedBox(
        height: 54,
        child: FilledButton.icon(
          onPressed: _working ? null : _runAudit,
          icon: const Icon(Icons.auto_awesome_rounded),
          label: const Text('Scan & Audit dengan AI'),
        ),
      ),
      if (_working && _status.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Row(
            children: [
              const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 12),
              Expanded(child: Text(_status, style: Theme.of(context).textTheme.bodyMedium)),
            ],
          ),
        ),
    ];
  }

  Widget _countPill(String text, IconData icon) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14),
          const SizedBox(width: 6),
          Text(text, style: Theme.of(context).textTheme.labelMedium),
        ],
      ),
    );
  }

  List<Widget> _planSection(OrganizerPlan plan) {
    final scan = _scan;
    final cs = Theme.of(context).colorScheme;
    final moves = plan.actions.where((a) => a.type == ActionType.move).length;
    final dels = plan.actions.where((a) => a.type == ActionType.delete).length;
    final dirs = plan.actions.where((a) => a.type == ActionType.createFolder).length;
    return [
      Card.filled(
        color: cs.primaryContainer,
        margin: const EdgeInsets.only(bottom: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.fact_check_rounded, color: cs.onPrimaryContainer),
                  const SizedBox(width: 8),
                  Text('Rencana AI (dry-run)',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700, color: cs.onPrimaryContainer)),
                ],
              ),
              const SizedBox(height: 8),
              Text(plan.summary.isEmpty ? 'Tidak ada ringkasan.' : plan.summary,
                  style: TextStyle(color: cs.onPrimaryContainer)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (scan != null) _countPill('${scan.entries.length} dipindai', Icons.search_rounded),
                  if (scan != null)
                    _countPill('${scan.duplicateGroups.length} grup duplikat', Icons.copy_all_rounded),
                  if (moves > 0) _countPill('$moves pindah', Icons.drive_file_move_rounded),
                  if (dels > 0) _countPill('$dels hapus', Icons.delete_outline_rounded),
                  if (dirs > 0) _countPill('$dirs folder', Icons.create_new_folder_rounded),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Belum ada file yang diubah. Centang aksi lalu tekan "Konfirmasi & Eksekusi".',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onPrimaryContainer),
              ),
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
          TextButton.icon(
            onPressed: () => setState(() => _plan = null),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Scan ulang'),
          ),
        ],
      ),
      if (plan.actions.isEmpty)
        const Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: Text('AI tidak menemukan yang perlu dirapikan.')),
        ),
      for (final a in plan.actions) _actionTile(a),
    ];
  }

  Widget _actionTile(PlannedAction a) {
    final cs = Theme.of(context).colorScheme;
    final tint = _tint(context, a.type);
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: a.selected ? tint : cs.outlineVariant, width: a.selected ? 1.5 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => a.selected = !a.selected),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_icon(a.type), color: tint, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${actionTypeLabel(a.type)}: ${a.type == ActionType.createFolder ? a.path : p.basename(a.path)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    if (a.type == ActionType.move)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('→ ${a.destination}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tint)),
                      ),
                    if (a.type != ActionType.createFolder)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text('Dari: ${a.path}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant)),
                      ),
                    if (a.reason.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(a.reason, style: Theme.of(context).textTheme.bodySmall),
                      ),
                  ],
                ),
              ),
              Checkbox(
                value: a.selected,
                onChanged: (v) => setState(() => a.selected = v ?? false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
