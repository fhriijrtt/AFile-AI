import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../core/models.dart';
import 'settings_service.dart';

class GeminiException implements Exception {
  final String message;
  const GeminiException(this.message);
  @override
  String toString() => message;
}

/// Integrasi Gemini Flash-Lite via REST dengan Structured JSON Output.
/// API key diberikan per-user saat runtime (bukan hardcode / env build).
class GeminiOrganizerService {
  /// Model bawaan. Bisa diganti user di Pengaturan AI. Kalau model 404
  /// (dihentikan Google), otomatis dicari model flash-lite terbaru yang tersedia.
  static const defaultModel = 'gemini-3.5-flash-lite';
  static String? _autoModel;
  static const _base = 'https://generativelanguage.googleapis.com/v1beta/models';

  static const _systemPrompt = '''
Kamu adalah auditor penyimpanan Android yang sangat berhati-hati. Kamu hanya menerima METADATA file (path, ukuran, tanggal), bukan isinya.
Tugas: susun rencana merapikan penyimpanan. Aturan wajib:
1. Gunakan HANYA path yang persis ada di daftar input untuk field "path" pada MOVE dan DELETE.
2. Jenis aksi: MOVE (path=sumber, destination=folder tujuan), DELETE (path=sumber, destination=""), CREATE_FOLDER (path=folder baru, destination="").
3. Setiap MOVE/DELETE ke folder yang belum ada harus didahului aksi CREATE_FOLDER untuk folder tujuan itu.
4. Folder tujuan harus berada di dalam salah satu root penyimpanan yang diberikan, pada volume yang sama dengan sumber. Contoh: <root>/Rapi/Coding, <root>/Rapi/Foto, <root>/Rapi/Video, <root>/Rapi/Dokumen.
5. Kelompokkan: (a) file coding lepas (.dart .js .ts .html .css .json .py .java .kt .md README config dll) dan folder project terbengkalai (isProject=true, tidak dimodifikasi lama) -> MOVE ke Rapi/Coding; (b) foto/video yang nyasar di folder Download/Documents -> MOVE ke Rapi/Foto atau Rapi/Video.
6. Duplikat: input berisi "duplicateGroups" (MD5 identik). Untuk tiap grup pertahankan SATU salinan (utamakan yang ada di folder media rapi / Internal) dan DELETE salinan lainnya. Jangan pernah menghapus semua salinan dalam satu grup.
7. DELETE hanya untuk duplikat MD5 identik atau sampah yang jelas (.tmp, .log, .cache, file 0 byte). Jangan DELETE dokumen, foto atau kode unik. Jika ragu, jangan buat aksi.
8. Setiap aksi wajib punya "reason" singkat dalam Bahasa Indonesia.
9. Jika ada "instruksi" dari pengguna, prioritaskan dan batasi aksi sesuai instruksi itu. Aturan keselamatan di atas tetap berlaku dan tidak boleh dilanggar.
10. Maksimal 150 aksi. "summary" = ringkasan 1-3 kalimat Bahasa Indonesia.
''';

  Map<String, dynamic> get _schema => {
        'type': 'OBJECT',
        'properties': {
          'summary': {'type': 'STRING'},
          'actions': {
            'type': 'ARRAY',
            'items': {
              'type': 'OBJECT',
              'properties': {
                'type': {
                  'type': 'STRING',
                  'enum': ['MOVE', 'DELETE', 'CREATE_FOLDER'],
                },
                'path': {'type': 'STRING'},
                'destination': {'type': 'STRING'},
                'reason': {'type': 'STRING'},
              },
              'required': ['type', 'path', 'destination', 'reason'],
            },
          },
        },
        'required': ['summary', 'actions'],
      };

  Future<String> activeModel() async =>
      (await SettingsService.getModel()) ?? _autoModel ?? defaultModel;

