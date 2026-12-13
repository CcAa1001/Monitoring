import 'package:flutter/material.dart';

import '../../l10n/app_language.dart';
import '../../l10n/language_toggle.dart';
import '../../data/inventory_repository.dart';
import '../../models/app_user.dart';
import 'mobile_ui.dart';

class MobileLoginScreen extends StatefulWidget {
  const MobileLoginScreen({
    super.key,
    required this.repository,
    required this.onLogin,
  });

  final InventoryRepository repository;
  final void Function(AppUser user) onLogin;

  @override
  State<MobileLoginScreen> createState() => _MobileLoginScreenState();
}

class _MobileLoginScreenState extends State<MobileLoginScreen> {
  final TextEditingController _badgeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isSubmitting = false;
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _badgeController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final badge = _badgeController.text.trim();
    final password = _passwordController.text;
    if (badge.isEmpty || password.isEmpty) {
      setState(() {
        _error = tr('Masukkan ID badge dan kata sandi terlebih dahulu.');
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    final user = await widget.repository.authenticate(
      badgeId: badge,
      password: password,
    );

    if (!mounted) return;

    setState(() {
      _isSubmitting = false;
    });

    if (user == null) {
      setState(() {
        _error = tr('ID badge atau kata sandi salah.');
      });
      return;
    }

    widget.onLogin(user);
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: mobileTheme(context),
      child: Builder(
        builder: (context) {
          final p = MobilePalette.of(context);
          return Scaffold(
            backgroundColor: p.page,
            body: MobileBackdrop(
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Align(
                            alignment: Alignment.centerRight,
                            child: LanguageToggleButton(color: p.primary),
                          ),
                          const _LoginIllustration(),
                          const SizedBox(height: 28),
                          Text(
                            tr('Monitoring Peralatan'),
                            textAlign: TextAlign.center,
                            style: mText(context, 24, weight: FontWeight.w600, height: 1.25),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            tr('Pantau peralatan dan gunakan ponsel sebagai pemindai untuk PC ruang peralatan.'),
                            textAlign: TextAlign.center,
                            style: mText(context, 14, color: p.muted, height: 1.5),
                          ),
                          const SizedBox(height: 28),
                          SoftCard(
                            padding: EdgeInsets.zero,
                            child: TextField(
                              controller: _badgeController,
                              textInputAction: TextInputAction.next,
                              textCapitalization: TextCapitalization.characters,
                              style: mText(context, 15),
                              decoration: InputDecoration(
                                labelText: tr('ID badge'),
                                prefixIcon: Icon(Icons.badge_rounded, color: p.primary),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          SoftCard(
                            padding: EdgeInsets.zero,
                            child: TextField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              onSubmitted: (_) => _submit(),
                              style: mText(context, 15),
                              decoration: InputDecoration(
                                labelText: tr('Kata sandi'),
                                prefixIcon: Icon(Icons.lock_rounded, color: p.primary),
                                suffixIcon: IconButton(
                                  tooltip: _obscurePassword ? tr('Tampilkan kata sandi') : tr('Sembunyikan kata sandi'),
                                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                  icon: Icon(
                                    _obscurePassword ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                                    color: p.muted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (_error != null) ...<Widget>[
                            const SizedBox(height: 14),
                            Row(
                              children: <Widget>[
                                const Icon(Icons.error_rounded, size: 18, color: Color(0xFFE5484D)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _error!,
                                    style: mText(context, 13, weight: FontWeight.w500, color: const Color(0xFFE5484D)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 28),
                          MobilePrimaryButton(
                            label: tr('Masuk'),
                            trailingIcon: Icons.arrow_forward_rounded,
                            busy: _isSubmitting,
                            onPressed: _submit,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Floating pastel tiles around a central scanner tile, echoing the design's
/// illustrated onboarding without using its artwork.
class _LoginIllustration extends StatelessWidget {
  const _LoginIllustration();

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    Widget floating(double left, double top, IconData icon, MobileTone tone, double size) => Positioned(
          left: left,
          top: top,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * 0.3),
              boxShadow: <BoxShadow>[BoxShadow(color: p.cardShadow, blurRadius: 18, offset: const Offset(0, 6))],
            ),
            child: IconTile(icon: icon, tone: tone, size: size),
          ),
        );
    Widget dot(double left, double top, double size, Color color) => Positioned(
          left: left,
          top: top,
          child: Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        );

    return Center(
      child: SizedBox(
        width: 280,
        height: 230,
        child: Stack(
          children: <Widget>[
            Positioned(
              left: 55,
              top: 20,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(color: p.primarySoft.withValues(alpha: 0.8), shape: BoxShape.circle),
              ),
            ),
            Positioned(
              left: 90,
              top: 55,
              child: Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: p.primary,
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: <BoxShadow>[
                    BoxShadow(color: p.primary.withValues(alpha: 0.4), blurRadius: 26, offset: const Offset(0, 12)),
                  ],
                ),
                child: Icon(Icons.qr_code_scanner_rounded, size: 54, color: p.onPrimary),
              ),
            ),
            floating(14, 30, Icons.inventory_2_rounded, MobileTone.orange, 50),
            floating(210, 10, Icons.event_available_rounded, MobileTone.blue, 44),
            floating(222, 150, Icons.phone_iphone_rounded, MobileTone.pink, 48),
            floating(30, 160, Icons.history_rounded, MobileTone.yellow, 40),
            dot(195, 120, 8, MobileTone.lilac.fg),
            dot(60, 120, 6, MobileTone.pink.fg),
            dot(150, 205, 7, const Color(0xFFD9E021)),
            dot(120, 12, 5, MobileTone.blue.fg),
          ],
        ),
      ),
    );
  }
}
