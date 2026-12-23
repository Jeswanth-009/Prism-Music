import 'package:flutter/widgets.dart';

/// Shared spatial layout clearances so scrollable content never collides
/// with the floating bottom dock or morphing mini-player.
abstract final class ShellInsets {
  /// Floating dock pill height (56dp) + bottom margin (8dp).
  static const double compactDockHeight = 64.0;

  /// Morphing mini-player pill height (60dp) + vertical gap (8dp).
  static const double miniPlayerHeight = 68.0;

  /// Desktop / tablet persistent bottom transport bar height.
  static const double desktopTransportHeight = 80.0;

  /// Total safe bottom clearance for inner scrollables inside the main shell.
  static double mainShellBottomPadding(
    BuildContext context, {
    bool isExpanded = false,
    bool hasMiniPlayer = true,
  }) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    if (isExpanded) {
      return safeBottom + (hasMiniPlayer ? desktopTransportHeight : 24.0);
    }
    return safeBottom +
        compactDockHeight +
        (hasMiniPlayer ? miniPlayerHeight + 16.0 : 16.0);
  }

  /// Bottom clearance for pushed detail routes with `PrismPersistentMiniPlayer`.
  static double detailRouteBottomPadding(
    BuildContext context, {
    bool hasMiniPlayer = true,
  }) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return safeBottom + (hasMiniPlayer ? miniPlayerHeight + 16.0 : 24.0);
  }
}
