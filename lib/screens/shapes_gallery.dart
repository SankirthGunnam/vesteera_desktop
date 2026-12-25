import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/shapes/custom_shape.dart';
import 'package:vesteera_desktop/shapes/shape_geometry.dart';
import 'package:vesteera_desktop/shapes/shape_import.dart';
import 'package:vesteera_desktop/shapes/shape_library.dart';
import 'package:vesteera_desktop/screens/shape_editor_screen.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';
import 'package:vesteera_desktop/widgets/settings_widgets.dart';
import 'package:vesteera_desktop/widgets/shape_preview.dart';

/// Gallery of motifs: built-in templates, drawn shapes, and uploaded pictures.
class ShapesGallery extends StatefulWidget {
  const ShapesGallery({
    super.key,
    required this.library,
    required this.onOpenShape,
    this.pickFile,
    this.importFile,
  });

  final ShapeLibrary library;
  final void Function(CustomShape shape) onOpenShape;
  final ShapeOpenPicker? pickFile;
  final Future<ImportedShape> Function(String path)? importFile;

  @override
  State<ShapesGallery> createState() => _ShapesGalleryState();
}

class _ShapesGalleryState extends State<ShapesGallery> {
  String _query = '';
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    widget.library.addListener(_onLibrary);
    widget.library.refresh();
  }

  @override
  void didUpdateWidget(ShapesGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.library != widget.library) {
      oldWidget.library.removeListener(_onLibrary);
      widget.library.addListener(_onLibrary);
    }
  }

  @override
  void dispose() {
    widget.library.removeListener(_onLibrary);
    super.dispose();
  }

  void _onLibrary() {
    if (mounted) setState(() {});
  }

  List<CustomShape> get _visible {
    final q = _query.trim().toLowerCase();
    final all = widget.library.shapes;
    if (q.isEmpty) return all;
    return [
      for (final s in all)
        if (s.name.toLowerCase().contains(q)) s,
    ];
  }

  Future<void> _create() async {
    await Navigator.of(context).push<CustomShape>(
      MaterialPageRoute(
        builder: (_) => ShapeEditorScreen(library: widget.library),
      ),
    );
  }

  Future<void> _upload() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final path = await (widget.pickFile ?? pickShapeFile)();
      if (path == null) return;
      final imported = await (widget.importFile ?? importShapeFile)(path);
      if (!mounted) return;
      final named = await _askNameAndSize(imported.name);
      if (named == null) return;
      await widget.library.save(
        CustomShape(
          id: '',
          name: named.$1,
          source: ShapeSource.uploaded,
          points: scaleLongestSide(imported.points, named.$2),
          updatedAt: DateTime.now(),
        ),
        imageBytes: imported.imageBytes,
      );
    } on FormatException catch (error) {
      setState(() => _error = error.message);
    } catch (error) {
      setState(() => _error = 'Could not read that file. $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<(String, double)?> _askNameAndSize(String suggested) async {
    final name = TextEditingController(text: suggested);
    final size = TextEditingController(text: '80');
    final result = await showDialog<(String, double)>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Add this shape'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const ValueKey('upload-shape-name'),
                controller: name,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('upload-shape-size'),
                controller: size,
                decoration: const InputDecoration(
                  labelText: 'Longest side (mm)',
                ),
                keyboardType: TextInputType.number,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final n = name.text.trim();
                final mm = double.tryParse(size.text.trim()) ?? 0;
                if (n.isEmpty || mm < 5) return;
                Navigator.pop(context, (n, mm));
              },
              child: const Text('Add to gallery'),
            ),
          ],
        );
      },
    );
    name.dispose();
    size.dispose();
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    final shapes = _visible;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(
          title: 'Shapes',
          subtitle:
              'Motifs and patches to cut and stitch onto a dress. Start from a '
              'template, draw your own, or upload an SVG or PNG.',
        ),
        const SizedBox(height: Space.md),
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.icon(
              key: const ValueKey('shape-new'),
              onPressed: _busy ? null : _create,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('New shape'),
            ),
            OutlinedButton.icon(
              key: const ValueKey('shape-upload'),
              onPressed: _busy ? null : _upload,
              icon: const Icon(Icons.upload_file, size: 18),
              label: const Text('Upload shape or PNG'),
            ),
            SizedBox(
              width: 240,
              child: TextField(
                key: const ValueKey('shape-search'),
                decoration: const InputDecoration(
                  hintText: 'Search shapes',
                  isDense: true,
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: Space.sm),
          Text(_error!, style: TextStyle(color: colors.error, fontSize: 13)),
        ],
        const SizedBox(height: Space.lg),
        Expanded(
          child: shapes.isEmpty
              ? Center(
                  child: Text(
                    'No shapes match that search.',
                    style: TextStyle(color: colors.textSecondary),
                  ),
                )
              : GridView.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 220,
                    mainAxisSpacing: Space.md,
                    crossAxisSpacing: Space.md,
                    childAspectRatio: 0.82,
                  ),
                  itemCount: shapes.length,
                  itemBuilder: (context, i) {
                    final shape = shapes[i];
                    return _ShapeCard(
                      shape: shape,
                      onOpen: () => widget.onOpenShape(shape),
                      onDelete: shape.builtin
                          ? null
                          : () => widget.library.delete(shape.id),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _ShapeCard extends StatelessWidget {
  const _ShapeCard({required this.shape, required this.onOpen, this.onDelete});

  final CustomShape shape;
  final VoidCallback onOpen;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    final b = shape.bounds;
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corners.lg),
        side: BorderSide(color: colors.border),
      ),
      child: InkWell(
        key: ValueKey('shape-${shape.id}'),
        onTap: onOpen,
        borderRadius: BorderRadius.circular(Corners.lg),
        child: Padding(
          padding: const EdgeInsets.all(Space.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: PatternLayerColors.sheet,
                    borderRadius: BorderRadius.circular(Corners.md),
                  ),
                  child: ShapePreview(points: shape.points),
                ),
              ),
              const SizedBox(height: Space.sm),
              Text(
                shape.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
              Text(
                '${b.width.toStringAsFixed(0)} × ${b.height.toStringAsFixed(0)} mm'
                '${shape.builtin ? ' · template' : ''}',
                style: StudioText.num(11.5, color: colors.textTertiary),
              ),
              if (onDelete != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: onDelete,
                    child: const Text('Remove'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
