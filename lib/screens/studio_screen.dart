import 'dart:io' show FileSystemException;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/documents/contract.dart';
import 'package:vesteera_desktop/documents/documents_scope.dart';
import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/laser/grbl_machine.dart';
import 'package:vesteera_desktop/render/hit_testing.dart';
import 'package:vesteera_desktop/domain/piece_transform.dart';
import 'package:vesteera_desktop/render/pattern_painter.dart';
import 'package:vesteera_desktop/render/sheet_geometry.dart';
import 'package:vesteera_desktop/render/sheet_viewport.dart';
import 'package:vesteera_desktop/services/export_service.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';
import 'package:vesteera_desktop/screens/laser_screen.dart';
import 'package:vesteera_desktop/shapes/custom_shape.dart';
import 'package:vesteera_desktop/state/draft_controller.dart';
import 'package:vesteera_desktop/state/machine_settings.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';
import 'package:vesteera_desktop/widgets/inspector_panel.dart';
import 'package:vesteera_desktop/widgets/layer_toggles.dart';
import 'package:vesteera_desktop/widgets/panel_list.dart';

/// The drafting workspace: panels on the left, sheet in the middle, and the
/// selected panel's settings on the right.
class StudioScreen extends StatefulWidget {
  const StudioScreen({
    super.key,
    required this.engine,
    this.panels,
    this.machine,
    this.title = '2D pattern drafting',
    this.document,
    this.path,
    this.onSaved,
    this.shape,
  });

  final PatternEngine engine;
  final List<PanelInput>? panels;
  final GrblMachine? machine;
  final String title;

  /// The customer's saved work this pattern belongs to. Without it (or without
  /// a [DocumentsScope]) the studio cannot save.
  final MeasurementDocument? document;

  /// Where [document] lives, or `null` if it has not been saved yet.
  final String? path;

  /// Called after every successful save, so the screen that opened the studio
  /// knows the file's new location and contents.
  final ValueChanged<SavedDocument>? onSaved;

  /// When set, Save writes this motif back to the shape gallery instead of a
  /// customer file.
  final CustomShape? shape;

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  late final DraftController _controller = DraftController(
    widget.engine,
    panels: widget.panels,
    settings: MachineScope.maybeOf(context),
  );

  SheetViewport? _viewport;
  bool _fitRequested = true;
  Size _canvasSize = Size.zero;
  double _gestureBaseScale = 1;
  int? _dragVertex;
  int _page = 0;
  bool _panZoomActive = false;
  SheetViewport? _panZoomBase;
  MouseCursor _canvasCursor = SystemMouseCursors.precise;
  final FocusNode _shortcutFocus = FocusNode(debugLabel: 'studio shortcuts');

  MeasurementDocument? _document;
  String? _path;
  CustomShape? _shape;

  /// The panels as last saved (or as first drafted); edits are measured
  /// against this, so undoing back to it clears the unsaved dot.
  late List<PanelInput> _savedInputs;
  bool _saving = false;

  DocumentsHub? get _hub => DocumentsScope.maybeOf(context);
  bool get _canSave =>
      _hub != null &&
      (_document != null || (_shape != null && _hub!.shapes != null));
  bool get _dirty => _canSave && !listEquals(_controller.inputs, _savedInputs);

  String get _title {
    final document = _document;
    return document == null
        ? widget.title
        : documentTitle(document.customerName, document.request.garment);
  }

  /// "Anita Rao · 98450 12345", or whichever part exists.
  String get _identity {
    final document = _document;
    if (document == null) {
      return '';
    }
    return [
      document.customerName.trim(),
      document.phone.trim(),
    ].where((part) => part.isNotEmpty).join(' · ');
  }

