import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../core/models.dart';
import '../core/utils.dart';
import '../services/file_ops_service.dart';
import '../services/history_service.dart';
import '../services/storage_scanner_service.dart';
import 'dialogs.dart';
import 'file_visuals.dart';

class ExplorerPage extends StatefulWidget {
  const ExplorerPage({super.key});

  @override
  State<ExplorerPage> createState() => _ExplorerPageState();
}

class _ExplorerPageState extends State<ExplorerPage> {
  final _scanner = StorageScannerService();
  final _ops = FileOpsService();
  final _history = HistoryService();

  List<StorageRoot> _roots = [];
  StorageRoot? _root;
  String _path = '';
  List<FileItem> _items = [];
  final Set<String> _selected = {};
  List<String> _clipboard = [];
  bool _cut = false;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  bool _searching = false;
  String _query = '';
  final _searchCtl = TextEditingController();

  bool get _isRoot => _root != null && p.equals(_path, _root!.path);
  bool get _selecting => _selected.isNotEmpty;

  @override
  void initState() {
    super.initState();
    fsChanged.addListener(_reload);
    _init();
  }

  @override
  void dispose() {
    fsChanged.removeListener(_reload);
    _searchCtl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final roots = await _scanner.detectRoots();
    if (!mounted) return;
    if (roots.isEmpty) {
      setState(() {
        _loading = false;
        _error = 'Penyimpanan tidak ditemukan';
      });
      return;
    }
    _roots = roots;
    _root = roots.first;
    await _open(roots.first.path);
  }

  Future<void> _reload() async {
    if (_path.isNotEmpty) await _open(_path, keepSelection: false, resetSearch: false);
  }

  Future<void> _open(String path, {bool keepSelection = false, bool resetSearch = true}) async {
    setState(() {
      _loading = true;
      _error = null;
      if (resetSearch) {
        _searching = false;
        _query = '';
        _searchCtl.clear();
      }
    });
    try {
      final items = await _scanner.listDirectory(path);
      if (!mounted) return;
      setState(() {
        _path = path;
        _items = items;
        _loading = false;
        if (!keepSelection) _selected.clear();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Tidak bisa membuka folder: $e';
      });
    }
  }

  void _up() {
    if (_isRoot) return;
    _open(p.dirname(_path));
  }

  void _toggle(FileItem it) {
    setState(() {
      if (!_selected.add(it.path)) _selected.remove(it.path);
    });
  }

  Future<void> _tap(FileItem it) async {
    if (_selecting) {
      _toggle(it);
      return;
    }
    if (it.isDir) {
      await _open(it.path);
    } else if (archiveExts.contains(it.ext)) {
      final ok = await confirmDialog(
        context,
        title: 'Ekstrak ZIP',
        message: 'Ekstrak "${it.name}" ke folder ini?',
        okLabel: 'Ekstrak',
      );
      if (ok) {
        final out = _ops.uniquePath(p.join(_path, p.basenameWithoutExtension(it.name)));
        await _run(() => _ops.unzip(it.path, out), 'Diekstrak ke ${p.basename(out)}');
      }
    } else {
      _info(it);
    }
  }

  Future<void> _run(Future<void> Function() job, String okMsg) async {
    setState(() => _busy = true);
    try {
      await job();
      if (mounted) showSnack(context, okMsg);
    } catch (e) {
      if (mounted) showSnack(context, 'Gagal: $e');
    }
    if (mounted) setState(() => _busy = false);
    notifyFsChanged();
  }

  void _copy({required bool cut}) {
    setState(() {
      _clipboard = _selected.toList();
      _cut = cut;
      _selected.clear();
    });
    showSnack(context, '${_clipboard.length} item ${cut ? 'dipotong' : 'disalin'}');
  }

  Future<void> _paste() async {
    final items = List<String>.from(_clipboard);
    final cut = _cut;
    await _run(() async {
      final entries = <HistoryEntry>[];
      for (final src in items) {
        if (cut) {
          final to = await _ops.moveTo(src, _path);
          entries.add(HistoryEntry(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            time: DateTime.now(),
            kind: HistoryKind.move,
            from: src,
            to: to,
          ));
        } else {
          await _ops.copyTo(src, _path);
        }
      }
      await _history.add(entries);
    }, cut ? 'Dipindahkan' : 'Disalin');
    if (cut) setState(() => _clipboard = []);
  }

