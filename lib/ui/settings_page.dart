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
    if (!mounted) return;
    setState(() {
      _hasKey = k != null;
      _controller.text = k ?? '';
    });
  }

  @override
  void dispose() {
    _controller.dispose();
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
    if (!mounted) return;
    setState(() {
      _busy = false;
      _hasKey = true;
    });
    showSnack(context, 'API key disimpan');
  }

  Future<void> _test() async {
    final key = _controller.text.trim();
    if (key.isEmpty) {
      showSnack(context, 'Isi API key dulu');
      return;
    }
    setState(() => _busy = true);
    try {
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
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan AI')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Masukkan API key Gemini milikmu sendiri. Key disimpan terenkripsi di '
            'perangkat ini dan hanya dikirim ke Google saat kamu menjalankan audit AI.',
          ),
          const SizedBox(height: 8),
          const Text(
            'Dapatkan key gratis di: aistudio.google.com/apikey\nModel: ${GeminiOrganizerService.model}',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            obscureText: _obscure,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'Gemini API Key',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy ? null : _save,
                  icon: const Icon(Icons.save),
                  label: const Text('Simpan'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _test,
                  icon: const Icon(Icons.wifi_tethering),
                  label: const Text('Tes koneksi'),
                ),
              ),
            ],
          ),
          if (_busy) const Padding(
            padding: EdgeInsets.only(top: 16),
            child: LinearProgressIndicator(),
          ),
          if (_hasKey)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton.icon(
                onPressed: _busy ? null : _delete,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Hapus API key'),
              ),
            ),
        ],
      ),
    );
  }
}
