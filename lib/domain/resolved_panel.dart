import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/layout.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';

/// A built panel plus the values the canvas needs but that are not stored on
/// the panel itself: resolved notch positions, the cut-room label, and where
/// the sheet layout placed it.
class ResolvedPanel {
  const ResolvedPanel({
    required this.panel,
    required this.notchPoints,
    required this.label,
    required this.placement,
  });

  final Panel2D panel;
  final List<Point2> notchPoints;
  final String label;
  final Placement placement;
}
