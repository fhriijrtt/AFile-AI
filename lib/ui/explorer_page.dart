import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../core/models.dart';
import '../core/utils.dart';
import '../services/file_ops_service.dart';
import '../services/history_service.dart';
import '../services/storage_scanner_service.dart';
import 'dialogs.dart';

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
    if (_path.isNotEmpty) await _open(_path, keepSelection: false);
  }

  Future<void> _open(String path, {bool keepSelection = false}) async {
    setState(() {
      _loading = true;
      _error = null;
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
      message: 'Item dipindah ke Sampah AFile AI dan bisa dikembalikan lewat Riwayat.',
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

  IconData _icon(FileItem it) {
    if (it.isDir) return Icons.folder;
    final e = it.ext;
    if (imageExts.contains(e)) return Icons.image;
    if (videoExts.contains(e)) return Icons.movie;
    if (archiveExts.contains(e)) return Icons.archive;
    return Icons.insert_drive_file;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _isRoot && !_selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_selecting) {
          setState(_selected.clear);
        } else {
          _up();
        }
      },
      child: Scaffold(
        appBar: _selecting ? _selectionBar() : _normalBar(),
        body: Column(
          children: [
            if (_busy) const LinearProgressIndicator(),
            if (_roots.length > 1)
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  children: [
                    for (final r in _roots)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                        child: ChoiceChip(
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
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(_path, style: Theme.of(context).textTheme.bodySmall),
              ),
            ),
            Expanded(child: _body()),
          ],
        ),
        floatingActionButton: _clipboard.isEmpty
            ? null
            : FloatingActionButton.extended(
                onPressed: _busy ? null : _paste,
                icon: const Icon(Icons.content_paste),
                label: Text('Tempel (${_clipboard.length})'),
              ),
      ),
    );
  }

  PreferredSizeWidget _normalBar() => AppBar(
        title: const Text('AFile AI'),
        leading: _isRoot || _root == null
            ? null
            : IconButton(icon: const Icon(Icons.arrow_upward), onPressed: _up),
        actions: [
          IconButton(icon: const Icon(Icons.create_new_folder), onPressed: _newFolder),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _reload),
        ],
      );

  PreferredSizeWidget _selectionBar() => AppBar(
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(_selected.clear)),
        title: Text('${_selected.length} dipilih'),
        actions: [
          IconButton(
            icon: const Icon(Icons.select_all),
            onPressed: () => setState(() => _selected.addAll(_items.map((e) => e.path))),
          ),
          IconButton(icon: const Icon(Icons.copy), onPressed: () => _copy(cut: false)),
          IconButton(icon: const Icon(Icons.content_cut), onPressed: () => _copy(cut: true)),
          IconButton(icon: const Icon(Icons.delete), onPressed: _delete),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'rename') _rename();
              if (v == 'zip') _zip();
              if (v == 'info') {
                final it = _items.firstWhere((e) => e.path == _selected.first);
                _info(it);
              }
            },
            itemBuilder: (_) => [
              if (_selected.length == 1) const PopupMenuItem(value: 'rename', child: Text('Ubah nama')),
              if (_selected.length == 1) const PopupMenuItem(value: 'info', child: Text('Info & ukuran')),
              const PopupMenuItem(value: 'zip', child: Text('Kompres ke ZIP')),
            ],
          ),
        ],
      );

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error!));
    if (_items.isEmpty) return const Center(child: Text('Folder kosong'));
    return ListView.builder(
      itemCount: _items.length,
      itemBuilder: (_, i) {
        final it = _items[i];
        final sel = _selected.contains(it.path);
        return ListTile(
          selected: sel,
          leading: sel ? const Icon(Icons.check_circle) : Icon(_icon(it)),
          title: Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            it.isDir ? formatDate(it.modified) : '${formatBytes(it.size)} • ${formatDate(it.modified)}',
          ),
          onTap: () => _tap(it),
          onLongPress: () => _toggle(it),
        );
      },
    );
  }
}
