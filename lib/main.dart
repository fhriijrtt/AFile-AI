import 'package:flutter/material.dart';

import 'services/permission_service.dart';
import 'ui/home_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AFileApp());
}

class AFileApp extends StatelessWidget {
  const AFileApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AFile AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: const PermissionGate(),
    );
  }
}

/// Menahan aplikasi sampai izin penyimpanan diberikan.
class PermissionGate extends StatefulWidget {
  const PermissionGate({super.key});

  @override
  State<PermissionGate> createState() => _PermissionGateState();
}

class _PermissionGateState extends State<PermissionGate> with WidgetsBindingObserver {
  bool? _granted;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Kembali dari halaman pengaturan "All files access" -> cek ulang.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _granted != true) _check();
  }

  Future<void> _check() async {
    final ok = await PermissionService.hasAccess();
    if (mounted) setState(() => _granted = ok);
  }

  Future<void> _request() async {
    final ok = await PermissionService.request();
    if (!mounted) return;
    setState(() => _granted = ok);
  }

  @override
  Widget build(BuildContext context) {
    if (_granted == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_granted == true) return const HomePage();

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.folder_open, size: 72),
              const SizedBox(height: 16),
              Text('AFile AI', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 12),
              const Text(
                'Aplikasi butuh izin "Akses semua file" untuk membaca penyimpanan internal dan SD Card.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton(onPressed: _request, child: const Text('Beri izin')),
              TextButton(
                onPressed: PermissionService.openSettings,
                child: const Text('Buka pengaturan aplikasi'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
