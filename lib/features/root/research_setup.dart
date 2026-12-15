import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app.dart';
import '../../config/app_config.dart';
import '../../data/supabase_inventory_repository.dart';

class ResearchSetup extends StatefulWidget {
  const ResearchSetup({super.key});

  @override
  State<ResearchSetup> createState() => _ResearchSetupState();
}

class _ResearchSetupState extends State<ResearchSetup> {
  static const _key = 'monitoring.research.project.v1';
  final _url = TextEditingController();
  final _publicKey = TextEditingController();
  bool _busy = true;
  String? _error;
  SupabaseInventoryRepository? _repo;
  SupabaseClient? _client;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    var url = AppConfig.supabaseUrl;
    var key = AppConfig.supabaseAnonKey;
    if (AppConfig.fixedResearchProject) {
      _url.text = url;
      _publicKey.text = key;
      await _connect();
      return;
    }
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_key);
      if (saved != null) {
        final pair = jsonDecode(saved) as List<dynamic>;
        url = pair.first as String;
        key = pair.last as String;
      }
    } catch (_) {
      // Private browsing can disable local storage.
    }
    if (!mounted) return;
    if (AppConfig.isResearchProject(url, key)) {
      _url.text = url;
      _publicKey.text = key;
      await _connect();
    } else {
      setState(() => _busy = false);
    }
  }

  Future<void> _connect() async {
    final url = _url.text.trim().replaceFirst(RegExp(r'/$'), '');
    final key = _publicKey.text.trim();
    if (!AppConfig.isResearchProject(url, key)) {
      setState(() {
        _busy = false;
        _error =
            'Gunakan URL proyek uji baru dan kunci sb_publishable_. Proyek lama dan kunci privat tidak diterima.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    // Separate in-memory Auth for each station, including separate browser tabs.
    final client = SupabaseClient(url, key);
    final repo = SupabaseInventoryRepository.forClient(client, protectedTrial: true);
    try {
      if (!await repo.trialReady()) {
        _error = 'Server belum siap. Periksa katalog, akun petugas dan Realtime di proyek uji.';
        return;
      }
      if (!AppConfig.fixedResearchProject) {
        try {
          await (await SharedPreferences.getInstance()).setString(_key, jsonEncode([url, key]));
        } catch (_) {
          // Still allow this session if preferences are unavailable.
        }
      }
      if (!mounted) return;
      _client = client;
      _repo = repo;
    } on PostgrestException catch (e) {
      _error = e.code == 'PGRST202'
          ? 'Fungsi pemeriksaan belum tersedia. Jalankan instalasi pada proyek uji kosong.'
          : 'Periksa akses dan kunci publik proyek uji.';
    } catch (_) {
      _error = 'Server tidak dapat dihubungi. Periksa koneksi dan alamat proyek.';
    } finally {
      if (_client != client) await client.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _client?.dispose();
    _url.dispose();
    _publicKey.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = _repo;
    if (repo != null) return MonitoringApp(repository: repo);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Manrope',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF315DC1),
          primary: const Color(0xFF315DC1),
        ),
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
        scaffoldBackgroundColor: const Color(0xFFF7F7F5),
      ),
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: SizedBox(
                width: 430,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.menu_book_rounded, color: Color(0xFF315DC1)),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Monitoring   /   Uji perpustakaan',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                    if (_busy) ...[
                      const Text('Memeriksa proyek uji…'),
                      const SizedBox(height: 16),
                      const LinearProgressIndicator(),
                    ] else if (AppConfig.fixedResearchProject) ...[
                      const Text(
                        'Belum terhubung',
                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      Semantics(liveRegion: true, child: Text(_error ?? 'Periksa koneksi internet.')),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton(onPressed: _connect, child: const Text('Coba lagi')),
                      ),
                    ] else ...[
                      const Text(
                        'Hubungkan perangkat',
                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Petugas mengisi pengaturan ini sekali. Gunakan proyek Supabase yang sama di PC dan ponsel.',
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _url,
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        enableSuggestions: false,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Project URL',
                          hintText: 'https://…supabase.co',
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _publicKey,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: const InputDecoration(
                          labelText: 'Publishable key',
                          hintText: 'sb_publishable_…',
                        ),
                        onSubmitted: (_) => _connect(),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Jangan tempel kata sandi database atau kunci privat.',
                        style: TextStyle(fontSize: 13),
                      ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(_error!, style: const TextStyle(color: Color(0xFF92251C))),
                          ),
                        ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton(onPressed: _connect, child: const Text('Periksa dan hubungkan')),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
