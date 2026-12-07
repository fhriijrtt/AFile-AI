import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/models.dart';
import '../core/utils.dart';

class StorageScannerService {
  static const _projectMarkers = <String>{
    'pubspec.yaml',
    'package.json',
    'pom.xml',
    'build.gradle',
    'build.gradle.kts',
    'Cargo.toml',
    'go.mod',
    'requirements.txt',
    '.git',
  };
  static const _skipDirs = <String>{'Android', 'LOST.DIR', '.thumbnails'};
  static final _sdPattern = RegExp(r'^[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}$');

  /// Deteksi penyimpanan internal (/storage/emulated/0) dan SD Card (/storage/XXXX-XXXX).
  Future<List<StorageRoot>> detectRoots() async {
    final roots = <StorageRoot>[];
    void add(String path, String label, bool removable) {
      if (!roots.any((r) => r.path == path)) {
        roots.add(StorageRoot(path, label, removable));
      }
    }

    if (await Directory('/storage/emulated/0').exists()) {
      add('/storage/emulated/0', 'Internal', false);
    }

    try {
      final dirs = await getExternalStorageDirectories();
      for (final d in dirs ?? <Directory>[]) {
        final idx = d.path.indexOf('/Android/');
        if (idx <= 0) continue;
        final root = d.path.substring(0, idx);
        if (root == '/storage/emulated/0') {
          add(root, 'Internal', false);
        } else {
          add(root, 'SD Card', true);
        }
      }
    } catch (_) {}

    try {
      await for (final e in Directory('/storage').list(followLinks: false)) {
        if (_sdPattern.hasMatch(p.basename(e.path))) {
          add(e.path, 'SD Card', true);
        }
      }
    } catch (_) {}

    return roots;
  }

  /// Daftar isi satu folder (folder dulu, lalu nama A-Z).
  Future<List<FileItem>> listDirectory(String path) async {
    final out = <FileItem>[];
    final entities = await Directory(path).list(followLinks: false).toList();
    for (final e in entities) {
      try {
        final st = await e.stat();
        final isDir = st.type == FileSystemEntityType.directory;
        out.add(FileItem(
          path: e.path,
          name: p.basename(e.path),
          isDir: isDir,
          size: isDir ? 0 : st.size,
          modified: st.modified,
        ));
      } catch (_) {}
    }
    out.sort((a, b) {
      if (a.isDir != b.isDir) return a.isDir ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return out;
  }

  /// Total ukuran folder (rekursif).
  Future<int> dirSize(String path) async {
    int total = 0;
    final stream =
        Directory(path).list(recursive: true, followLinks: false).handleError((_) {});
    await for (final e in stream) {
      if (e is File) {
        try {
          total += await e.length();
        } catch (_) {}
      }
    }
    return total;
  }

  Future<String> md5Of(String path) async {
    final digest = await md5.bind(File(path).openRead()).first;
    return digest.toString();
  }

  /// Memindai metadata saja (tanpa isi file) untuk dikirim ke AI.
  Future<AuditScan> scanForAudit(
    List<String> roots, {
    int maxEntries = 500,
    int maxDepth = 4,
    int maxHashFiles = 300,
    void Function(String status)? onProgress,
  }) async {
    final entries = <FileItem>[];
    for (final r in roots) {
      if (entries.length >= maxEntries) break;
      onProgress?.call('Memindai $r');
      await _walk(Directory(r), 0, maxDepth, entries, maxEntries, onProgress);
    }

    onProgress?.call('Mencari duplikat (MD5)...');
    final groups = await _findDuplicates(entries, maxHashFiles);
    return AuditScan(entries: entries, duplicateGroups: groups, roots: roots);
  }

  Future<void> _walk(
    Directory dir,
    int depth,
    int maxDepth,
    List<FileItem> out,
    int max,
    void Function(String)? onProgress,
  ) async {
    if (out.length >= max || depth > maxDepth) return;
    List<FileSystemEntity> children;
    try {
      children = await dir.list(followLinks: false).toList();
    } catch (_) {
      return;
    }

    // Folder project terbengkalai dianggap satu unit (tidak ditelusuri ke dalam).
    if (depth > 0 &&
        children.any((c) => _projectMarkers.contains(p.basename(c.path)))) {
      try {
        final st = await dir.stat();
        out.add(FileItem(
          path: dir.path,
          name: p.basename(dir.path),
          isDir: true,
          size: await dirSize(dir.path),
          modified: st.modified,
          isProject: true,
        ));
      } catch (_) {}
      return;
    }

    for (final c in children) {
      if (out.length >= max) break;
      final name = p.basename(c.path);
      if (name.startsWith('.')) continue;
      try {
        if (c is Directory) {
          if (_skipDirs.contains(name)) continue;
          await _walk(c, depth + 1, maxDepth, out, max, onProgress);
        } else if (c is File) {
          final st = await c.stat();
          out.add(FileItem(
            path: c.path,
            name: name,
            isDir: false,
            size: st.size,
            modified: st.modified,
          ));
        }
      } catch (_) {}
    }
  }

  Future<List<List<FileItem>>> _findDuplicates(
    List<FileItem> entries,
    int maxHashFiles,
  ) async {
    final bySize = <int, List<FileItem>>{};
    for (final e in entries) {
      if (e.isDir || e.size <= 0 || !mediaExts.contains(e.ext)) continue;
      bySize.putIfAbsent(e.size, () => []).add(e);
    }

    final result = <List<FileItem>>[];
    int hashed = 0;
    for (final candidates in bySize.values) {
      if (candidates.length < 2) continue;
      final byHash = <String, List<FileItem>>{};
      for (final f in candidates) {
        if (hashed >= maxHashFiles) break;
        try {
          final h = await md5Of(f.path);
          hashed++;
          byHash.putIfAbsent(h, () => []).add(f);
        } catch (_) {}
      }
      for (final g in byHash.values) {
        if (g.length >= 2) result.add(g);
      }
    }
    return result;
  }
}
