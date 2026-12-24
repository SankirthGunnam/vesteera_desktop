import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/render/hit_testing.dart';
import 'package:vesteera_desktop/render/pattern_painter.dart';
import 'package:vesteera_desktop/render/sheet_geometry.dart';
import 'package:vesteera_desktop/render/sheet_viewport.dart';
import 'package:vesteera_desktop/services/export_service.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';
import 'package:vesteera_desktop/state/draft_controller.dart';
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
    this.title = '2D pattern drafting',
  });

  final PatternEngine engine;
  final List<PanelInput>? panels;
  final String title;

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  late final DraftController _controller = DraftController(
    widget.engine,
    panels: widget.panels,
  );

  SheetViewport? _viewport;
  bool _fitRequested = true;
  Size _canvasSize = Size.zero;
  double _gestureBaseScale = 1;
  int? _dragVertex;
  MouseCursor _canvasCursor = SystemMouseCursors.precise;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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

  Future<void> _exportGcode() async {
    final panel = _controller.selectedPanel;
    if (panel == null) {
      _showMessage('Select a panel to write a laser job.');
      return;
    }
    final plan = _controller.planSelectedGcode();
    if (plan == null) {
      return;
    }
    if (!plan.fitsOnBed) {
      _showMessage('Panel does not fit the bed: ${plan.issues.join('; ')}');
      return;
    }
    final gcode = _controller.buildSelectedGcode();
    if (gcode == null) {
      return;
    }
    try {
      final file = await ExportService.save(
        suggestedName: '${panel.id}.nc',
        contents: gcode,
        typeLabel: 'G-code',
        extensions: const ['nc', 'gcode'],
      );
      if (!mounted || file == null) {
        return;
      }
      _showMessage('G-code saved to ${file.path}');
    } catch (error) {
      if (!mounted) {
        return;
      }
      _showMessage('G-code export failed: $error');
    }
  }

  CanvasHit _hitAt(Offset canvasPixels, SheetViewport viewport) {
    return hitTestSheet(
      canvasPixels: canvasPixels,
      viewport: viewport,
      panels: _controller.resolved,
      selectedIndex: _controller.selectedIndex,
    );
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
    _gestureBaseScale = viewport.scale;
    final hit = _hitAt(details.localFocalPoint, viewport);
    switch (hit) {
      case CanvasHitVertex(:final vertexIndex):
        _dragVertex = vertexIndex;
        _controller.selectVertex(vertexIndex);
        _controller.beginGeometryEdit();
        setState(() => _canvasCursor = SystemMouseCursors.grabbing);
      case CanvasHitPanel(:final panelIndex):
        _dragVertex = null;
        _controller.select(panelIndex);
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

    setState(() {
      if ((details.scale - 1).abs() > 0.001) {
        final factor = (_gestureBaseScale * details.scale) / viewport.scale;
        _viewport = viewport.zoomedAt(details.localFocalPoint, factor);
      } else if (details.focalPointDelta != Offset.zero) {
        _viewport = viewport.panBy(details.focalPointDelta);
      }
    });
  }

  void _moveDraggedVertex(
    int vertexIndex,
    Offset canvasPixels,
    SheetViewport viewport,
  ) {
    final resolved = _controller.resolved;
    final selected = _controller.selectedIndex;
    if (selected == null || selected < 0 || selected >= resolved.length) {
      return;
    }
    final sheet = viewport.toMillimetres(canvasPixels);
    final point = panelMillimetres(sheet, resolved[selected].placement);
    _controller.moveSelectedVertex(vertexIndex, point);
  }

  void _onScaleEnd() {
    if (_dragVertex != null) {
      _controller.endGeometryEdit();
    }
    _dragVertex = null;
    setState(() => _canvasCursor = SystemMouseCursors.precise);
  }

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);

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
                Text(
                  widget.title,
                  style: TextStyle(fontSize: 11, color: colors.textSecondary),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Zoom out',
            onPressed: () => _zoom(1 / SheetViewport.defaultZoomStep),
            icon: const Icon(Icons.zoom_out),
          ),
          IconButton(
            tooltip: 'Zoom in',
            onPressed: () => _zoom(SheetViewport.defaultZoomStep),
            icon: const Icon(Icons.zoom_in),
          ),
          IconButton(
            tooltip: 'Fit sheet to window',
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
                case 'gcode':
                  _exportGcode();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'svg', child: Text('Export SVG (1:1)')),
              PopupMenuItem(value: 'dxf', child: Text('Export DXF')),
              PopupMenuItem(value: 'gcode', child: Text('Export laser G-code')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.md),
              child: Row(
                children: [
                  const Icon(Icons.file_download_outlined, size: 18),
                  const SizedBox(width: Space.xs),
                  Text('Export', style: TextStyle(fontSize: 13, color: colors.textPrimary)),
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
            SizedBox(
              width: 250,
              child: PanelList(controller: _controller),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: _buildCanvas(colors)),
            const VerticalDivider(width: 1),
            SizedBox(
              width: 320,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      child: InspectorPanel(controller: _controller),
                    ),
                  ),
                  const Divider(height: 1),
                  LayerToggles(controller: _controller),
                  const SizedBox(height: Space.sm),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCanvas(StudioColors colors) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        _canvasSize = size;
        final layout = _controller.layout;
        final sheetBounds = Rect.fromLTWH(0, 0, layout.widthMm, layout.heightMm);

        if (_fitRequested || _viewport == null) {
          _viewport = SheetViewport.fit(canvas: size, bounds: sheetBounds);
          _fitRequested = false;
        }
        final viewport = _viewport!;

        return Listener(
          onPointerSignal: (event) {
            if (event is PointerScrollEvent) {
              final factor = event.scrollDelta.dy > 0
                  ? 1 / SheetViewport.defaultZoomStep
                  : SheetViewport.defaultZoomStep;
              setState(() => _viewport = viewport.zoomedAt(event.localPosition, factor));
            }
          },
          child: MouseRegion(
            cursor: _canvasCursor,
            onHover: (event) => _updateHoverCursor(event.localPosition, viewport),
            child: GestureDetector(
              onScaleStart: (details) => _onScaleStart(details, viewport),
              onScaleUpdate: (details) => _onScaleUpdate(details, viewport),
              onScaleEnd: (_) => _onScaleEnd(),
              child: CustomPaint(
                size: size,
                painter: PatternPainter(
                  panels: _controller.resolved,
                  viewport: viewport,
                  layers: _controller.layers,
                  selectedIndex: _controller.selectedIndex,
                  selectedVertex: _controller.selectedVertex,
                  sheet: layout,
                  colors: colors,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}