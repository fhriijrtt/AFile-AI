import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/models.dart';

/// Log riwayat pemindahan/penghapusan/pembuatan folder (dasar fitur Undo).
class HistoryService {
  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, 'history.json'));
  }

  Future<List<HistoryEntry>> load() async {
    try {
      final f = await _file();
      if (!await f.exists()) return [];
      final data = jsonDecode(await f.readAsString()) as List<dynamic>;
      final list = data
          .map((e) => HistoryEntry.fromJson(e as Map<String, dynamic>))
          .toList();
      list.sort((a, b) => b.time.compareTo(a.time));
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<void> _save(List<HistoryEntry> list) async {
    final f = await _file();
    await f.writeAsString(jsonEncode(list.map((e) => e.toJson()).toList()));
  }

  Future<void> add(List<HistoryEntry> newEntries) async {
    if (newEntries.isEmpty) return;
    final list = await load();
    list.addAll(newEntries);
    await _save(list);
  }

  Future<void> markUndone(String id) async {
    final list = await load();
    for (final e in list) {
      if (e.id == id) e.undone = true;
    }
    await _save(list);
  }

  Future<void> clear() async => _save([]);
}