  Future<void> _delete() async {
    final paths = _selected.toList();
    final ok = await confirmDialog(
      context,
      title: 'Hapus ${paths.length} item?',
      message: 'Item dipindah ke Sampah Yara AI dan bisa dikembalikan lewat Riwayat.',
      okLabel: 'Hapus',
    );
    if (!ok) return;
    await _run(() async {
      final entries = <HistoryEntry>[];
      for (final src in paths) {
        final to = await _ops.moveToTrash(src);
        entries.add(HistoryEntry(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          time: DateTime.now(),
          kind: HistoryKind.trash,
          from: src,
          to: to,
        ));
      }
      await _history.add(entries);
    }, 'Dihapus (ke Sampah)');
  }

  Future<void> _rename() async {
    if (_selected.length != 1) return;
    final src = _selected.first;
    final name = await promptText(context, title: 'Ubah nama', initial: p.basename(src));
    if (name == null || name == p.basename(src)) return;
    await _run(() async {
      final to = await _ops.rename(src, name);
      await _history.add([
        HistoryEntry(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          time: DateTime.now(),
          kind: HistoryKind.move,
          from: src,
          to: to,
        )
      ]);
    }, 'Nama diubah');
  }

  Future<void> _zip() async {
    final srcs = _selected.toList();
    final base = srcs.length == 1 ? p.basenameWithoutExtension(srcs.first) : 'Arsip';
    final name = await promptText(context, title: 'Nama ZIP', initial: '$base.zip');
    if (name == null) return;
    final fileName = name.toLowerCase().endsWith('.zip') ? name : '$name.zip';
    await _run(() async {
      await _ops.zip(srcs, p.join(_path, fileName));
    }, 'ZIP dibuat');
  }

  Future<void> _newFolder() async {
    final name = await promptText(context, title: 'Folder baru');
    if (name == null) return;
    final target = p.join(_path, name);
    await _run(() async {
      final existed = _ops.exists(target);
      await _ops.createFolder(target);
      if (!existed) {
        await _history.add([
          HistoryEntry(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            time: DateTime.now(),
            kind: HistoryKind.mkdir,
            from: '',
            to: target,
          )
        ]);
      }
    }, 'Folder dibuat');
  }

