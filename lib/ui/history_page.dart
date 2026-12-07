import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../core/models.dart';
import '../core/utils.dart';
import '../services/file_ops_service.dart';
import '../services/history_service.dart';
import '../services/plan_executor_service.dart';
import 'dialogs.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final _history = HistoryService();
  final _executor = PlanExecutorService();
  List<HistoryEntry> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    fsChanged.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    fsChanged.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final l = await _history.load();
    if (!mounted) return;
    setState(() {
      _items = l;
      _loading = false;
    });
  }

  Future<void> _undo(HistoryEntry e) async {
    try {
      await _executor.undo(e);
      if (mounted) showSnack(context, 'Undo berhasil');
    } catch (err) {
      if (mounted) showSnack(context, 'Undo gagal: $err');
    }
    await _load();
  }

  Future<void> _emptyTrash() async {
    final ok = await confirmDialog(
      context,
      title: 'Kosongkan sampah?',
      message: 'Semua file yang dihapus lewat Yara AI akan dihapus permanen dan tidak bisa di-Undo lagi.',
      okLabel: 'Kosongkan',
    );
    if (!ok) return;
    await FileOpsService().emptyTrash();
    if (mounted) showSnack(context, 'Sampah dikosongkan');
  }

  Future<void> _clear() async {
    final ok = await confirmDialog(
      context,
      title: 'Hapus riwayat?',
      message: 'Log riwayat dihapus (file tidak berubah). Undo tidak tersedia lagi.',
      okLabel: 'Hapus',
    );
    if (!ok) return;
    await _history.clear();
    await _load();
  }

  (IconData, String, Color) _describe(HistoryEntry e) {
    switch (e.kind) {
      case HistoryKind.move:
        return (Icons.drive_file_move_rounded, 'Pindah: ${p.basename(e.from)}', const Color(0xFF3E63DD));
      case HistoryKind.trash:
        return (Icons.delete_outline_rounded, 'Hapus: ${p.basename(e.from)}', const Color(0xFFE5484D));
      case HistoryKind.mkdir:
        return (Icons.create_new_folder_rounded, 'Buat folder: ${p.basename(e.to)}', const Color(0xFF1FA463));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) => v == 'trash' ? _emptyTrash() : _clear(),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'trash', child: Text('Kosongkan sampah')),
              PopupMenuItem(value: 'clear', child: Text('Hapus riwayat')),
            ],
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.history_rounded, size: 64, color: cs.outline),
                      const SizedBox(height: 12),
                      Text('Belum ada riwayat', style: TextStyle(color: cs.onSurfaceVariant)),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: _items.length,
                  itemBuilder: (_, i) {
                    final e = _items[i];
                    final (icon, title, color) = _describe(e);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest.withAlpha(110),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: color.withAlpha(36),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(icon, color: color, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w600)),
                                const SizedBox(height: 2),
                                Text(formatDate(e.time),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(color: cs.onSurfaceVariant)),
                                const SizedBox(height: 4),
                                Text(
                                  e.kind == HistoryKind.mkdir ? e.to : '${e.from}\n→ ${e.to}',
                                  maxLines: 4,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          e.undone
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 8, right: 6),
                                  child: Text('Di-undo',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelMedium
                                          ?.copyWith(color: cs.onSurfaceVariant)),
                                )
                              : FilledButton.tonal(
                                  onPressed: () => _undo(e),
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(horizontal: 14),
                                  ),
                                  child: const Text('Undo'),
                                ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
