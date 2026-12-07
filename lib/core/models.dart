enum ActionType { move, delete, createFolder }

ActionType? actionTypeFromString(String s) {
  switch (s.toUpperCase()) {
    case 'MOVE':
      return ActionType.move;
    case 'DELETE':
      return ActionType.delete;
    case 'CREATE_FOLDER':
      return ActionType.createFolder;
  }
  return null;
}

String actionTypeLabel(ActionType t) {
  switch (t) {
    case ActionType.move:
      return 'Pindah';
    case ActionType.delete:
      return 'Hapus (ke Sampah)';
    case ActionType.createFolder:
      return 'Buat Folder';
  }
}

class StorageRoot {
  final String path;
  final String label;
  final bool removable;
  const StorageRoot(this.path, this.label, this.removable);
}

class FileItem {
  final String path;
  final String name;
  final bool isDir;
  final int size;
  final DateTime modified;
  final bool isProject;

  const FileItem({
    required this.path,
    required this.name,
    required this.isDir,
    required this.size,
    required this.modified,
    this.isProject = false,
  });

  String get ext {
    if (isDir) return '';
    final i = name.lastIndexOf('.');
    if (i <= 0 || i == name.length - 1) return '';
    return name.substring(i + 1).toLowerCase();
  }
}

class AuditScan {
  final List<FileItem> entries;

  /// Grup file duplikat (hash MD5 sama). Setiap grup berisi >= 2 file.
  final List<List<FileItem>> duplicateGroups;
  final List<String> roots;

  const AuditScan({
    required this.entries,
    required this.duplicateGroups,
    required this.roots,
  });

  Set<String> get knownPaths => entries.map((e) => e.path).toSet();
}

class PlannedAction {
  final ActionType type;

  /// MOVE/DELETE: path sumber. CREATE_FOLDER: path folder yang dibuat.
  final String path;

  /// MOVE: folder tujuan. Lainnya: kosong.
  final String destination;
  final String reason;
  bool selected;

  PlannedAction({
    required this.type,
    required this.path,
    required this.destination,
    required this.reason,
    this.selected = false,
  });
}

class OrganizerPlan {
  final String summary;
  final List<PlannedAction> actions;
  const OrganizerPlan(this.summary, this.actions);
}

enum HistoryKind { move, trash, mkdir }

class HistoryEntry {
  final String id;
  final DateTime time;
  final HistoryKind kind;
  final String from;
  final String to;
  bool undone;

  HistoryEntry({
    required this.id,
    required this.time,
    required this.kind,
    required this.from,
    required this.to,
    this.undone = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'time': time.toIso8601String(),
        'kind': kind.name,
        'from': from,
        'to': to,
        'undone': undone,
      };

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
        id: j['id'] as String,
        time: DateTime.parse(j['time'] as String),
        kind: HistoryKind.values.firstWhere(
          (k) => k.name == j['kind'],
          orElse: () => HistoryKind.move,
        ),
        from: j['from'] as String,
        to: j['to'] as String,
        undone: (j['undone'] as bool?) ?? false,
      );
}
