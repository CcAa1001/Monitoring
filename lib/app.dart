import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/inventory_repository.dart';
import 'features/root/responsive_root_screen.dart';
import 'l10n/app_language.dart';
import 'theme/status_colors.dart';

class MonitoringApp extends StatefulWidget {
  const MonitoringApp({super.key, required this.repository});

  final InventoryRepository repository;

  @override
  State<MonitoringApp> createState() => _MonitoringAppState();
}

class _MonitoringAppState extends State<MonitoringApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _toggleTheme() {
    setState(() {
      _themeMode = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    });
  }

  ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final primary = isDark ? const Color(0xFF9EBEFF) : const Color(0xFF315DC1);
    final pageBg = isDark ? const Color(0xFF191A1C) : const Color(0xFFF7F7F5);
    final surface = isDark ? const Color(0xFF1F2022) : Colors.white;
    final elevatedSurface = isDark ? const Color(0xFF242527) : const Color(0xFFF9F9F7);
    final outline = isDark ? const Color(0xFF414346) : const Color(0xFFD6D7D3);
    final onSurface = isDark ? const Color(0xFFF1F0ED) : const Color(0xFF222321);
    final onSurfaceSoft = isDark ? const Color(0xFFCECECD) : const Color(0xFF444642);
    final base = ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: primary, brightness: brightness),
      fontFamily: 'Manrope',
      useMaterial3: true,
    );

    return base.copyWith(
      scaffoldBackgroundColor: pageBg,
      canvasColor: surface,
      dividerColor: outline,
      textTheme: base.textTheme.copyWith(
        titleLarge: base.textTheme.titleLarge?.copyWith(color: onSurface, fontWeight: FontWeight.w700),
        titleMedium: base.textTheme.titleMedium?.copyWith(color: onSurface, fontWeight: FontWeight.w700),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(color: onSurfaceSoft),
        bodySmall: base.textTheme.bodySmall?.copyWith(
          color: isDark ? const Color(0xFFA3A4A5) : const Color(0xFF686B65),
        ),
      ),
      colorScheme: base.colorScheme.copyWith(
        primary: primary,
        secondary: isDark ? const Color(0xFFFFCC78) : const Color(0xFF945105),
        surface: surface,
        surfaceContainerHighest:elevatedSurface,
        onSurfaceVariant:onSurfaceSoft,
        onSurface: onSurface,
        outline: outline,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: onSurface,
        elevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: 'Manrope',
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: outline),
        ),
      ),
      extensions: <ThemeExtension<dynamic>>[isDark ? StatusColors.dark : StatusColors.light],
      // Every button and icon button is at least 48px tall (touch-target minimum).
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF315DC1),
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          textStyle: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: onSurface,
          minimumSize: const Size(64, 48),
          side: BorderSide(color: outline),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          textStyle: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          textStyle: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w600),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: onSurfaceSoft,
          hoverColor: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : const Color(0xFF315DC1).withValues(alpha: 0.06),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: elevatedSurface,
        hintStyle: TextStyle(
          fontFamily: 'Manrope',
          color: isDark ? const Color(0xFF8F98B2) : const Color(0xFF677D79),
        ),
        labelStyle: TextStyle(fontFamily: 'Manrope', color: onSurfaceSoft),
        helperStyle: TextStyle(fontFamily: 'Manrope', color: onSurfaceSoft),
        floatingLabelStyle: TextStyle(
          fontFamily: 'Manrope',
          color: isDark ? const Color(0xFFD8DEEF) : primary,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: BorderSide(color: outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: BorderSide(color: outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: BorderSide(color: primary, width: 1.4),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: outline),
        ),
        titleTextStyle: TextStyle(
          fontFamily: 'Manrope',
          color: onSurface,
          fontSize: 22,
          fontWeight: FontWeight.w800,
        ),
        contentTextStyle: TextStyle(fontFamily: 'Manrope', color: onSurfaceSoft, height: 1.5),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: elevatedSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: outline),
        ),
        textStyle: TextStyle(fontFamily: 'Manrope', color: onSurface, fontWeight: FontWeight.w600),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? const Color(0xFF242527) : const Color(0xFF1F2533),
        contentTextStyle: const TextStyle(
          fontFamily: 'Manrope',
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        behavior: SnackBarBehavior.floating,
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll(isDark ? const Color(0xFF242527) : const Color(0xFFF4F4F1)),
        dataRowColor: WidgetStatePropertyAll(isDark ? const Color(0xFF1F2022) : Colors.white),
        headingTextStyle: TextStyle(
          fontFamily: 'Manrope',
          color: onSurface,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
        dataTextStyle: TextStyle(fontFamily: 'Manrope', color: onSurfaceSoft, fontWeight: FontWeight.w600),
        dividerThickness: 1,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: primary,
        selectionColor: primary.withValues(alpha: 0.24),
        selectionHandleColor: primary,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    appLanguage.addListener(_onLanguageChanged);
  }

  @override
  void dispose() {
    appLanguage.removeListener(_onLanguageChanged);
    super.dispose();
  }

  /// Rebuilds the whole widget tree in place (including pushed routes and
  /// open dialogs) so every tr() call picks up the new language. Widget
  /// state — the logged-in user, a scan queue, form input — is kept.
  void _onLanguageChanged() {
    setState(() {});
    void markDirty(Element element) {
      element.markNeedsBuild();
      element.visitChildren(markDirty);
    }

    (context as Element).visitChildren(markDirty);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: tr('Monitoring Peralatan Pabrik'),
      debugShowCheckedModeBanner: false,
      locale: appLocale,
      supportedLocales: const <Locale>[Locale('id', 'ID'), Locale('en', 'US')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      themeMode: _themeMode,
      home: ResponsiveRootScreen(
        repository: widget.repository,
        themeMode: _themeMode,
        onToggleTheme: _toggleTheme,
      ),
    );
  }
}
