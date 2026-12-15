import 'package:flutter/material.dart';

import '../../data/inventory_repository.dart';
import '../../models/app_user.dart';
import 'login_screen.dart';
import 'workstation.dart';
import '../desktop/desktop_shell_screen_v2.dart';
import '../mobile/mobile_monitoring_screen.dart';

class ResponsiveRootScreen extends StatefulWidget {
  const ResponsiveRootScreen({
    super.key,
    required this.repository,
    required this.themeMode,
    required this.onToggleTheme,
  });

  final InventoryRepository repository;
  final ThemeMode themeMode;
  final VoidCallback onToggleTheme;

  @override
  State<ResponsiveRootScreen> createState() => _ResponsiveRootScreenState();
}

class _ResponsiveRootScreenState extends State<ResponsiveRootScreen> {
  AppUser? _desktopUser;
  AppUser? _mobileUser;

  void _logout() {
    widget.repository.endSession();
    setState(() {
      _desktopUser = null;
      _mobileUser = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = workstation(context);

    final user = isDesktop ? _desktopUser : _mobileUser;
    if (user == null) {
      return LoginScreen(
        key: ValueKey(isDesktop),
        desktop: isDesktop,
        repository: widget.repository,
        onLogin: (signedIn) => setState(() {
          _desktopUser = isDesktop ? signedIn : null;
          _mobileUser = isDesktop ? null : signedIn;
        }),
      );
    }

    if (isDesktop) {
      return DesktopShellScreen(
        repository: widget.repository,
        themeMode: widget.themeMode,
        onToggleTheme: widget.onToggleTheme,
        currentUser: user,
        onLogout: _logout,
      );
    }

    return MobileMonitoringScreen(
      repository: widget.repository,
      themeMode: widget.themeMode,
      onToggleTheme: widget.onToggleTheme,
      currentUser: user,
      onLogout: _logout,
    );
  }
}
