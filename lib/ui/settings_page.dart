import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/gemini_organizer_service.dart';
import '../services/settings_service.dart';
import 'dialogs.dart';

/// Pengaturan API key Gemini milik user sendiri.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _controller = TextEditingController();
  final _modelController = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  bool _hasKey = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final k = await SettingsService.getApiKey();
    final m = await SettingsService.getModel();
    if (!mounted) return;
    setState(() {
      _hasKey = k != null;
      _controller.text = k ?? '';
      _modelController.text = m ?? '';
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _modelController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final key = _controller.text.trim();
    if (key.isEmpty) {
      showSnack(context, 'API key tidak boleh kosong');
      return;
    }
    setState(() => _busy = true);
    await SettingsService.saveApiKey(key);
    await SettingsService.saveModel(_modelController.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _hasKey = true;
    });
    showSnack(context, 'Pengaturan disimpan');
  }

  Future<void> _test() async {
    final key = _controller.text.trim();
    if (key.isEmpty) {
      showSnack(context, 'Isi API key dulu');
      return;
    }
    setState(() => _busy = true);
    try {
      await SettingsService.saveModel(_modelController.text);
      await GeminiOrganizerService().testKey(key);
      if (mounted) showSnack(context, 'Koneksi berhasil, API key valid');
    } catch (e) {
      if (mounted) showSnack(context, e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static const _keyUrl = 'https://aistudio.google.com/apikey';

  Future<void> _copyUrl() async {
    await Clipboard.setData(const ClipboardData(text: _keyUrl));
    if (mounted) showSnack(context, 'Link disalin. Tempel di browser kamu.');
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final t = (data?.text ?? '').trim();
    if (t.isEmpty) {
      if (mounted) showSnack(context, 'Clipboard kosong. Salin API key dulu.');
      return;
    }
    setState(() => _controller.text = t);
  }

  Widget _step(int n, String title, {String? detail, Widget? extra}) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle),
            child: Text('$n',
                style: TextStyle(color: cs.onPrimary, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(title,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w600)),
                ),
                if (detail != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(detail,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: cs.onSurfaceVariant)),
                  ),
                if (extra != null) Padding(padding: const EdgeInsets.only(top: 8), child: extra),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _guideCard() {
    final cs = Theme.of(context).colorScheme;
    return Card.outlined(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: !_hasKey,
          shape: const Border(),
          collapsedShape: const Border(),
          leading: Icon(Icons.help_outline_rounded, color: cs.primary),
          title: const Text('Cara mendapatkan API key',
              style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: const Text('Gratis, cuma 1 menit'),
          childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _step(
              1,
              'Buka link ini di browser HP (Chrome)',
              extra: Container(
                padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: SelectableText('aistudio.google.com/apikey',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    TextButton.icon(
                      onPressed: _copyUrl,
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Salin link'),
                    ),
                  ],
                ),
              ),
            ),
            _step(2, 'Masuk dengan akun Google kamu',
                detail: 'Pakai akun Gmail biasa, tidak perlu bayar.'),
            _step(3, 'Tekan tombol "Create API key"',
                detail: 'Kalau diminta memilih proyek, pilih yang ada atau '
                    '"Create API key in new project".'),
            _step(4, 'Salin key yang muncul',
                detail: 'Bentuknya deretan huruf dan angka panjang, diawali "AIza". '
                    'Tekan ikon salin di sebelahnya.'),
            _step(5, 'Kembali ke aplikasi ini',
                detail: 'Tekan ikon tempel di kolom "Gemini API Key" di bawah, lalu tekan Simpan.'),
            _step(6, 'Tekan "Tes koneksi"',
                detail: 'Kalau muncul "Koneksi berhasil", berarti sudah siap dipakai. '
                    'Buka tab AI dan mulai audit.'),
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: cs.errorContainer.withAlpha(128),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.warning_amber_rounded, size: 18, color: cs.onErrorContainer),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Jangan bagikan API key ke siapa pun. Anggap seperti password.',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: cs.onErrorContainer)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(
      context,
      title: 'Hapus API key?',
      message: 'Key akan dihapus dari perangkat ini.',
      okLabel: 'Hapus',
    );
    if (!ok) return;
    await SettingsService.clearApiKey();
    if (!mounted) return;
    setState(() {
      _controller.clear();
      _hasKey = false;
    });
    showSnack(context, 'API key dihapus');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan Yara AI')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.secondaryContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.shield_outlined, color: cs.onSecondaryContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Pakai API key Gemini milikmu sendiri. Key disimpan terenkripsi di perangkat ini '
                    'dan hanya dikirim ke Google saat kamu menjalankan audit AI.',
                    style: TextStyle(color: cs.onSecondaryContainer),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _guideCard(),
          const SizedBox(height: 20),
          TextField(
            controller: _controller,
            obscureText: _obscure,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'Gemini API Key',
              prefixIcon: const Icon(Icons.key_rounded),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
              hintText: 'AIza...',
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Tempel dari clipboard',
                    icon: const Icon(Icons.content_paste_rounded),
                    onPressed: _paste,
                  ),
                  IconButton(
                    tooltip: _obscure ? 'Tampilkan' : 'Sembunyikan',
                    icon: Icon(_obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _modelController,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'Model (opsional)',
              hintText: GeminiOrganizerService.defaultModel,
              helperText: 'Kosongkan untuk memakai model bawaan. Kalau model dihentikan Google, '
                  'aplikasi mencari penggantinya otomatis.',
              helperMaxLines: 3,
              prefixIcon: const Icon(Icons.memory_rounded),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _save,
                    icon: const Icon(Icons.save_rounded),
                    label: const Text('Simpan'),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _test,
                    icon: const Icon(Icons.wifi_tethering_rounded),
                    label: const Text('Tes koneksi'),
                  ),
                ),
              ),
            ],
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: LinearProgressIndicator(),
            ),
          if (_hasKey)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: TextButton.icon(
                onPressed: _busy ? null : _delete,
                style: TextButton.styleFrom(foregroundColor: cs.error),
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Hapus API key'),
              ),
            ),
        ],
      ),
    );
  }
}
