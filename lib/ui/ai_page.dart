import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../core/models.dart';
import '../services/gemini_organizer_service.dart';
import '../services/settings_service.dart';
import '../services/storage_scanner_service.dart';
import 'plan_review_page.dart';
import 'settings_page.dart';

class _Target {
  final String path;
  final String label;
  const _Target(this.path, this.label);
}

enum _Role { user, ai }

class _Msg {
  const _Msg({
    required this.role,
    this.text = '',
    this.isError = false,
    this.offerSettings = false,
    this.plan,
    this.scan,
  });

  final _Role role;
  final String text;
  final bool isError;
  final bool offerSettings;
  final OrganizerPlan? plan;
  final AuditScan? scan;
}

class _Suggestion {
  const _Suggestion(this.icon, this.label, this.instruction);
  final IconData icon;
  final String label;
  final String instruction;
}

const _suggestions = <_Suggestion>[
  _Suggestion(Icons.auto_awesome_rounded, 'Rapikan semua', ''),
  _Suggestion(Icons.copy_all_rounded, 'Cari file duplikat',
      'Fokus hanya pada file duplikat (grup MD5 identik). Jangan buat aksi lain.'),
  _Suggestion(Icons.code_rounded, 'Kumpulkan file coding',
      'Fokus hanya mengumpulkan file coding dan folder project ke Rapi/Coding.'),
  _Suggestion(Icons.photo_library_rounded, 'Foto & video nyasar',
      'Fokus hanya memindahkan foto dan video yang nyasar di Download/Documents ke Rapi/Foto atau Rapi/Video.'),
  _Suggestion(Icons.cleaning_services_rounded, 'Bersihkan sampah',
      'Fokus hanya pada sampah yang jelas (.tmp, .log, .cache, file 0 byte).'),
];

/// Tab Yara AI: antarmuka chat untuk audit & merapikan penyimpanan.
class AiPage extends StatefulWidget {
  const AiPage({super.key});

  @override
  State<AiPage> createState() => _AiPageState();
}

class _AiPageState extends State<AiPage> {
  final _scanner = StorageScannerService();
  final _gemini = GeminiOrganizerService();
  final _input = TextEditingController();
  final _scroll = ScrollController();

  final List<_Target> _targets = [];
  final Set<String> _chosen = {};
  final List<_Msg> _msgs = [];
  bool _working = false;
  String _status = '';

  static const _greeting = _Msg(
    role: _Role.ai,
    text: 'Halo, aku Yara. Aku bisa memeriksa penyimpanan kamu, mencari file duplikat, '
        'dan menyusun rencana merapikannya.\n\n'
        'Tidak ada file yang berubah sebelum kamu menekan konfirmasi. '
        'Pilih folder di bawah, lalu pilih saran atau ketik perintahmu sendiri.',
  );

  @override
  void initState() {
    super.initState();
    _msgs.add(_greeting);
    _init();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final roots = await _scanner.detectRoots();
    final targets = <_Target>[];
    for (final r in roots) {
      if (r.removable) {
        targets.add(_Target(r.path, '${r.label} (semua)'));
      }
      for (final name in const ['Download', 'Documents', 'Pictures', 'DCIM', 'Movies']) {
        final path = p.join(r.path, name);
        if (await Directory(path).exists()) {
          targets.add(_Target(path, '${r.label}/$name'));
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _targets
        ..clear()
        ..addAll(targets);
      _chosen
        ..clear()
        ..addAll(targets
            .where((t) => RegExp(r'/(Download|Documents|Pictures)$').hasMatch(t.path))
            .map((t) => t.path));
    });
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsPage()));
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  void _reset() {
    if (_working) return;
    setState(() {
      _msgs
        ..clear()
        ..add(_greeting);
    });
  }

  void _addMsg(_Msg m) {
    if (!mounted) return;
    setState(() => _msgs.add(m));
    _scrollDown();
  }

