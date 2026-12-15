import 'dart:math' as math;

import 'package:flutter/material.dart';

// Shared mobile palette and components.
class MobilePalette {
  const MobilePalette({
    required this.primary,
    required this.onPrimary,
    required this.primarySoft,
    required this.ink,
    required this.muted,
    required this.page,
    required this.card,
    required this.cardShadow,
    required this.track,
    required this.navBar,
    required this.isDark,
  });

  final Color primary;
  final Color onPrimary;

  /// Light tint used for badges, selected-pill backgrounds, the nav bar.
  final Color primarySoft;
  final Color ink;
  final Color muted;
  final Color page;
  final Color card;
  final Color cardShadow;

  /// Empty part of progress rings and bars.
  final Color track;
  final Color navBar;
  final bool isDark;

  static const MobilePalette light = MobilePalette(
    primary: Color(0xFF006C5A),
    onPrimary: Colors.white,
    primarySoft: Color(0xFFD9F0E9),
    ink: Color(0xFF122E2B),
    muted: Color(0xFF506965),
    page: Color(0xFFF1F5F3),
    card: Colors.white,
    cardShadow: Color(0x0A000000),
    track: Color(0xFFDAE7E3),
    navBar: Color(0xFFD9F0E9),
    isDark: false,
  );

  static const MobilePalette dark = MobilePalette(
    primary: Color(0xFF087561),
    onPrimary: Colors.white,
    primarySoft: Color(0xFF18463E),
    ink: Color(0xFFF2F1F8),
    muted: Color(0xFFA9A5BC),
    page: Color(0xFF0B1020),
    card: Color(0xFF141A2B),
    cardShadow: Color(0x33000000),
    track: Color(0xFF28314B),
    navBar: Color(0xFF1B2236),
    isDark: true,
  );

  static MobilePalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// Pastel accent pairs (tile background + icon color) from the design.
class MobileTone {
  const MobileTone(this.lightBg, this.fg);

  final Color lightBg;
  final Color fg;

  Color background(MobilePalette p) => p.isDark ? fg.withValues(alpha: 0.20) : lightBg;

  static const MobileTone pink = MobileTone(Color(0xFFFFE4F2), Color(0xFFF478B8));
  static const MobileTone lilac = MobileTone(Color(0xFFEDE4FF), Color(0xFF9260F4));
  static const MobileTone orange = MobileTone(Color(0xFFFFE6D4), Color(0xFFFF9142));
  static const MobileTone yellow = MobileTone(Color(0xFFFFF6D4), Color(0xFFE8B100));
  static const MobileTone blue = MobileTone(Color(0xFFE7F3FF), Color(0xFF0087FF));
  static const MobileTone peach = MobileTone(Color(0xFFFFE9E1), Color(0xFFFF7D53));

  static const List<MobileTone> cycle = <MobileTone>[pink, lilac, orange, yellow, blue];
}

/// Manrope text style in the mobile palette.
TextStyle mText(
  BuildContext context,
  double size, {
  FontWeight weight = FontWeight.w400,
  Color? color,
  double? height,
}) {
  return TextStyle(fontFamily: 'Manrope',
    fontSize: size,
    fontWeight: weight,
    color: color ?? MobilePalette.of(context).ink,
    height: height,
  );
}

/// Theme for mobile screens: Manrope everywhere and design-matching inputs.
ThemeData mobileTheme(BuildContext context) {
  final base = Theme.of(context);
  final p = MobilePalette.of(context);
  return base.copyWith(
    scaffoldBackgroundColor: p.page,
    textTheme: base.textTheme.apply(bodyColor: p.ink, displayColor: p.ink),
    colorScheme: base.colorScheme.copyWith(primary: p.primary, surface: p.card),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      filled: true,
      fillColor: p.card,
      hintStyle: TextStyle(fontFamily: 'Manrope',color: p.muted, fontSize: 14),
      labelStyle: TextStyle(fontFamily: 'Manrope',color: p.muted, fontSize: 13),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: p.primary, width: 1.4),
      ),
    ),
  );
}

class MobileBackdrop extends StatelessWidget {
  const MobileBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    return ColoredBox(color:p.page,child:SizedBox.expand(child:child));
  }
}

