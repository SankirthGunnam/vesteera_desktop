import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:vesteera_desktop/shapes/png_trace.dart';
import 'package:vesteera_desktop/shapes/svg_import.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';

const shapeUploadTypes = XTypeGroup(
  label: 'Shape or picture',
  extensions: ['svg', 'png', 'jpg', 'jpeg', 'webp'],
);

typedef ShapeOpenPicker = Future<String?> Function();

Future<String?> pickShapeFile() async {
  final file = await openFile(acceptedTypeGroups: [shapeUploadTypes]);
  return file?.path;
}

class ImportedShape {
  const ImportedShape({
    required this.name,
    required this.points,
    this.imageBytes,
  });

  final String name;
  final List<Point2> points;
  final Uint8List? imageBytes;
}

/// Reads an uploaded SVG or picture and traces a cuttable outline.
Future<ImportedShape> importShapeFile(
  String path, {
  double longestMm = 80,
}) async {
  final file = File(path);
  final name = file.uri.pathSegments.isEmpty
      ? 'Uploaded shape'
      : file.uri.pathSegments.last.replaceAll(RegExp(r'\.[^.]+$'), '');
  final lower = path.toLowerCase();
  if (lower.endsWith('.svg')) {
    final svg = await file.readAsString();
    return ImportedShape(
      name: name,
      points: importSvgOutline(svg, longestMm: longestMm),
    );
  }
  final bytes = await file.readAsBytes();
  return ImportedShape(
    name: name,
    points: await traceImageOutline(bytes, longestMm: longestMm),
    imageBytes: bytes,
  );
}