  Future<void> _send(String text, {String instruction = ''}) async {
    final t = text.trim();
    if (t.isEmpty || _working) return;
    _input.clear();
    FocusManager.instance.primaryFocus?.unfocus();
    _addMsg(_Msg(role: _Role.user, text: t));

    final key = await SettingsService.getApiKey();
    if (key == null) {
      _addMsg(const _Msg(
        role: _Role.ai,
        isError: true,
        offerSettings: true,
        text: 'API key Gemini belum diisi. Buka Pengaturan, ikuti langkah singkatnya, lalu coba lagi.',
      ));
      return;
    }
    if (_chosen.isEmpty) {
      _addMsg(const _Msg(
        role: _Role.ai,
        text: 'Pilih minimal satu folder dulu ya, lewat tombol "Folder" di bawah.',
      ));
      return;
    }

    setState(() {
      _working = true;
      _status = 'Memindai penyimpanan...';
    });
    _scrollDown();
    try {
      final scan = await _scanner.scanForAudit(
        _chosen.toList(),
        onProgress: (s) {
          if (mounted) setState(() => _status = s);
        },
      );
      if (mounted) {
        setState(() => _status = 'Menganalisis ${scan.entries.length} item dengan Gemini...');
      }
      final plan = await _gemini.buildPlan(apiKey: key, scan: scan, instruction: instruction);
      // Aksi hapus tidak dicentang otomatis; user harus memilihnya sendiri.
      for (final a in plan.actions) {
        a.selected = a.type != ActionType.delete;
      }
      _addMsg(_Msg(
        role: _Role.ai,
        text: plan.summary.isEmpty
            ? (plan.actions.isEmpty
                ? 'Tidak ada yang perlu dirapikan. Penyimpanan kamu sudah rapi.'
                : 'Ini rencana yang aku susun.')
            : plan.summary,
        plan: plan.actions.isEmpty ? null : plan,
        scan: scan,
      ));
    } catch (e) {
      _addMsg(_Msg(
        role: _Role.ai,
        isError: true,
        offerSettings: e is GeminiException,
        text: e.toString(),
      ));
    } finally {
      if (mounted) setState(() => _working = false);
      _scrollDown();
    }
  }

  Future<void> _review(_Msg m) async {
    final plan = m.plan;
    if (plan == null) return;
    final done = await Navigator.of(context).push<int>(
      MaterialPageRoute<int>(builder: (_) => PlanReviewPage(plan: plan, scan: m.scan)),
    );
    if (!mounted) return;
    setState(() {});
    if (done != null && done > 0) {
      _addMsg(_Msg(
        role: _Role.ai,
        text: 'Beres! $done aksi sudah dijalankan. File yang dihapus ada di Sampah '
            'dan bisa dikembalikan lewat tab Riwayat.',
      ));
    }
  }

