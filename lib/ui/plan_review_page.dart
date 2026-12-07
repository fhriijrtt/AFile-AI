import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../core/models.dart';
import '../services/plan_executor_service.dart';
import 'dialogs.dart';

/// Halaman tinjau rencana AI: centang aksi, lalu konfirmasi & eksekusi.
/// Pop dengan jumlah aksi yang berhasil dijalankan (atau null jika dibatalkan).
class PlanReviewPage extends StatefulWidget {
  const PlanReviewPage({super.key, required this.plan, this.scan});

  final OrganizerPlan plan;
  final AuditScan? scan;

  @override
  State<PlanReviewPage> createState() => _PlanReviewPageState();
}

class _PlanReviewPageState extends State<PlanReviewPage> {
  final _executor = PlanExecutorService();
  ActionType? _filter;
  bool _working = false;

  OrganizerPlan get _plan => widget.plan;

  List<PlannedAction> get _visible =>
      _filter == null ? _plan.actions : _plan.actions.where((a) => a.type == _filter).toList();

  int get _selectedCount => _plan.actions.where((a) => a.selected).length;

  int _count(ActionType t) => _plan.actions.where((a) => a.type == t).length;

  Future<void> _execute() async {
    final chosen = _plan.actions.where((a) => a.selected).toList();
    if (chosen.isEmpty) return;
    final deletes = chosen.where((a) => a.type == ActionType.delete).length;
    final ok = await confirmDialog(
      context,
      title: 'Jalankan ${chosen.length} aksi?',
      message: 'File akan dipindah/dibuat sesuai rencana.'
          '${deletes > 0 ? '\n\n$deletes file akan dipindah ke Sampah (bisa di-Undo di Riwayat).' : ''}',
      okLabel: 'Eksekusi',
    );
    if (!ok || !mounted) return;

    setState(() => _working = true);
    final res = await _executor.execute(chosen);
    if (!mounted) return;
    _plan.actions.removeWhere(
      (a) => a.selected && !res.errors.any((e) => e.startsWith(p.basename(a.path))),
    );
    setState(() => _working = false);

    if (res.errors.isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Sebagian gagal'),
          content: SingleChildScrollView(child: Text(res.errors.join('\n'))),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
    }
    if (!mounted) return;
    Navigator.of(context).pop(res.success);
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

  Color _tint(ActionType t) {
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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = _visible;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tinjau rencana'),
        actions: [
          TextButton(
            onPressed: _working
                ? null
                : () => setState(() {
                      final all = items.every((a) => a.selected);
                      for (final a in items) {
                        a.selected = !all;
                      }
                    }),
            child: Text(items.isNotEmpty && items.every((a) => a.selected) ? 'Kosongkan' : 'Pilih semua'),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_working) const LinearProgressIndicator(),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              children: [
                _filterChip('Semua (${_plan.actions.length})', null),
                if (_count(ActionType.move) > 0) _filterChip('Pindah (${_count(ActionType.move)})', ActionType.move),
                if (_count(ActionType.delete) > 0)
                  _filterChip('Hapus (${_count(ActionType.delete)})', ActionType.delete),
                if (_count(ActionType.createFolder) > 0)
                  _filterChip('Folder (${_count(ActionType.createFolder)})', ActionType.createFolder),
              ],
            ),
          ),
          if (_count(ActionType.delete) > 0)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.errorContainer.withAlpha(140),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 18, color: cs.onErrorContainer),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Aksi hapus tidak dicentang otomatis. File yang dihapus masuk Sampah dan bisa di-Undo.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onErrorContainer),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: items.isEmpty
                ? const Center(child: Text('Tidak ada aksi.'))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    itemCount: items.length,
                    itemBuilder: (_, i) => _tile(items[i]),
                  ),
          ),
          Container(
            decoration: BoxDecoration(
              color: cs.surface,
              border: Border(top: BorderSide(color: cs.outlineVariant.withAlpha(120))),
            ),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: SafeArea(
              top: false,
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

  Widget _filterChip(String label, ActionType? t) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: _filter == t,
        onSelected: (_) => setState(() => _filter = t),
      ),
    );
  }

  Widget _tile(PlannedAction a) {
    final cs = Theme.of(context).colorScheme;
    final tint = _tint(a.type);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: a.selected ? tint : cs.outlineVariant,
          width: a.selected ? 1.5 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _working ? null : () => setState(() => a.selected = !a.selected),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: tint.withAlpha(32),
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
                          child: Text(
                            '→ ${a.destination}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tint),
                          ),
                        ),
                      if (a.type != ActionType.createFolder)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            'Dari: ${a.path}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant),
                          ),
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
                  onChanged: _working ? null : (v) => setState(() => a.selected = v ?? false),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