/// White rounded card with the design's very soft shadow.
class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 15,
    this.color,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    final shape = BorderRadius.circular(radius);
    return Container(
      decoration: BoxDecoration(
        color: color ?? p.card,
        borderRadius: shape,
        boxShadow: <BoxShadow>[BoxShadow(color: p.cardShadow, blurRadius: 32, offset: const Offset(0, 4))],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: shape,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Small rounded square with a pastel background and a colored icon.
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, required this.tone, this.size = 34});

  final IconData icon;
  final MobileTone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: tone.background(p), borderRadius: BorderRadius.circular(size * 0.27)),
      child: Icon(icon, size: size * 0.58, color: tone.fg),
    );
  }
}

/// Circular progress ring with the percentage in the middle.
class RingProgress extends StatelessWidget {
  const RingProgress({
    super.key,
    required this.value,
    required this.color,
    this.trackColor,
    this.size = 42,
    this.stroke = 4,
    this.label,
    this.labelStyle,
  });

  /// 0..1
  final double value;
  final Color color;
  final Color? trackColor;
  final double size;
  final double stroke;
  final String? label;
  final TextStyle? labelStyle;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    final clamped = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(clamped, color, trackColor ?? color.withValues(alpha: p.isDark ? 0.22 : 0.16), stroke),
        child: Center(
          child: Text(
            label ?? '${(clamped * 100).round()}%',
            style: labelStyle ?? mText(context, 11),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.color, this.track, this.stroke);

  final double value;
  final Color color;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arcRect, 0, math.pi * 2, false, paint..color = track);
    if (value > 0) {
      canvas.drawArc(arcRect, -math.pi / 2, math.pi * 2 * value, false, paint..color = color);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.track != track || old.stroke != stroke;
}

/// Small lavender circle with a count, shown next to section titles.
class CountBadge extends StatelessWidget {
  const CountBadge({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(9)),
      child: Text('$count', style: mText(context, 11, color: p.primary)),
    );
  }
}

/// Section title with an optional count badge and trailing action.
class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.title, this.count, this.trailing});

  final String title;
  final int? count;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(child: Text(title, style: mText(context, 19, weight: FontWeight.w600))),
        if (count != null) ...<Widget>[const SizedBox(width: 8), CountBadge(count: count!)],
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Filter pill: filled primary when selected, lavender otherwise. 48px tap height.
class PillChip extends StatelessWidget {
  const PillChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.expand = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Fill the available width (for equal segments inside an Expanded); the
  /// label shrinks to fit rather than overflowing.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: expand ? double.infinity : null,
            alignment: expand ? Alignment.center : null,
            padding: EdgeInsets.symmetric(horizontal: expand ? 8 : 18, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? p.primary : p.primarySoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: mText(context, 14, weight: selected ? FontWeight.w600 : FontWeight.w400, color: selected ? p.onPrimary : p.primary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small rounded status label (e.g. "Tersedia"), tinted with [color].
class StatusTag extends StatelessWidget {
  const StatusTag({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: p.isDark ? 0.22 : 0.13),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label, style: mText(context, 10.5, weight: FontWeight.w500, color: color)),
    );
  }
}

/// Large primary button with the design's glow shadow.
class MobilePrimaryButton extends StatelessWidget {
  const MobilePrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    final enabled = onPressed != null && !busy;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        boxShadow: enabled
            ? <BoxShadow>[BoxShadow(color: p.primary.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8))]
            : null,
      ),
      child: FilledButton(
        onPressed: enabled ? onPressed : null,
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          disabledBackgroundColor: p.primary.withValues(alpha: 0.35),
          disabledForegroundColor: p.onPrimary.withValues(alpha: 0.85),
          minimumSize: const Size.fromHeight(54),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: mText(context, 17, weight: FontWeight.w600),
        ),
        child: busy
            ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: p.onPrimary))
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (icon != null) ...<Widget>[Icon(icon, size: 20), const SizedBox(width: 10)],
                  Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
                  if (trailingIcon != null) ...<Widget>[const SizedBox(width: 10), Icon(trailingIcon, size: 20)],
                ],
              ),
      ),
    );
  }
}

/// Form card in the style of the design's "Add Project" fields:
/// a small muted label above the content, with an optional leading icon.
class FieldCard extends StatelessWidget {
  const FieldCard({super.key, required this.label, required this.child, this.leading, this.trailing, this.onTap});

