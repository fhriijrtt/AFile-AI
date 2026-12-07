import 'package:flutter/material.dart';

import '../core/models.dart';

/// Ikon + warna per jenis file (gaya file manager umumnya).
class FileVisual {
  const FileVisual(this.icon, this.color);
  final IconData icon;
  final Color color;
}

const _codeExts = <String>{
  'dart', 'js', 'ts', 'html', 'css', 'json', 'py', 'java', 'kt', 'md', 'xml',
  'yaml', 'yml', 'sh', 'c', 'cpp', 'h', 'php', 'sql',
};
const _docExts = <String>{'doc', 'docx', 'txt', 'rtf', 'odt'};
const _sheetExts = <String>{'xls', 'xlsx', 'csv'};
const _slideExts = <String>{'ppt', 'pptx'};
const _audioExts = <String>{'mp3', 'm4a', 'wav', 'ogg', 'flac', 'aac'};
const _imageExts = <String>{'jpg', 'jpeg', 'png', 'gif', 'webp', 'heic', 'bmp'};
const _videoExts = <String>{'mp4', 'mkv', 'mov', 'avi', 'webm', '3gp'};
const _archiveExts = <String>{'zip', 'rar', '7z', 'tar', 'gz'};

FileVisual visualFor(FileItem it) {
  if (it.isDir) {
    return FileVisual(it.isProject ? Icons.folder_special_rounded : Icons.folder_rounded, const Color(0xFFF2A900));
  }
  final e = it.ext;
  if (_imageExts.contains(e)) return const FileVisual(Icons.image_rounded, Color(0xFF1FA463));
  if (_videoExts.contains(e)) return const FileVisual(Icons.movie_rounded, Color(0xFFE5484D));
  if (_audioExts.contains(e)) return const FileVisual(Icons.audiotrack_rounded, Color(0xFFD6409F));
  if (_archiveExts.contains(e)) return const FileVisual(Icons.folder_zip_rounded, Color(0xFFF2780C));
  if (e == 'apk') return const FileVisual(Icons.android_rounded, Color(0xFF2FAE60));
  if (e == 'pdf') return const FileVisual(Icons.picture_as_pdf_rounded, Color(0xFFE5484D));
  if (_codeExts.contains(e)) return const FileVisual(Icons.code_rounded, Color(0xFF3E63DD));
  if (_sheetExts.contains(e)) return const FileVisual(Icons.table_chart_rounded, Color(0xFF1FA463));
  if (_slideExts.contains(e)) return const FileVisual(Icons.slideshow_rounded, Color(0xFFF2780C));
  if (_docExts.contains(e)) return const FileVisual(Icons.description_rounded, Color(0xFF2F80ED));
  return const FileVisual(Icons.insert_drive_file_rounded, Color(0xFF7B8794));
}