  Future<void> _pickFolders() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Folder yang diaudit',
                    style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  'Hanya metadata (nama, ukuran, tanggal, path) yang dikirim ke Gemini, bukan isi file. '
                  'Duplikat dideteksi lokal dengan MD5.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                if (_targets.isEmpty) const Text('Penyimpanan tidak ditemukan / izin belum diberikan.'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in _targets)
                      FilterChip(
                        avatar: Icon(_targetIcon(t.label), size: 18),
                        showCheckmark: false,
                        label: Text(t.label),
                        selected: _chosen.contains(t.path),
                        onSelected: (v) {
                          setState(() => v ? _chosen.add(t.path) : _chosen.remove(t.path));
                          setS(() {});
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Selesai'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _targetIcon(String label) {
    if (label.contains('(semua)')) return Icons.sd_card_rounded;
    if (label.endsWith('Download')) return Icons.download_rounded;
    if (label.endsWith('Documents')) return Icons.description_rounded;
    if (label.endsWith('Pictures')) return Icons.image_rounded;
    if (label.endsWith('DCIM')) return Icons.photo_camera_rounded;
    if (label.endsWith('Movies')) return Icons.movie_rounded;
    return Icons.folder_rounded;
  }

  // ---------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            _avatar(34),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Yara AI', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                Text(
                  _working ? 'sedang bekerja...' : 'asisten penyimpanan',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, fontWeight: FontWeight.w400),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Chat baru',
            icon: const Icon(Icons.add_comment_outlined),
            onPressed: _working ? null : _reset,
          ),
          IconButton(
            tooltip: 'Pengaturan',
            icon: const Icon(Icons.tune_rounded),
            onPressed: _openSettings,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              itemCount: _msgs.length + (_working ? 1 : 0),
              itemBuilder: (_, i) {
                if (i >= _msgs.length) return _typingBubble();
                return _bubble(_msgs[i]);
              },
            ),
          ),
          _bottomArea(),
        ],
      ),
    );
  }

  Widget _avatar(double size) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.3),
      child: Image.asset('assets/icon.png', width: size, height: size),
    );
  }

  Widget _bottomArea() {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(top: BorderSide(color: cs.outlineVariant.withAlpha(120))),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  ActionChip(
                    avatar: Icon(Icons.folder_open_rounded, size: 18, color: cs.primary),
                    label: Text('Folder (${_chosen.length})'),
                    side: BorderSide(color: cs.primary.withAlpha(90)),
                    onPressed: _working ? null : _pickFolders,
                  ),
                  for (final s in _suggestions)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ActionChip(
                        avatar: Icon(s.icon, size: 18),
                        label: Text(s.label),
                        onPressed: _working ? null : () => _send(s.label, instruction: s.instruction),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    enabled: !_working,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (v) => _send(v, instruction: v),
                    decoration: InputDecoration(
                      hintText: 'Tulis perintah untuk Yara...',
                      filled: true,
                      fillColor: cs.surfaceContainerHighest,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(26),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Kirim',
                  onPressed: _working ? null : () => _send(_input.text, instruction: _input.text),
                  icon: const Icon(Icons.arrow_upward_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _typingBubble() {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _avatar(30),
          const SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(6),
                  topRight: Radius.circular(20),
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: 10),
                  Flexible(child: Text(_status.isEmpty ? 'Berpikir...' : _status)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubble(_Msg m) {
    final cs = Theme.of(context).colorScheme;
    final maxW = MediaQuery.of(context).size.width * 0.82;

    if (m.role == _Role.user) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxW),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: cs.primary,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(6),
                ),
              ),
              child: Text(m.text, style: TextStyle(color: cs.onPrimary, fontSize: 15)),
            ),
          ),
        ),
      );
    }

    final bg = m.isError ? cs.errorContainer : cs.surfaceContainerHighest;
    final fg = m.isError ? cs.onErrorContainer : cs.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _avatar(30),
          const SizedBox(width: 8),
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxW),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(6),
                    topRight: Radius.circular(20),
                    bottomLeft: Radius.circular(20),
                    bottomRight: Radius.circular(20),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (m.isError)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.error_outline_rounded, size: 18, color: fg),
                            const SizedBox(width: 6),
                            Text('Ada masalah', style: TextStyle(color: fg, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    Text(m.text, style: TextStyle(color: fg, fontSize: 15, height: 1.35)),
                    if (m.plan != null) _planPreview(m),
                    if (m.offerSettings)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: FilledButton.tonalIcon(
                          onPressed: _openSettings,
                          icon: const Icon(Icons.tune_rounded, size: 18),
                          label: const Text('Buka Pengaturan'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String text, IconData icon) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: cs.primary),
          const SizedBox(width: 5),
          Text(text, style: Theme.of(context).textTheme.labelMedium),
        ],
      ),
    );
  }

  Widget _planPreview(_Msg m) {
    final cs = Theme.of(context).colorScheme;
    final plan = m.plan!;
    final scan = m.scan;
    final moves = plan.actions.where((a) => a.type == ActionType.move).length;
    final dels = plan.actions.where((a) => a.type == ActionType.delete).length;
    final dirs = plan.actions.where((a) => a.type == ActionType.createFolder).length;
    final preview = plan.actions.take(3).toList();
    final selected = plan.actions.where((a) => a.selected).length;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (scan != null) _pill('${scan.entries.length} dipindai', Icons.search_rounded),
              if (scan != null && scan.duplicateGroups.isNotEmpty)
                _pill('${scan.duplicateGroups.length} grup duplikat', Icons.copy_all_rounded),
              if (moves > 0) _pill('$moves pindah', Icons.drive_file_move_rounded),
              if (dels > 0) _pill('$dels hapus', Icons.delete_outline_rounded),
              if (dirs > 0) _pill('$dirs folder baru', Icons.create_new_folder_rounded),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                for (final a in preview)
                  ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    leading: Icon(_actionIcon(a.type), size: 20, color: _actionColor(a.type)),
                    title: Text(
                      a.type == ActionType.createFolder ? a.path : p.basename(a.path),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      a.type == ActionType.move ? '→ ${a.destination}' : actionTypeLabel(a.type),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                if (plan.actions.length > preview.length)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text('+${plan.actions.length - preview.length} aksi lainnya',
                          style: Theme.of(context).textTheme.bodySmall),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => _review(m),
              icon: const Icon(Icons.fact_check_rounded, size: 20),
              label: Text('Tinjau & eksekusi ($selected dipilih)'),
            ),
          ),
        ],
      ),
    );
  }

  IconData _actionIcon(ActionType t) {
    switch (t) {
      case ActionType.move:
        return Icons.drive_file_move_rounded;
      case ActionType.delete:
        return Icons.delete_outline_rounded;
      case ActionType.createFolder:
        return Icons.create_new_folder_rounded;
    }
  }

  Color _actionColor(ActionType t) {
    final cs = Theme.of(context).colorScheme;
    switch (t) {
      case ActionType.move:
        return cs.primary;
      case ActionType.delete:
        return cs.error;
      case ActionType.createFolder:
        return cs.tertiary;
    }
  }
}