  @override
  void initState() {
    super.initState();
    _document = widget.document;
    _path = widget.path;
    _shape = widget.shape;
    _savedInputs = List.of(_controller.inputs);
    final drafted = widget.panels;
    if (drafted != null && drafted.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        _showMessage(
          'Drafted ${drafted.length} panels for ${widget.title}. '
          'Drag a handle on the canvas to fit the pattern to the customer.',
        );
      });
    }
  }

  @override
  void dispose() {
    _shortcutFocus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _runCommand(_StudioIntent intent) {
    switch (intent.command) {
      case _StudioCommand.undo:
        _undo();
      case _StudioCommand.redo:
        _controller.redo();
      case _StudioCommand.zoomIn:
        _zoom(SheetViewport.defaultZoomStep);
      case _StudioCommand.zoomOut:
        _zoom(1 / SheetViewport.defaultZoomStep);
      case _StudioCommand.fit:
        setState(() => _fitRequested = true);
      case _StudioCommand.laser:
        _openLaser();
      case _StudioCommand.save:
        _save();
      case _StudioCommand.deletePanel:
        if (_controller.hasPanels) {
          deleteSelectedWithUndo(context, _controller);
        }
      case _StudioCommand.nudge:
        _controller.nudgeSelectedVertex(intent.dx, intent.dy);
    }
  }

  /// Undo, and drop a lingering "Deleted ... Undo" prompt it has made stale.
  void _undo() {
    _controller.undo();
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  }

  bool _commandEnabled(_StudioIntent intent) {
    if (_isEditingText()) {
      return false;
    }
    switch (intent.command) {
      case _StudioCommand.nudge:
        return _controller.selectedVertex != null;
      case _StudioCommand.undo:
        return _controller.canUndo;
      case _StudioCommand.redo:
        return _controller.canRedo;
      case _StudioCommand.save:
        return _canSave;
      case _StudioCommand.deletePanel:
      case _StudioCommand.laser:
        return _controller.hasPanels;
      case _StudioCommand.zoomIn:
      case _StudioCommand.zoomOut:
      case _StudioCommand.fit:
        return true;
    }
  }

  void _zoom(double factor) {
    final viewport = _viewport;
    if (viewport == null) {
      return;
    }
    final centre = Offset(_canvasSize.width / 2, _canvasSize.height / 2);
    setState(() => _viewport = viewport.zoomedAt(centre, factor));
  }

  void _showMessage(String message) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 4)),
    );
  }

  /// Saves the panels as they are now into the customer's file. Returns whether
  /// they were saved.
  Future<bool> _save() async {
    final hub = _hub;
    if (hub == null || _saving) {
      return false;
    }
    if (_shape != null) {
      return _saveShape(hub);
    }
    final base = _document;
    if (base == null) {
      return false;
    }
    _saving = true;
    final inputs = List<PanelInput>.of(_controller.inputs);
    final document = base.copyWith(panels: inputs, updatedAt: DateTime.now());
    try {
      final path = _path;
      final SavedDocument? saved;
      if (path == null) {
        final name = document.customerName.trim();
        saved = await hub.service.saveAs(
          document,
          suggestedName: name.isEmpty ? null : name,
          initialDirectory: hub.studio?.libraryFolder,
        );
      } else {
        await hub.service.write(path, document);
        saved = SavedDocument(path: path, document: document);
      }
      if (saved == null) {
        return false;
      }
      await hub.recent.record(saved);
      widget.onSaved?.call(saved);
      if (!mounted) {
        return true;
      }
      setState(() {
        _document = saved!.document;
        _path = saved.path;
        _savedInputs = inputs;
      });
      ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
      _showMessage('Saved');
      return true;
    } on FileSystemException catch (error) {
      _showMessage(
        'Could not save: ${error.message}. Try again, or choose another folder.',
      );
      return false;
    } finally {
      _saving = false;
    }
  }

  Future<bool> _saveShape(DocumentsHub hub) async {
    final library = hub.shapes;
    final current = _shape;
    if (library == null || current == null || _controller.inputs.isEmpty) {
      return false;
    }
    _saving = true;
    final panel = _controller.inputs.first;
    try {
      final saved = await library.save(
        current.copyWith(
          name: panel.name,
          points: panel.stitchLine,
          source: current.builtin ? ShapeSource.drawn : current.source,
          builtin: false,
          updatedAt: DateTime.now(),
        ),
      );
      if (!mounted) return true;
      setState(() {
        _shape = saved;
        _savedInputs = List.of(_controller.inputs);
      });
      ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
      _showMessage('Saved to the shape gallery');
      return true;
    } catch (error) {
      _showMessage('Could not save the shape. $error');
      return false;
    } finally {
      _saving = false;
    }
  }

  /// Back button: asks before throwing away unsaved edits.
  Future<void> _onBack() async {
    if (_dirty) {
      final choice = await askSaveChanges(context, _title);
      if (choice == UnsavedChoice.cancel) {
        return;
      }
      if (choice == UnsavedChoice.save && !await _save()) {
        return;
      }
    }
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _exportSvg() async {
    if (!_controller.hasPanels) {
      _showMessage('Add a panel before exporting.');
      return;
    }
    try {
      final file = await ExportService.save(
        suggestedName: 'pattern.svg',
        contents: _controller.exportSvg(),
        typeLabel: 'SVG',
        extensions: const ['svg'],
      );
      if (!mounted || file == null) {
        return;
      }
      _showMessage('SVG saved to ${file.path}');
    } catch (error) {
      if (!mounted) {
        return;
      }
      _showMessage('SVG export failed: $error');
    }
  }

  Future<void> _exportDxf() async {
    if (!_controller.hasPanels) {
      _showMessage('Add a panel before exporting.');
      return;
    }
    try {
      final file = await ExportService.save(
        suggestedName: 'pattern.dxf',
        contents: _controller.exportDxf(),
        typeLabel: 'DXF',
        extensions: const ['dxf'],
      );
      if (!mounted || file == null) {
        return;
      }
      _showMessage('DXF saved to ${file.path}');
    } catch (error) {
      if (!mounted) {
        return;
      }
      _showMessage('DXF export failed: $error');
    }
  }

  CanvasHit _hitAt(Offset canvasPixels, SheetViewport viewport) {
    return hitTestSheet(
      canvasPixels: canvasPixels,
      viewport: viewport,
      panels: _controller.resolved,
      selectedIndex: _controller.selectedIndex,
      selectedCopy: _controller.selectedCopy,
      page: _page,
    );
  }

  void _goToPage(int page) {
    if (page == _page) {
      return;
    }
    setState(() {
      _page = page;
      _fitRequested = true;
    });
  }

  void _updateHoverCursor(Offset canvasPixels, SheetViewport viewport) {
    final hit = _hitAt(canvasPixels, viewport);
    final next = switch (hit) {
      CanvasHitVertex() => SystemMouseCursors.grab,
      CanvasHitPanel() => SystemMouseCursors.click,
      CanvasHitNone() => SystemMouseCursors.precise,
    };
    if (next != _canvasCursor) {
      setState(() => _canvasCursor = next);
    }
  }

  void _onScaleStart(ScaleStartDetails details, SheetViewport viewport) {
    // Clicking the canvas leaves any text field and returns the keyboard here.
    _shortcutFocus.requestFocus();
    _gestureBaseScale = viewport.scale;
    final hit = _hitAt(details.localFocalPoint, viewport);
    switch (hit) {
      case CanvasHitVertex(:final vertexIndex):
        _dragVertex = vertexIndex;
        _controller.selectVertex(vertexIndex);
        _controller.beginGeometryEdit();
        setState(() => _canvasCursor = SystemMouseCursors.grabbing);
      case CanvasHitPanel(:final panelIndex, :final copyIndex):
        _dragVertex = null;
        _controller.select(panelIndex, copy: copyIndex);
      case CanvasHitNone():
        _dragVertex = null;
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails details, SheetViewport viewport) {
    final vertexIndex = _dragVertex;
    if (vertexIndex != null) {
      _moveDraggedVertex(vertexIndex, details.localFocalPoint, viewport);
      return;
    }

    if (_panZoomActive) {
      return;
    }

    setState(() {
      if ((details.scale - 1).abs() > 0.001) {
        final factor = (_gestureBaseScale * details.scale) / viewport.scale;
        _viewport = viewport.zoomedAt(details.localFocalPoint, factor);
      } else if (details.focalPointDelta != Offset.zero) {
        _viewport = viewport.panBy(details.focalPointDelta);
      }
    });
  }

  void _onPanZoomStart(PointerPanZoomStartEvent event) {
    _shortcutFocus.requestFocus();
    _panZoomActive = true;
    _panZoomBase = _viewport;
  }

  void _onPanZoomUpdate(PointerPanZoomUpdateEvent event) {
    final base = _panZoomBase;
    if (base == null) {
      return;
    }
    var next = base;
    if (event.scale > 0 && (event.scale - 1).abs() > 0.001) {
      next = base.zoomedAt(event.localPosition, event.scale);
    }
    if (event.pan != Offset.zero) {
      next = next.panBy(event.pan);
    }
    setState(() => _viewport = next);
  }

  void _onPanZoomEnd(PointerPanZoomEndEvent event) {
    _panZoomActive = false;
    _panZoomBase = null;
  }

  void _scrollCanvas({
    required bool horizontal,
    required double fraction,
    required _AxisScroll axis,
    required SheetViewport viewport,
  }) {
    if (!axis.canScroll) {
      return;
    }
    final target = axis.contentStart + fraction.clamp(0.0, 1.0) * axis.overflow;
    final deltaMm = target - axis.visibleStart;
    setState(() {
      _viewport = viewport.panBy(
        horizontal
            ? Offset(-deltaMm * viewport.scale, 0)
            : Offset(0, -deltaMm * viewport.scale),
      );
    });
  }

  void _moveDraggedVertex(
    int vertexIndex,
    Offset canvasPixels,
    SheetViewport viewport,
  ) {
    final selected = _controller.selectedIndex;
    if (selected == null) {
      return;
    }
    // Handles live on the active copy; every copy follows the edit.
    final handleSide = _controller.resolved.where(
      (piece) =>
          piece.panelIndex == selected &&
          piece.copyIndex == _controller.selectedCopy,
    );
    if (handleSide.isEmpty || handleSide.first.piece == null) {
      return;
    }
    final resolved = handleSide.first;
    final canvasMm = viewport.toMillimetres(canvasPixels);
    // Undo the page's place on the canvas, then the piece's turn and shift.
    final onTable =
        canvasMm -
        Offset(resolved.placement.offsetX, resolved.placement.offsetY);
    _controller.moveSelectedVertex(
      vertexIndex,
      panelPointFor(resolved.piece!, onTable),
    );
  }

  void _onScaleEnd() {
    if (_dragVertex != null) {
      _controller.endGeometryEdit();
    }
    _dragVertex = null;
    setState(() => _canvasCursor = SystemMouseCursors.precise);
  }

  void _openLaser() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            LaserScreen(controller: _controller, machine: widget.machine),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);

    return PopScope(
      canPop: !_canSave,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _onBack();
        }
      },
      child: Shortcuts(
        shortcuts: _studioShortcuts,
        child: Actions(
          actions: {_StudioIntent: _StudioAction(_runCommand, _commandEnabled)},
          child: Focus(
            focusNode: _shortcutFocus,
            autofocus: true,
            child: _buildScaffold(colors),
          ),
        ),
      ),
    );
  }

  Widget _buildScaffold(StudioColors colors) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: Space.md,
        title: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: VesteeraPalette.primary,
                borderRadius: BorderRadius.circular(Corners.sm),
              ),
              child: const Text(
                'V',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
            const SizedBox(width: Space.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Vesteera Studio',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                ListenableBuilder(
                  listenable: _controller,
                  builder: (context, _) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _title,
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textSecondary,
                        ),
                      ),
                      if (_identity.isNotEmpty) ...[
                        const SizedBox(width: Space.sm),
                        Text(
                          _identity,
                          key: const ValueKey('studio-identity'),
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                      if (_dirty) ...[
                        const SizedBox(width: Space.xs),
                        Tooltip(
                          message: 'Unsaved changes',
                          child: Container(
                            key: const ValueKey('unsaved-dot'),
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: VesteeraPalette.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          if (_canSave)
            IconButton(
              tooltip: 'Save (${_modifierLabel}S)',
              onPressed: _save,
              icon: const Icon(Icons.save_outlined),
            ),
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Undo (${_modifierLabel}Z)',
                  onPressed: _controller.canUndo ? _undo : null,
                  icon: const Icon(Icons.undo),
                ),
                IconButton(
                  tooltip: 'Redo (${_modifierLabel}Shift+Z)',
                  onPressed: _controller.canRedo ? _controller.redo : null,
                  icon: const Icon(Icons.redo),
                ),
              ],
            ),
          ),
          const SizedBox(width: Space.sm),
          IconButton(
            tooltip: 'Zoom out ($_modifierLabel-)',
            onPressed: () => _zoom(1 / SheetViewport.defaultZoomStep),
            icon: const Icon(Icons.zoom_out),
          ),
          IconButton(
            tooltip: 'Zoom in ($_modifierLabel+)',
            onPressed: () => _zoom(SheetViewport.defaultZoomStep),
            icon: const Icon(Icons.zoom_in),
          ),
          IconButton(
            tooltip:
                'Laser job (${_modifierLabel}L): preview the cut and its G-code',
            onPressed: _controller.hasPanels ? _openLaser : null,
            icon: const Icon(Icons.bolt_outlined),
          ),
          IconButton(
            tooltip: 'Fit sheet to window (${_modifierLabel}0)',
            onPressed: () => setState(() => _fitRequested = true),
            icon: const Icon(Icons.center_focus_strong),
          ),
          const SizedBox(width: Space.sm),
          PopupMenuButton<String>(
            tooltip: 'Export',
            onSelected: (value) {
              switch (value) {
                case 'svg':
                  _exportSvg();
                case 'dxf':
                  _exportDxf();
                case 'laser':
                  _openLaser();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'svg', child: Text('Export SVG (1:1)')),
              PopupMenuItem(value: 'dxf', child: Text('Export DXF')),
              PopupMenuItem(
                value: 'laser',
                child: Text('Laser job and G-code...'),
              ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.md,
                vertical: Space.sm,
              ),
              decoration: BoxDecoration(
                color: VesteeraPalette.primary,
                borderRadius: BorderRadius.circular(Corners.sm),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.file_download_outlined,
                    size: 18,
                    color: Colors.white,
                  ),
                  SizedBox(width: Space.xs),
                  Text(
                    'Export',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: Space.sm),
        ],
      ),
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: 250, child: PanelList(controller: _controller)),
            const VerticalDivider(width: 1),
            Expanded(child: _buildCanvas(colors)),
            const VerticalDivider(width: 1),
            SizedBox(
              width: 320,
              child: SingleChildScrollView(
                child: InspectorPanel(controller: _controller),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPageTabs(StudioColors colors) {
    final pages = _controller.pageCount;
    final page = _page.clamp(0, pages < 1 ? 0 : pages - 1).toInt();
    final pieces = _controller.piecesOnPage(page).length;
    return Container(
      key: const Key('canvas-page-tabs'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: Space.md,
        vertical: Space.sm,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          if (pages > 1)
            SegmentedButton<int>(
              selectedIcon: Icon(Icons.check, size: 16, color: colors.accent),
              segments: [
                for (var i = 0; i < pages; i++)
                  ButtonSegment(value: i, label: Text('Page ${i + 1}')),
              ],
              selected: {page},
              onSelectionChanged: (value) => _goToPage(value.first),
            )
          else
            const Text(
              'Page 1 of 1',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          const SizedBox(width: Space.md),
          Expanded(
            child: Text(
              pages > 1
                  ? '$pieces ${pieces == 1 ? 'piece' : 'pieces'} on this page. Page ${page + 1} of $pages.'
                  : '$pieces ${pieces == 1 ? 'piece' : 'pieces'} on one page.',
              style: TextStyle(color: colors.textSecondary, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCanvas(StudioColors colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildPageTabs(colors),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = Size(constraints.maxWidth, constraints.maxHeight);
              _canvasSize = size;
              final table = _controller.tableView;
              final pages = table.pageCount;
              final lastPage = pages < 1 ? 0 : pages - 1;
              if (_page > lastPage) {
                _page = lastPage;
                _fitRequested = true;
              }
              final sheetBounds = table.pageRect(_page);

              if (_fitRequested || _viewport == null) {
                _viewport = SheetViewport.fit(
                  canvas: size,
                  bounds: sheetBounds,
                );
                _fitRequested = false;
              }
              final viewport = _viewport!;
              final visible = viewport.visibleMillimetres(size);
              final horizontal = _AxisScroll(
                contentStart: sheetBounds.left,
                contentSize: sheetBounds.width,
                visibleStart: visible.left,
                visibleSize: visible.width,
              );
              final vertical = _AxisScroll(
                contentStart: sheetBounds.top,
                contentSize: sheetBounds.height,
                visibleStart: visible.top,
                visibleSize: visible.height,
              );

              final canvas = Listener(
                onPointerSignal: (event) {
                  if (event is PointerScrollEvent) {
                    final factor = event.scrollDelta.dy > 0
                        ? 1 / SheetViewport.defaultZoomStep
                        : SheetViewport.defaultZoomStep;
                    setState(
                      () => _viewport = viewport.zoomedAt(
                        event.localPosition,
                        factor,
                      ),
                    );
                  }
                },
                onPointerPanZoomStart: _onPanZoomStart,
                onPointerPanZoomUpdate: _onPanZoomUpdate,
                onPointerPanZoomEnd: _onPanZoomEnd,
                child: MouseRegion(
                  cursor: _canvasCursor,
                  onHover: (event) =>
                      _updateHoverCursor(event.localPosition, viewport),
                  child: GestureDetector(
                    onScaleStart: (details) => _onScaleStart(details, viewport),
                    onScaleUpdate: (details) =>
                        _onScaleUpdate(details, viewport),
                    onScaleEnd: (_) => _onScaleEnd(),
                    child: CustomPaint(
                      size: size,
                      painter: PatternPainter(
                        panels: _controller.resolved,
                        viewport: viewport,
                        layers: _controller.layers,
                        selectedIndex: _controller.selectedIndex,
                        selectedCopy: _controller.selectedCopy,
                        selectedVertex: _controller.selectedVertex,
                        table: table,
                        colors: colors,
                        visiblePage: _page,
                      ),
                    ),
                  ),
                ),
              );

              return ClipRect(
                child: Stack(
                  children: [
                    Positioned.fill(child: canvas),
                    Positioned(
                      top: Space.sm,
                      left: Space.sm,
                      right: Space.sm + _scrollbarThickness,
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: LayerToggles(controller: _controller),
                      ),
                    ),
                    Positioned(
                      key: const Key('canvas-v-scroll'),
                      top: 0,
                      right: 0,
                      bottom: _scrollbarThickness,
                      width: _scrollbarThickness,
                      child: _CanvasScrollbar(
                        axis: Axis.vertical,
                        metrics: vertical,
                        colors: colors,
                        onJump: (fraction) => _scrollCanvas(
                          horizontal: false,
                          fraction: fraction,
                          axis: vertical,
                          viewport: viewport,
                        ),
                      ),
                    ),
                    Positioned(
                      key: const Key('canvas-h-scroll'),
                      left: 0,
                      right: _scrollbarThickness,
                      bottom: 0,
                      height: _scrollbarThickness,
                      child: _CanvasScrollbar(
                        axis: Axis.horizontal,
                        metrics: horizontal,
                        colors: colors,
                        onJump: (fraction) => _scrollCanvas(
                          horizontal: true,
                          fraction: fraction,
                          axis: horizontal,
                          viewport: viewport,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

String get _modifierLabel =>
    defaultTargetPlatform == TargetPlatform.macOS ? '\u2318' : 'Ctrl+';

bool _isEditingText() {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) {
    return false;
  }
  return context.widget is EditableText ||
      context.findAncestorWidgetOfExactType<EditableText>() != null;
}

enum _StudioCommand {
  undo,
  redo,
  zoomIn,
  zoomOut,
  fit,
  deletePanel,
  nudge,
  laser,
  save,
}

class _StudioIntent extends Intent {
  const _StudioIntent(this.command, {this.dx = 0, this.dy = 0});

  final _StudioCommand command;
  final double dx;
  final double dy;
}

/// Runs a studio command, but stands down while a text field has focus so
/// typing, arrow keys and undo inside a field keep working.
class _StudioAction extends Action<_StudioIntent> {
  _StudioAction(this._run, this._enabled);

  final void Function(_StudioIntent intent) _run;
  final bool Function(_StudioIntent intent) _enabled;

  @override
  bool isEnabled(_StudioIntent intent, [BuildContext? context]) =>
      _enabled(intent);

  @override
  Object? invoke(_StudioIntent intent) {
    _run(intent);
    return null;
  }
}

const double _scrollbarThickness = 12;

class _AxisScroll {
  const _AxisScroll({
    required this.contentStart,
    required this.contentSize,
    required this.visibleStart,
    required this.visibleSize,
  });

  final double contentStart;
  final double contentSize;
  final double visibleStart;
  final double visibleSize;

  double get overflow {
    final extra = contentSize - visibleSize;
    return extra > 0 ? extra : 0;
  }

  bool get canScroll => overflow > 0.5;

  double get thumbFraction {
    if (contentSize <= 0) {
      return 1;
    }
    final fraction = visibleSize / contentSize;
    if (fraction < 0.08) {
      return 0.08;
    }
    if (fraction > 1) {
      return 1;
    }
    return fraction;
  }

  double get offsetFraction {
    if (!canScroll) {
      return 0;
    }
    final fraction = (visibleStart - contentStart) / overflow;
    if (fraction < 0) {
      return 0;
    }
    if (fraction > 1) {
      return 1;
    }
    return fraction;
  }
}

class _CanvasScrollbar extends StatelessWidget {
  const _CanvasScrollbar({
    required this.axis,
    required this.metrics,
    required this.colors,
    required this.onJump,
  });

  final Axis axis;
  final _AxisScroll metrics;
  final StudioColors colors;
  final ValueChanged<double> onJump;

  void _jump(Offset local, Size size) {
    final track = axis == Axis.horizontal ? size.width : size.height;
    if (track <= 0) {
      return;
    }
    final thumb = track * metrics.thumbFraction;
    final travel = track - thumb;
    final position = axis == Axis.horizontal ? local.dx : local.dy;
    if (travel <= 0) {
      onJump(0);
      return;
    }
    onJump(((position - thumb / 2) / travel).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final track = axis == Axis.horizontal ? size.width : size.height;
        final thumb = track * metrics.thumbFraction;
        final travel = track - thumb;
        final start = travel * metrics.offsetFraction;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) => _jump(details.localPosition, size),
          onHorizontalDragUpdate: axis == Axis.horizontal
              ? (details) => _jump(details.localPosition, size)
              : null,
          onVerticalDragUpdate: axis == Axis.vertical
              ? (details) => _jump(details.localPosition, size)
              : null,
          child: ColoredBox(
            color: colors.surface,
            child: Stack(
              children: [
                Positioned(
                  left: axis == Axis.horizontal ? start : 2,
                  top: axis == Axis.vertical ? start : 2,
                  width: axis == Axis.horizontal ? thumb : size.width - 4,
                  height: axis == Axis.vertical ? thumb : size.height - 4,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: metrics.canScroll
                          ? colors.textTertiary
                          : colors.border,
                      borderRadius: BorderRadius.circular(Corners.sm),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

final Map<ShortcutActivator, Intent> _studioShortcuts = {
  for (final meta in [true, false]) ...{
    SingleActivator(LogicalKeyboardKey.keyS, meta: meta, control: !meta):
        const _StudioIntent(_StudioCommand.save),
    SingleActivator(LogicalKeyboardKey.keyL, meta: meta, control: !meta):
        const _StudioIntent(_StudioCommand.laser),
    SingleActivator(LogicalKeyboardKey.keyZ, meta: meta, control: !meta):
        const _StudioIntent(_StudioCommand.undo),
    SingleActivator(
      LogicalKeyboardKey.keyZ,
      meta: meta,
      control: !meta,
      shift: true,
    ): const _StudioIntent(
      _StudioCommand.redo,
    ),
    SingleActivator(LogicalKeyboardKey.equal, meta: meta, control: !meta):
        const _StudioIntent(_StudioCommand.zoomIn),
    SingleActivator(LogicalKeyboardKey.numpadAdd, meta: meta, control: !meta):
        const _StudioIntent(_StudioCommand.zoomIn),
    SingleActivator(LogicalKeyboardKey.minus, meta: meta, control: !meta):
        const _StudioIntent(_StudioCommand.zoomOut),
    SingleActivator(
      LogicalKeyboardKey.numpadSubtract,
      meta: meta,
      control: !meta,
    ): const _StudioIntent(
      _StudioCommand.zoomOut,
    ),
    SingleActivator(LogicalKeyboardKey.digit0, meta: meta, control: !meta):
        const _StudioIntent(_StudioCommand.fit),
    SingleActivator(LogicalKeyboardKey.backspace, meta: meta, control: !meta):
        const _StudioIntent(_StudioCommand.deletePanel),
    SingleActivator(LogicalKeyboardKey.delete, meta: meta, control: !meta):
        const _StudioIntent(_StudioCommand.deletePanel),
  },
  const SingleActivator(LogicalKeyboardKey.keyY, control: true):
      const _StudioIntent(_StudioCommand.redo),
  // One millimetre per press, ten with Shift. Screen y grows downwards, as
  // does sheet y.
  const SingleActivator(LogicalKeyboardKey.arrowLeft): const _StudioIntent(
    _StudioCommand.nudge,
    dx: -1,
  ),
  const SingleActivator(LogicalKeyboardKey.arrowRight): const _StudioIntent(
    _StudioCommand.nudge,
    dx: 1,
  ),
  const SingleActivator(LogicalKeyboardKey.arrowUp): const _StudioIntent(
    _StudioCommand.nudge,
    dy: -1,
  ),
  const SingleActivator(LogicalKeyboardKey.arrowDown): const _StudioIntent(
    _StudioCommand.nudge,
    dy: 1,
  ),
  const SingleActivator(LogicalKeyboardKey.arrowLeft, shift: true):
      const _StudioIntent(_StudioCommand.nudge, dx: -10),
  const SingleActivator(LogicalKeyboardKey.arrowRight, shift: true):
      const _StudioIntent(_StudioCommand.nudge, dx: 10),
  const SingleActivator(LogicalKeyboardKey.arrowUp, shift: true):
      const _StudioIntent(_StudioCommand.nudge, dy: -10),
  const SingleActivator(LogicalKeyboardKey.arrowDown, shift: true):
      const _StudioIntent(_StudioCommand.nudge, dy: 10),
};