  Future<void> _info(FileItem it) async {
    int? size = it.isDir ? null : it.size;
    final path = it.path;
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          if (it.isDir && size == null) {
            _scanner.dirSize(path).then((v) {
              if (ctx.mounted) setD(() => size = v);
            });
          }
          return AlertDialog(
            title: Text(it.name),
            content: Text(
              'Path: ${it.path}\n'
              'Ukuran: ${size == null ? 'menghitung...' : formatBytes(size!)}\n'
              'Diubah: ${formatDate(it.modified)}',
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup'))],
          );
        },
      ),
    );
  }

  List<FileItem> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _items;
    return _items.where((e) => e.name.toLowerCase().contains(q)).toList();
  }

  List<MapEntry<String, String>> _crumbs() {
    final root = _root;
    if (root == null) return const [];
    final out = <MapEntry<String, String>>[MapEntry(root.label, root.path)];
    final rel = p.relative(_path, from: root.path);
    if (rel != '.' && !rel.startsWith('..')) {
      var acc = root.path;
      for (final part in p.split(rel)) {
        acc = p.join(acc, part);
        out.add(MapEntry(part, acc));
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PopScope(
      canPop: _isRoot && !_selecting && !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_selecting) {
          setState(_selected.clear);
        } else if (_searching) {
          setState(() {
            _searching = false;
            _query = '';
            _searchCtl.clear();
          });
        } else {
          _up();
        }
      },
      child: Scaffold(
        appBar: _selecting ? _selectionBar() : _normalBar(),
        body: Column(
          children: [
            if (_busy) const LinearProgressIndicator(),
            if (_roots.isNotEmpty) _storageRow(),
            _breadcrumb(cs),
            Expanded(child: _body()),
          ],
        ),
        bottomNavigationBar: _selecting ? _selectionActions(cs) : null,
        floatingActionButton: _selecting
            ? null
            : _clipboard.isEmpty
                ? FloatingActionButton(
                    tooltip: 'Folder baru',
                    onPressed: _busy ? null : _newFolder,
                    child: const Icon(Icons.create_new_folder_rounded),
                  )
                : FloatingActionButton.extended(
                    onPressed: _busy ? null : _paste,
                    icon: const Icon(Icons.content_paste_rounded),
                    label: Text('Tempel (${_clipboard.length})'),
                  ),
      ),
    );
  }

  Widget _storageRow() {
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        children: [
          for (final r in _roots)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: Icon(r.removable ? Icons.sd_card_rounded : Icons.smartphone_rounded, size: 18),
                label: Text(r.label),
                selected: _root?.path == r.path,
                onSelected: (_) {
                  _root = r;
                  _open(r.path);
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _breadcrumb(ColorScheme cs) {
    final crumbs = _crumbs();
    if (crumbs.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 40,
      child: LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: c.maxWidth - 16),
            child: Row(
              children: [
                for (int i = 0; i < crumbs.length; i++) ...[
                  if (i > 0) Icon(Icons.chevron_right_rounded, size: 18, color: cs.onSurfaceVariant),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: i == crumbs.length - 1 ? null : () => _open(crumbs[i].value),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      child: Text(
                        crumbs[i].key,
                        style: TextStyle(
                          fontWeight: i == crumbs.length - 1 ? FontWeight.w700 : FontWeight.w500,
                          color: i == crumbs.length - 1 ? cs.primary : cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _normalBar() {
    if (_searching) {
      return AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => setState(() {
            _searching = false;
            _query = '';
            _searchCtl.clear();
          }),
        ),
        title: TextField(
          controller: _searchCtl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Cari di folder ini', border: InputBorder.none),
          onChanged: (v) => setState(() => _query = v),
        ),
        actions: [
          if (_query.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: () => setState(() {
                _query = '';
                _searchCtl.clear();
              }),
            ),
        ],
      );
    }
    return AppBar(
      title: Text(_isRoot || _root == null ? 'File' : p.basename(_path)),
      leading: _isRoot || _root == null
          ? null
          : IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: _up),
      actions: [
        IconButton(
          tooltip: 'Cari',
          icon: const Icon(Icons.search_rounded),
          onPressed: () => setState(() => _searching = true),
        ),
        IconButton(
          tooltip: 'Muat ulang',
          icon: const Icon(Icons.refresh_rounded),
          onPressed: _reload,
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  PreferredSizeWidget _selectionBar() => AppBar(
        leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => setState(_selected.clear)),
        title: Text('${_selected.length} dipilih'),
        actions: [
          IconButton(
            tooltip: 'Pilih semua',
            icon: const Icon(Icons.select_all_rounded),
            onPressed: () => setState(() => _selected.addAll(_items.map((e) => e.path))),
          ),
          if (_selected.length == 1)
            IconButton(
              tooltip: 'Info',
              icon: const Icon(Icons.info_outline_rounded),
              onPressed: () {
                final it = _items.firstWhere((e) => e.path == _selected.first);
                _info(it);
              },
            ),
        ],
      );

  Widget _selectionActions(ColorScheme cs) {
    Widget act(IconData icon, String label, VoidCallback? onTap, {Color? color}) {
      return Expanded(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: onTap == null ? cs.outline : (color ?? cs.onSurface)),
                const SizedBox(height: 2),
                Text(label,
                    style: TextStyle(
                      fontSize: 11,
                      color: onTap == null ? cs.outline : (color ?? cs.onSurface),
                    )),
              ],
            ),
          ),
        ),
      );
    }

    return Material(
      color: cs.surfaceContainerHighest,
      elevation: 3,
      child: Row(
        children: [
          act(Icons.copy_rounded, 'Salin', () => _copy(cut: false)),
          act(Icons.content_cut_rounded, 'Potong', () => _copy(cut: true)),
          act(Icons.drive_file_rename_outline_rounded, 'Nama', _selected.length == 1 ? _rename : null),
          act(Icons.folder_zip_rounded, 'ZIP', _zip),
          act(Icons.delete_outline_rounded, 'Hapus', _delete, color: cs.error),
        ],
      ),
    );
  }

  Widget _empty(IconData icon, String text) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 64, color: cs.outline),
          const SizedBox(height: 12),
          Text(text, style: TextStyle(color: cs.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return _empty(Icons.error_outline_rounded, _error!);
    final items = _filtered;
    if (items.isEmpty) {
      return _query.isNotEmpty
          ? _empty(Icons.search_off_rounded, 'Tidak ada hasil untuk "$_query"')
          : _empty(Icons.folder_open_rounded, 'Folder kosong');
    }
    final cs = Theme.of(context).colorScheme;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 88),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final it = items[i];
        final sel = _selected.contains(it.path);
        final v = visualFor(it);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 1),
          child: ListTile(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            tileColor: sel ? cs.primaryContainer.withAlpha(150) : null,
            leading: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: sel ? cs.primary : v.color.withAlpha(36),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(sel ? Icons.check_rounded : v.icon, color: sel ? cs.onPrimary : v.color),
            ),
            title: Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              it.isDir ? formatDate(it.modified) : '${formatBytes(it.size)} • ${formatDate(it.modified)}',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
            trailing: it.isDir && !_selecting
                ? Icon(Icons.chevron_right_rounded, color: cs.outline)
                : null,
            onTap: () => _tap(it),
            onLongPress: () => _toggle(it),
          ),
        );
      },
    );
  }
}
