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
      message: 'Semua file yang dihapus lewat AFile AI akan dihapus permanen dan tidak bisa di-Undo lagi.',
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

  (IconData, String) _describe(HistoryEntry e) {
    switch (e.kind) {
      case HistoryKind.move:
        return (Icons.drive_file_move, 'Pindah: ${p.basename(e.from)}');
      case HistoryKind.trash:
        return (Icons.delete, 'Hapus: ${p.basename(e.from)}');
      case HistoryKind.mkdir:
        return (Icons.create_new_folder, 'Buat folder: ${p.basename(e.to)}');
    }
  }

  @override
  Widget build(BuildContext context) {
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
              ? const Center(child: Text('Belum ada riwayat'))
              : ListView.separated(
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final e = _items[i];
                    final (icon, title) = _describe(e);
                    return ListTile(
                      leading: Icon(icon),
                      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        '${formatDate(e.time)}\n${e.kind == HistoryKind.mkdir ? e.to : '${e.from}\n→ ${e.to}'}',
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                      ),
                      isThreeLine: true,
                      trailing: e.undone
                          ? const Text('Di-undo')
                          : TextButton(onPressed: () => _undo(e), child: const Text('Undo')),
                    );
                  },
                ),
    );
  }
}
