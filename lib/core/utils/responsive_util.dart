import 'package:flutter/material.dart';

/// Responsive & foldable-device layout helpers.
/// Supports narrow cover screens (< 360dp), standard phones (360-599dp),
/// and unfolded foldables / tablets (600dp+, e.g. iPhone Fold / Z Fold).
class ResponsiveUtil {
  static const double compactBreakpoint = 360.0;
  static const double tabletBreakpoint = 600.0;
  static const double splitBreakpoint = 720.0;
  static const double maxContentWidth = 640.0;
  static const double maxProfileContentWidth = 840.0;

  /// True on narrow foldable cover screens (e.g., folded outer display).
  static bool isCompact(BuildContext context) {
    return MediaQuery.of(context).size.width < compactBreakpoint;
  }

  /// True on unfolded foldables and tablets.
  static bool isTablet(BuildContext context) {
    return MediaQuery.of(context).size.width >= tabletBreakpoint;
  }

  /// True when screen is wide enough for a side-by-side two-pane layout.
  static bool isSplitScreen(BuildContext context) {
    return MediaQuery.of(context).size.width >= splitBreakpoint;
  }

  static double horizontalPadding(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width < compactBreakpoint) return 12.0;
    if (width >= tabletBreakpoint) return 24.0;
    return 18.0;
  }

  static double safeTopPadding(BuildContext context, {double spacing = 16.0}) {
    return MediaQuery.of(context).padding.top + spacing;
  }

  static int getCrossAxisCount(
    BuildContext context, {
    int compact = 2,
    int mobile = 2,
    int tablet = 4,
  }) {
    if (isCompact(context)) return compact;
    return isTablet(context) ? tablet : mobile;
  }

  /// Wraps a widget in a constrained box centered on unfolded/tablet screens.
  static Widget buildConstrained(BuildContext context, Widget child, {double? maxWidth}) {
    if (!isTablet(context)) return child;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth ?? maxContentWidth),
        child: child,
      ),
    );
  }
}
