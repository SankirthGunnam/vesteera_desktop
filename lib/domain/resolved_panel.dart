import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/layout.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';
import 'package:vesteera_desktop/src/rust/table.dart';

/// One physical piece as the canvas draws it.
///
/// A drafted panel with a cut count of 12 is twelve of these, and a mirrored
/// panel is a left and a right. The geometry is already on the cutting table;
/// [placement] only says where that table sits on the canvas, because pages are
/// stacked.
class ResolvedPanel {
  const ResolvedPanel({
    required this.panel,
    required this.notchPoints,
    required this.label,
    required this.placement,
    this.panelIndex = 0,
    this.copyIndex = 0,
    this.copyTotal = 1,
    this.page = 0,
    this.fits = true,
    this.piece,
  });

  final Panel2D panel;
  final List<Point2> notchPoints;
  final String label;
  final Placement placement;

  /// Which drafted panel this is a copy of.
  final int panelIndex;

  /// Which copy of that panel, from 0. Only copy 0 shows editing handles; the
  /// other copies follow it.
  final int copyIndex;
  final int copyTotal;

  /// Which page of the cutting table it is on, from 0.
  final int page;

  /// False when the piece is bigger than the table.
  final bool fits;

  /// How the piece was placed, needed to map a drag back to the pattern.
  final PlacedPiece? piece;
}
