import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// Dinaikkan setiap kali isi file system berubah (explorer & riwayat ikut refresh).
final ValueNotifier<int> fsChanged = ValueNotifier<int>(0);
void notifyFsChanged() => fsChanged.value++;

/// Folder sampah internal: hapus = pindah ke sini, sehingga bisa di-Undo.
const trashDirPath = '/storage/emulated/0/.AFileTrash';

Future<void> _zipTask(List<String> args) async {
  // args[0] = zip output, args[1..] = sumber
  final encoder = ZipFileEncoder();
  encoder.create(args[0]);
  for (final src in args.sublist(1)) {
    if (FileSystemEntity.isDirectorySync(src)) {
      await encoder.addDirectory(Directory(src));
    } else {
      await encoder.addFile(File(src));
    }
  }
  encoder.close();
}

Future<void> _unzipTask(List<String> args) async {
  await extractFileToDisk(args[0], args[1]);
}

class FileOpsService {
  /// Path yang belum dipakai: "a.txt" -> "a (1).txt".
  String uniquePath(String path) {
    if (exists(path)) {
      final dir = p.dirname(path);
      final ext = p.extension(path);
      final base = p.basenameWithoutExtension(path);
      int i = 1;
      String candidate;
      do {
        candidate = p.join(dir, '$base ($i)$ext');
        i++;
      } while (FileSystemEntity.typeSync(candidate, followLinks: false) !=
          FileSystemEntityType.notFound);
      return candidate;
    }
    return path;
  }

  bool exists(String path) =>
      FileSystemEntity.typeSync(path, followLinks: false) !=
      FileSystemEntityType.notFound;

  Future<void> _copyDir(Directory src, Directory dst) async {
    await dst.create(recursive: true);
    await for (final e in src.list(followLinks: false)) {
      final target = p.join(dst.path, p.basename(e.path));
      if (e is Directory) {
        await _copyDir(e, Directory(target));
      } else if (e is File) {
        await e.copy(target);
      }
    }
  }

  /// Salin file/folder ke folder [destDir]. Mengembalikan path hasil.
  Future<String> copyTo(String src, String destDir) async {
    final target = uniquePath(p.join(destDir, p.basename(src)));
    if (FileSystemEntity.isDirectorySync(src)) {
      if (p.isWithin(src, target)) {
        throw const FileSystemException('Tidak bisa menyalin folder ke dalam dirinya sendiri');
      }
      await _copyDir(Directory(src), Directory(target));
    } else {
      await File(src).copy(target);
    }
    return target;
  }

  /// Pindah ke folder [destDir]. Rename dulu; jika beda volume (internal -> SD) salin lalu hapus.
  Future<String> moveTo(String src, String destDir) async {
    await Directory(destDir).create(recursive: true);
    final target = uniquePath(p.join(destDir, p.basename(src)));
    final isDir = FileSystemEntity.isDirectorySync(src);
    if (isDir && (p.equals(src, target) || p.isWithin(src, target))) {
      throw const FileSystemException('Tidak bisa memindah folder ke dalam dirinya sendiri');
    }
    try {
      if (isDir) {
        await Directory(src).rename(target);
      } else {
        await File(src).rename(target);
      }
    } on FileSystemException {
      if (isDir) {
        await _copyDir(Directory(src), Directory(target));
        await Directory(src).delete(recursive: true);
      } else {
        await File(src).copy(target);
        await File(src).delete();
      }
    }
    return target;
  }

  /// Pindah ke path persis [exactTarget] (dipakai untuk Undo / rename).
  Future<String> moveExact(String src, String exactTarget) async {
    await Directory(p.dirname(exactTarget)).create(recursive: true);
    if (exists(exactTarget)) {
      throw FileSystemException('Sudah ada item dengan nama sama', exactTarget);
    }
    final isDir = FileSystemEntity.isDirectorySync(src);
    try {
      if (isDir) {
        await Directory(src).rename(exactTarget);
      } else {
        await File(src).rename(exactTarget);
      }
    } on FileSystemException {
      if (isDir) {
        await _copyDir(Directory(src), Directory(exactTarget));
        await Directory(src).delete(recursive: true);
      } else {
        await File(src).copy(exactTarget);
        await File(src).delete();
      }
    }
    return exactTarget;
  }

  Future<String> rename(String path, String newName) async {
    final target = p.join(p.dirname(path), newName);
    return moveExact(path, target);
  }

  Future<String> createFolder(String path) async {
    final d = Directory(path);
    await d.create(recursive: true);
    return d.path;
  }

  /// "Hapus" aman: pindahkan ke folder sampah. Mengembalikan path di sampah.
  Future<String> moveToTrash(String path) async {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    return moveTo(path, p.join(trashDirPath, '$stamp'));
  }

  Future<void> emptyTrash() async {
    final d = Directory(trashDirPath);
    if (await d.exists()) await d.delete(recursive: true);
  }

  Future<String> zip(List<String> sources, String outputZip) async {
    final out = uniquePath(outputZip);
    await compute(_zipTask, <String>[out, ...sources]);
    return out;
  }

  Future<void> unzip(String zipPath, String outDir) async {
    await compute(_unzipTask, <String>[zipPath, outDir]);
  }
}