  final String label;
  final Widget child;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: <Widget>[
          if (leading != null) ...<Widget>[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(label, style: mText(context, 10.5, color: p.muted)),
                const SizedBox(height: 4),
                child,
              ],
            ),
          ),
          if (trailing != null) ...<Widget>[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

/// Top bar used on secondary mobile screens: back arrow, centered title, action.
class MobileTopBar extends StatelessWidget {
  const MobileTopBar({super.key, required this.title, this.onBack, this.action});

  final String title;
  final VoidCallback? onBack;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    return SizedBox(
      height: 56,
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 48,
            child: onBack == null
                ? null
                : IconButton(
                    onPressed: onBack,
                    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                    icon: Icon(Icons.arrow_back_rounded, color: p.ink),
                  ),
          ),
          Expanded(
            child: Text(title, textAlign: TextAlign.center, style: mText(context, 19, weight: FontWeight.w600)),
          ),
          SizedBox(width: 48, child: action),
        ],
      ),
    );
  }
}

/// Bottom navigation in the design's style: lavender bar, four icons and a
/// raised round "+" button in the middle.
class MobileBottomBar extends StatelessWidget {
  const MobileBottomBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.onCenterTap,
    required this.centerTooltip,
  });

  /// Exactly four entries: two left of the center button, two right of it.
  final List<MobileNavItem> items;

  /// Index into [items]; -1 when none is selected.
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onCenterTap;
  final String centerTooltip;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    Widget navButton(int index) {
      final item = items[index];
      final selected = index == selectedIndex;
      return Expanded(
        child: Tooltip(
          message: item.label,
          excludeFromSemantics: true,
          child: InkResponse(
            onTap: () => onSelected(index),
            radius: 30,
            child: SizedBox(
              height: 56,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    selected ? item.selectedIcon : item.icon,
                    color: selected ? p.primary : p.ink,
                    size: 23,
                  ),
                  const SizedBox(height: 3),
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(item.label, maxLines: 1, style: mText(context, 11.5,
                          color: selected ? p.primary : p.ink,
                          weight: selected ? FontWeight.w700 : FontWeight.w500,
                        )),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 78 + bottomInset,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 56 + bottomInset,
            child: Container(
              decoration: BoxDecoration(
                color: p.navBar,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: EdgeInsets.only(bottom: bottomInset),
              child: Row(
                children: <Widget>[
                  navButton(0),
                  navButton(1),
                  const SizedBox(width: 72),
                  navButton(2),
                  navButton(3),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: Tooltip(
                message: centerTooltip,
                child: Material(
                  color: p.primary,
                  shape: const CircleBorder(),
                  elevation: 0,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onCenterTap,
                    child: SizedBox.square(
                      dimension: 52,
                      child: Icon(Icons.qr_code_scanner_rounded, color: p.onPrimary, size: 28),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MobileNavItem {
  const MobileNavItem({required this.icon, required this.selectedIcon, required this.label});

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Circle with the user's initial, in the brand gradient.
class InitialAvatar extends StatelessWidget {
  const InitialAvatar({super.key, required this.name, this.size = 46});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? 'U' : name.trim().substring(0, 1).toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: <Color>[Color(0xFF087561), Color(0xFF006C5A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Text(initial, style: mText(context, size * 0.42, weight: FontWeight.w600, color: Colors.white)),
    );
  }
}

/// Picks a category icon from its name (falls back to a generic box).
IconData categoryIcon(String category) {
  final c = category.toLowerCase();
  if (c.contains('buku') || c.contains('book')) return Icons.menu_book_rounded;
  if (c.contains('ukur') || c.contains('measure')) return Icons.straighten_rounded;
  if (c.contains('mekan') || c.contains('mech') || c.contains('tool') || c.contains('alat')) return Icons.build_rounded;
  if (c.contains('elektr') || c.contains('electr')) return Icons.bolt_rounded;
  if (c.contains('fixture') || c.contains('jig')) return Icons.precision_manufacturing_rounded;
  if (c.contains('safety') || c.contains('k3') || c.contains('aman')) return Icons.health_and_safety_rounded;
  return Icons.inventory_2_rounded;
}

/// Stable tone for a category name, so a category keeps its color everywhere.
MobileTone categoryTone(String category) {
  final hash = category.toLowerCase().codeUnits.fold<int>(0, (sum, unit) => (sum * 31 + unit) & 0x7fffffff);
  return MobileTone.cycle[hash % MobileTone.cycle.length];
}
