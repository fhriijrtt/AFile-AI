import 'dart:io';

import 'package:path/path.dart' as p;

import '../core/models.dart';
import 'file_ops_service.dart';
import 'history_service.dart';

class ExecutionResult {
  final int success;
  final List<String> errors;
  const ExecutionResult(this.success, this.errors);
}

/// Mengeksekusi rencana AI. Hanya dipanggil setelah user menekan "Konfirmasi & Eksekusi".
class PlanExecutorService {
  PlanExecutorService({FileOpsService? ops, HistoryService? history})
      : _ops = ops ?? FileOpsService(),
        _history = history ?? HistoryService();

  final FileOpsService _ops;
  final HistoryService _history;

  String _id() => DateTime.now().microsecondsSinceEpoch.toString();

  Future<ExecutionResult> execute(List<PlannedAction> actions) async {
    int ok = 0;
    final errors = <String>[];
    final log = <HistoryEntry>[];

    // Urutan aman: buat folder -> pindah -> hapus (ke sampah).
    final ordered = [
      ...actions.where((a) => a.type == ActionType.createFolder),
      ...actions.where((a) => a.type == ActionType.move),
      ...actions.where((a) => a.type == ActionType.delete),
    ];

    for (final a in ordered) {
      try {
        switch (a.type) {
          case ActionType.createFolder:
            final existed = _ops.exists(a.path);
            await _ops.createFolder(a.path);
            if (!existed) {
              log.add(HistoryEntry(
                id: _id(),
                time: DateTime.now(),
                kind: HistoryKind.mkdir,
                from: '',
                to: a.path,
              ));
            }
            break;
          case ActionType.move:
            if (!_ops.exists(a.path)) throw 'Sumber tidak ada';
            final to = await _ops.moveTo(a.path, a.destination);
            log.add(HistoryEntry(
              id: _id(),
              time: DateTime.now(),
              kind: HistoryKind.move,
              from: a.path,
              to: to,
            ));
            break;
          case ActionType.delete:
            if (!_ops.exists(a.path)) throw 'Sumber tidak ada';
            final to = await _ops.moveToTrash(a.path);
            log.add(HistoryEntry(
              id: _id(),
              time: DateTime.now(),
              kind: HistoryKind.trash,
              from: a.path,
              to: to,
            ));
            break;
        }
        ok++;
      } catch (e) {
        errors.add('${p.basename(a.path)}: $e');
      }
    }

    await _history.add(log);
    notifyFsChanged();
    return ExecutionResult(ok, errors);
  }

  /// Undo satu entri riwayat.
  Future<void> undo(HistoryEntry e) async {
    switch (e.kind) {
      case HistoryKind.move:
      case HistoryKind.trash:
        if (!_ops.exists(e.to)) throw 'File hasil pindahan sudah tidak ada';
        if (_ops.exists(e.from)) throw 'Lokasi asal sudah terisi item lain';
        await _ops.moveExact(e.to, e.from);
        break;
      case HistoryKind.mkdir:
        // Hanya hapus bila folder masih kosong.
        final d = e.to;
        if (_ops.exists(d)) {
          await _deleteIfEmpty(d);
        }
        break;
    }
    await _history.markUndone(e.id);
    notifyFsChanged();
  }

  Future<void> _deleteIfEmpty(String dir) async {
    final d = Directory(dir);
    if (await d.list().isEmpty) await d.delete();
  }
}
