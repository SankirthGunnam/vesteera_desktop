import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/documents/contract.dart';
import 'package:vesteera_desktop/shapes/shape_library.dart';
import 'package:vesteera_desktop/studio/contract.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';

/// What the screens need to save customers' work: where files are read and
/// written, and the recent list.
class DocumentsHub {
  const DocumentsHub({
    required this.service,
    required this.recent,
    this.library,
    this.studio,
    this.shapes,
  });

  final DocumentService service;
  final RecentFiles recent;

  /// The customer database (null in older tests).
  final CustomerLibrary? library;

  /// Studio-wide preferences: shop name, default units, library folder.
  final StudioSettings? studio;

  /// Motifs the tailor draws or uploads for appliqué.
  final ShapeLibrary? shapes;
}

/// Makes the [DocumentsHub] available to every screen below it.
class DocumentsScope extends InheritedWidget {
  const DocumentsScope({super.key, required this.hub, required super.child});

  final DocumentsHub hub;

  /// The hub in scope, or `null` when there is none (as in a test that pumps a
  /// single screen); screens then work as before but cannot save. This does not
  /// subscribe the caller.
  static DocumentsHub? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<DocumentsScope>()?.hub;

  static DocumentsHub of(BuildContext context) {
    final hub = maybeOf(context);
    assert(hub != null, 'No DocumentsScope above this context');
    return hub!;
  }

  @override
  bool updateShouldNotify(DocumentsScope oldWidget) => hub != oldWidget.hub;
}

/// "Saree blouse", "Lehenga", "Petticoat" or "Kameez".
String garmentName(GarmentKind garment) => switch (garment) {
  GarmentKind.sareeBlouse => 'Saree blouse',
  GarmentKind.lehenga => 'Lehenga',
  GarmentKind.petticoat => 'Petticoat',
  GarmentKind.kameez => 'Kameez',
};

/// "Anita Rao — Saree blouse", or "Untitled — Saree blouse" without a name.
String documentTitle(String customerName, GarmentKind garment) {
  final name = customerName.trim();
  return '${name.isEmpty ? 'Untitled' : name} — ${garmentName(garment)}';
}

/// What the tailor chose when asked about unsaved changes.
enum UnsavedChoice { save, discard, cancel }

/// Asks "Save changes?" before leaving a screen with unsaved work. Closing the
/// dialog any other way counts as [UnsavedChoice.cancel].
Future<UnsavedChoice> askSaveChanges(BuildContext context, String title) async {
  final choice = await showDialog<UnsavedChoice>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Save changes?'),
      content: Text(
        'You have changes to $title that are not saved yet. '
        'Save them before you leave, or they will be lost.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(UnsavedChoice.cancel),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(UnsavedChoice.discard),
          child: const Text('Discard'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(UnsavedChoice.save),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  return choice ?? UnsavedChoice.cancel;
}
