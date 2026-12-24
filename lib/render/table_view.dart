import 'dart:ui';

/// Vertical gap between stacked pages on the canvas, matching `SHEET_GAP_MM`
/// in `rust/src/table.rs`.
const double pageGapMm = 60.0;

/// The cutting table as the canvas shows it: one or more pages of the same
/// size, stacked top to bottom with a gap between.
class TableView {
  const TableView({
    required this.widthMm,
    required this.heightMm,
    required this.pageCount,
  });

  final double widthMm;
  final double heightMm;
  final int pageCount;

  /// Distance from the top of one page to the top of the next.
  double get pitchMm => heightMm + pageGapMm;

  /// Top of page [page] in canvas millimetres.
  double topOf(int page) => page * pitchMm;

  /// Everything the canvas has to show, in millimetres.
  Size get stackedMm =>
      Size(widthMm, pageCount * heightMm + (pageCount - 1) * pageGapMm);

  /// Page [page]'s rectangle in canvas millimetres.
  Rect pageRect(int page) => Rect.fromLTWH(0, topOf(page), widthMm, heightMm);

  @override
  bool operator ==(Object other) =>
      other is TableView &&
      other.widthMm == widthMm &&
      other.heightMm == heightMm &&
      other.pageCount == pageCount;

  @override
  int get hashCode => Object.hash(widthMm, heightMm, pageCount);
}
