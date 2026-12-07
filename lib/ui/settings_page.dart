import 'package:flutter/material.dart';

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
      appBar: AppBar(title: const Text('Pengaturan AI')),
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
                    'dan hanya dikirim ke Google saat kamu menjalankan audit AI.\n\n'
                    'Key gratis: aistudio.google.com/apikey',
                    style: TextStyle(color: cs.onSecondaryContainer),
                  ),
                ),
              ],
            ),
          ),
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
              suffixIcon: IconButton(
                icon: Icon(_obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                onPressed: () => setState(() => _obscure = !_obscure),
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