  Future<http.Response> _post(
      String apiKey, String model, Map<String, dynamic> body) async {
    final uri = Uri.parse('$_base/$model:generateContent');
    try {
      return await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKey,
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 120));
    } on TimeoutException {
      throw const GeminiException('Permintaan ke Gemini timeout. Coba lagi.');
    } catch (e) {
      throw GeminiException('Tidak bisa terhubung ke Gemini. Cek koneksi internet.\n$e');
    }
  }

  String _errorMessage(http.Response res) {
    try {
      return (jsonDecode(res.body)['error']['message'] ?? '').toString();
    } catch (_) {
      return '';
    }
  }

  /// Cari model flash-lite terbaru yang mendukung generateContent.
  Future<String?> _detectModel(String apiKey, {String? exclude}) async {
    try {
      final res = await http.get(
        Uri.parse('$_base?pageSize=200'),
        headers: {'x-goog-api-key': apiKey},
      ).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) return null;
      final list = (jsonDecode(res.body)['models'] as List<dynamic>?) ?? [];
      String? best;
      double bestVer = -1;
      for (final m in list) {
        if (m is! Map) continue;
        final name = (m['name'] ?? '').toString().replaceFirst('models/', '');
        final methods = (m['supportedGenerationMethods'] as List<dynamic>?) ?? [];
        if (!name.startsWith('gemini-') || !name.contains('flash-lite')) continue;
        if (!methods.contains('generateContent') || name == exclude) continue;
        final v = double.tryParse(
                RegExp(r'gemini-(\d+(?:\.\d+)?)').firstMatch(name)?.group(1) ?? '') ??
            0;
        // Utamakan versi tertinggi, dan rilis stabil di atas preview/exp.
        final score = v - (name.contains('preview') || name.contains('exp') ? 0.01 : 0);
        if (score > bestVer) {
          bestVer = score;
          best = name;
        }
      }
      return best;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> _call(
    String apiKey,
    Map<String, dynamic> body,
  ) async {
    var model = await activeModel();
    var res = await _post(apiKey, model, body);

    // Model dihentikan / tidak tersedia -> coba deteksi model pengganti sekali.
    if (res.statusCode == 404) {
      final alt = await _detectModel(apiKey, exclude: model);
      if (alt != null) {
        _autoModel = alt;
        model = alt;
        res = await _post(apiKey, model, body);
      }
    }

    final detail = _errorMessage(res);
    switch (res.statusCode) {
      case 200:
        return jsonDecode(res.body) as Map<String, dynamic>;
      case 400:
      case 401:
      case 403:
        throw GeminiException(
            'API key ditolak / tidak valid (${res.statusCode}).${detail.isEmpty ? '' : '\n$detail'}');
      case 404:
        throw GeminiException(
            'Model "$model" tidak tersedia untuk akunmu. Ganti nama model di Pengaturan AI '
            '(contoh: ${GeminiOrganizerService.defaultModel}).');
      case 429:
        throw const GeminiException(
            'Kuota API Gemini habis / terlalu banyak permintaan (429). Tunggu sebentar lalu coba lagi.');
      default:
        throw GeminiException(
            'Gemini error ${res.statusCode}.${detail.isEmpty ? '' : '\n$detail'}');
    }
  }

  /// Tes cepat apakah API key bisa dipakai.
  Future<void> testKey(String apiKey) async {
    await _call(apiKey, {
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': 'Balas dengan kata: ok'}
          ],
        }
      ],
      'generationConfig': {'maxOutputTokens': 16},
    });
  }

  Future<OrganizerPlan> buildPlan({
    required String apiKey,
    required AuditScan scan,
    String? instruction,
  }) async {
    if (scan.entries.isEmpty) {
      return const OrganizerPlan('Tidak ada file yang ditemukan di folder terpilih.', []);
    }

    final dupIndex = <String, int>{};
    for (int i = 0; i < scan.duplicateGroups.length; i++) {
      for (final f in scan.duplicateGroups[i]) {
        dupIndex[f.path] = i + 1;
      }
    }

    final files = scan.entries.map((e) {
      final m = <String, dynamic>{
        'path': e.path,
        'size': e.size,
        'modified': e.modified.toIso8601String().substring(0, 10),
      };
      if (e.isProject) m['isProject'] = true;
      if (dupIndex.containsKey(e.path)) m['dupGroup'] = dupIndex[e.path];
      return m;
    }).toList();

    final input = {
      'roots': scan.roots,
      'files': files,
      'duplicateGroups': [
        for (int i = 0; i < scan.duplicateGroups.length; i++)
          {
            'group': i + 1,
            'paths': scan.duplicateGroups[i].map((f) => f.path).toList(),
          }
      ],
    };

    final json = await _call(apiKey, {
      'systemInstruction': {
        'parts': [
          {'text': _systemPrompt}
        ],
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {
              'text': (instruction == null || instruction.trim().isEmpty
                      ? ''
                      : 'Instruksi pengguna: ${instruction.trim()}\n\n') +
                  'Berikut metadata penyimpanan (JSON):\n${jsonEncode(input)}'
            }
          ],
        }
      ],
      'generationConfig': {
        'temperature': 0.2,
        'responseMimeType': 'application/json',
        'responseSchema': _schema,
      },
    });

    final candidates = json['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) {
      throw const GeminiException('Gemini tidak mengembalikan hasil (mungkin diblokir).');
    }
    final parts = (candidates.first['content']?['parts']) as List<dynamic>?;
    final text = parts?.map((e) => (e['text'] ?? '').toString()).join() ?? '';
    if (text.trim().isEmpty) {
      throw const GeminiException('Respons Gemini kosong.');
    }

    Map<String, dynamic> parsed;
    try {
      parsed = jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      throw const GeminiException('Respons Gemini bukan JSON valid. Coba scan ulang.');
    }

    return _sanitize(parsed, scan);
  }

  /// Validasi keras: buang aksi yang menyentuh path di luar hasil scan / di luar root.
  OrganizerPlan _sanitize(Map<String, dynamic> parsed, AuditScan scan) {
    final known = scan.knownPaths;
    bool inRoots(String path) =>
        scan.roots.any((r) => p.equals(r, path) || p.isWithin(r, path));

    final actions = <PlannedAction>[];
    final raw = (parsed['actions'] as List<dynamic>?) ?? [];
    for (final a in raw) {
      if (a is! Map) continue;
      final type = actionTypeFromString((a['type'] ?? '').toString());
      final path = (a['path'] ?? '').toString();
      final dest = (a['destination'] ?? '').toString();
      final reason = (a['reason'] ?? '').toString();
      if (type == null || path.isEmpty) continue;

      switch (type) {
        case ActionType.createFolder:
          if (!inRoots(path)) continue;
          break;
        case ActionType.move:
          if (!known.contains(path) || dest.isEmpty || !inRoots(dest)) continue;
          if (p.equals(p.dirname(path), dest)) continue;
          break;
        case ActionType.delete:
          if (!known.contains(path)) continue;
          break;
      }
      actions.add(PlannedAction(
        type: type,
        path: path,
        destination: type == ActionType.move ? dest : '',
        reason: reason,
      ));
    }

    // Pengaman duplikat: jangan hapus semua salinan dalam satu grup.
    final deleted = actions
        .where((a) => a.type == ActionType.delete)
        .map((a) => a.path)
        .toSet();
    for (final g in scan.duplicateGroups) {
      if (g.every((f) => deleted.contains(f.path))) {
        final keep = g.first.path;
        actions.removeWhere((a) => a.type == ActionType.delete && a.path == keep);
      }
    }

    return OrganizerPlan((parsed['summary'] ?? '').toString(), actions);
  }
}
