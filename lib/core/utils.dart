String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB', 'TB'];
  double v = bytes.toDouble();
  int i = -1;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  return '${v.toStringAsFixed(v >= 100 ? 0 : 1)} ${units[i]}';
}

String _two(int n) => n.toString().padLeft(2, '0');

String formatDate(DateTime d) =>
    '${d.year}-${_two(d.month)}-${_two(d.day)} ${_two(d.hour)}:${_two(d.minute)}';

const mediaExts = <String>{
  'jpg', 'jpeg', 'png', 'gif', 'webp', 'heic', 'bmp',
  'mp4', 'mkv', 'mov', 'avi', 'webm', '3gp', 'mp3', 'm4a', 'wav',
};

const imageExts = <String>{'jpg', 'jpeg', 'png', 'gif', 'webp', 'heic', 'bmp'};
const videoExts = <String>{'mp4', 'mkv', 'mov', 'avi', 'webm', '3gp'};
const archiveExts = <String>{'zip'};
