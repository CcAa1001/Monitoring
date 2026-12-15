import '../../config/app_config.dart';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../data/inventory_repository.dart';
import '../../l10n/app_language.dart';
import '../../l10n/language_toggle.dart';
import '../../models/app_user.dart';
import 'equipment_art.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.repository, required this.onLogin, required this.desktop});

  final InventoryRepository repository;
  final ValueChanged<AppUser> onLogin;
  final bool desktop;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _badge = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hidden = true;
  String? _error;

  @override
  void dispose() {
    _badge.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final badge = _badge.text.trim();
    if (badge.isEmpty || _password.text.isEmpty) {
      setState(() => _error = 'Masukkan ID badge dan kata sandi terlebih dahulu.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final AppUser? user;
    try {
      user = await widget.repository.authenticate(badgeId: badge, password: _password.text);
    } on AuthException catch (error) {
      if (mounted) {
        setState(() => _error = error.code == 'anonymous_provider_disabled'
            ? 'Admin perlu mengaktifkan Anonymous Sign-Ins di Supabase Authentication.'
            : 'Sesi perangkat gagal dibuat. Periksa pengaturan Authentication atau coba lagi nanti.');
      }
      return;
    } catch (_) {
      if (mounted) setState(() => _error = 'Tidak dapat terhubung. Coba lagi.');
      return;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted) return;
    if (user == null || !user.isActive) {
      setState(() => _error = 'ID badge atau kata sandi salah.');
      return;
    }
    widget.onLogin(user);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: colors.surface,
      body: SafeArea(
        child: Row(
          children: [
            if (widget.desktop) const Expanded(child: _CasePanel()),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(horizontal: widget.desktop ? 40 : 24, vertical: 28),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.inventory_2_outlined, color: colors.primary, size: 28),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text(
                                'Monitoring',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -.6,
                                ),
                              ),
                            ),
                            const LanguageToggleButton(compact: true),
                          ],
                        ),
                        SizedBox(height: widget.desktop ? 64 : 36),
                        Semantics(
                          header: true,
                          child: Text(
                            widget.desktop ? tr('Masuk ruang peralatan') : tr('Monitoring Peralatan'),
                            style: TextStyle(
                              fontSize: widget.desktop ? 32 : 30,
                              height: 1.13,
                              letterSpacing: -1.1,
                              fontWeight: FontWeight.w800,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          widget.desktop
                              ? tr('Gunakan ID badge dan kata sandi untuk mengelola peralatan.')
                              : tr('Masuk untuk memantau peralatan dan memindai QR.'),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.55, fontSize: 16),
                        ),
                        if (AppConfig.libraryTrial && !AppConfig.useSupabase) ...[
                          const SizedBox(height: 16),
                          Text(tr('Latihan lokal · data hilang saat dimuat ulang')),
                          Wrap(
                            spacing: 6,
                            children: [
                              for (final role in UserRole.values)
                                ActionChip(
                                  label: Text(role.name),
                                  onPressed: _busy
                                      ? null
                                      : () {
                                          _badge.text = role.name;
                                          _password.text = 'demo';
                                          _submit();
                                        },
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 32),
                        TextField(
                          controller: _badge,
                          enabled: !_busy,
                          autocorrect: false,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.badge_outlined),
                            labelText: tr('ID badge'),
                          ),
                        ),
                        const SizedBox(height: 18),
                        TextField(
                          controller: _password,
                          enabled: !_busy,
                          obscureText: _hidden,
                          enableSuggestions: false,
                          autocorrect: false,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            labelText: tr('Kata sandi'),
                            suffixIcon: IconButton(
                              onPressed: () => setState(() => _hidden = !_hidden),
                              tooltip: _hidden ? tr('Tampilkan kata sandi') : tr('Sembunyikan kata sandi'),
                              icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                            ),
                          ),
                        ),
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                tr(_error!),
                                style: TextStyle(color: colors.error, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: _busy ? null : _submit,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(tr('Masuk')),
                                const SizedBox(width: 12),
                                if (_busy)
                                  const SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                else
                                  const Icon(Icons.arrow_forward_rounded, size: 20),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CasePanel extends StatelessWidget {
  const _CasePanel();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF103C38),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 670),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Flexible(
                child: AspectRatio(
                  aspectRatio: 1.2,
                  child: ClipRect(child: CustomPaint(painter: EquipmentArt())),
                ),
              ),
              if (MediaQuery.sizeOf(context).height > 500)
                Padding(
                  padding: const EdgeInsets.fromLTRB(36, 16, 36, 32),
                  child: Text(
                    tr('Monitoring Peralatan Pabrik'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFD4F0E5),
                      fontSize: 18,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
