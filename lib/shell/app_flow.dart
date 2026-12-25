import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/documents/contract.dart';
import 'package:vesteera_desktop/documents/documents_scope.dart';
import 'package:vesteera_desktop/domain/draft_request_ops.dart';
import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/screens/measure_screen.dart';
import 'package:vesteera_desktop/screens/studio_screen.dart';
import 'package:vesteera_desktop/shapes/custom_shape.dart';
import 'package:vesteera_desktop/shell/format.dart';
import 'package:vesteera_desktop/shell/garment_picker.dart';
import 'package:vesteera_desktop/shapes/shape_library.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/studio/contract.dart';
import 'package:vesteera_desktop/styles/style_selection.dart';
import 'package:vesteera_desktop/studio/ids.dart';

/// What the shell's buttons do: start, open and resume customers' work.
///
/// Kept separate from the widgets so it can be tested without the shell UI.
/// Every method takes a [BuildContext] below the app's Navigator.
class AppFlow {
  const AppFlow({required this.engine, required this.hub});

  final PatternEngine engine;
  final DocumentsHub hub;

  CustomerLibrary? get library => hub.library;
  StudioSettings? get studio => hub.studio;
  ShapeLibrary? get shapes => hub.shapes;

  /// "New measurement": pick a garment (or a saved customer), then the form.
  Future<void> newMeasurement(BuildContext context) async {
    final choice = await showGarmentPicker(context, library: library);
    if (choice == null || !context.mounted) return;
    final customer = choice.customer;
    if (customer == null) {
      await startGarment(context, choice.garment);
    } else {
      await newGarmentFor(context, customer, garment: choice.garment);
    }
  }

  /// Opens a motif in the studio so it can be fitted, laid out and cut.
  Future<void> openShape(BuildContext context, CustomShape shape) {
    return _push(
      context,
      StudioScreen(
        engine: engine,
        panels: [shape.toPanel()],
        title: shape.name,
        shape: shape,
      ),
    );
  }

  /// A new customer's blank form for [garment] (the Home tiles skip the picker).
  /// With [style] the form opens with those style choices already made.
  Future<void> startGarment(
    BuildContext context,
    GarmentKind garment, {
    StyleSelection? style,
  }) {
    final now = DateTime.now();
    final draft = MeasurementDocument(
      customerId: newCustomerId(),
      customerName: '',
      request: engine.sampleDraftRequest(garment),
      inches: studio?.defaultInches ?? false,
      createdAt: now,
      updatedAt: now,
    );
    return _push(
      context,
      MeasureScreen(
        engine: engine,
        draft: draft,
        startGarment: garment,
        initialStyle: style,
      ),
    );
  }

  /// A new garment for an existing [customer]: same id, name and phone, body
  /// measurements copied from their latest file. Asks for the garment unless
  /// [garment] is given.
  Future<void> newGarmentFor(
    BuildContext context,
    Customer customer, {
    GarmentKind? garment,
    VoidCallback? onShowInCustomers,
  }) async {
    var kind = garment;
    if (kind == null) {
      final choice = await showGarmentPicker(context, customer: customer);
      if (choice == null || !context.mounted) return;
      kind = choice.garment;
    }
    final latest = await _read(
      context,
      customer.latest.path,
      showInCustomers: onShowInCustomers,
    );
    if (latest == null || !context.mounted) return;
    final old = latest.request;
    final base = engine.sampleDraftRequest(kind);
    double keep(double previous, double fallback) =>
        previous > 0 ? previous : fallback;
    final request = base.copyWith(
      bustMm: keep(old.bustMm, base.bustMm),
      waistMm: keep(old.waistMm, base.waistMm),
      hipMm: keep(old.hipMm, base.hipMm),
      shoulderMm: keep(old.shoulderMm, base.shoulderMm),
      acrossBackMm: keep(old.acrossBackMm, base.acrossBackMm),
    );
    final now = DateTime.now();
    final draft = MeasurementDocument(
      customerId: customer.id,
      customerName: customer.name,
      phone: customer.phone,
      request: request,
      inches: latest.inches,
      createdAt: now,
      updatedAt: now,
    );
    await _push(
      context,
      MeasureScreen(engine: engine, draft: draft, startGarment: kind),
    );
  }

  /// Opens the measurement form on the customer's latest file to update it.
  Future<void> remeasure(
    BuildContext context,
    Customer customer, {
    VoidCallback? onShowInCustomers,
  }) async {
    final path = customer.latest.path;
    final document = await _read(
      context,
      path,
      showInCustomers: onShowInCustomers,
    );
    if (document == null || !context.mounted) return;
    await _push(
      context,
      MeasureScreen(
        engine: engine,
        initial: SavedDocument(path: path, document: document),
      ),
    );
  }

  /// Opens a file of the library: the studio if it has panels, else the form.
  Future<void> openLibraryFile(
    BuildContext context,
    LibraryFile file, {
    VoidCallback? onShowInCustomers,
  }) async {
    if (!file.isReadable) {
      _unreadable(
        context,
        file.error ?? '',
        showInCustomers: onShowInCustomers,
      );
      return;
    }
    final document = await _read(
      context,
      file.path,
      showInCustomers: onShowInCustomers,
    );
    if (document == null || !context.mounted) return;
    await _open(context, SavedDocument(path: file.path, document: document));
  }

  /// Shows the system "Open" dialog, then opens what was chosen.
  Future<void> openFile(BuildContext context) async {
    try {
      final saved = await hub.service.openWithDialog();
      if (saved == null || !context.mounted) return;
      await _open(context, saved);
    } on FormatException catch (error) {
      if (context.mounted) _unreadable(context, error.message);
    } on FileSystemException catch (error) {
      if (context.mounted) _unreadable(context, error.message);
    }
  }

  Future<void> openRecent(BuildContext context, RecentEntry entry) async {
    final document = await _read(context, entry.path, forgetPath: entry.path);
    if (document == null || !context.mounted) return;
    await _open(context, SavedDocument(path: entry.path, document: document));
  }

  /// Opens [saved] where the tailor left off: the studio if the pattern was
  /// already drafted, otherwise the measurement form.
  Future<void> _open(BuildContext context, SavedDocument saved) async {
    await hub.recent.record(saved);
    if (!context.mounted) return;
    final document = saved.document;
    final panels = document.panels;
    await _push(
      context,
      panels != null
          ? StudioScreen(
              engine: engine,
              panels: panels,
              document: document,
              path: saved.path,
              title: documentTitle(
                document.customerName,
                document.request.garment,
              ),
              onSaved: (s) => library?.noteSaved(libraryFileFromSaved(s)),
            )
          : MeasureScreen(engine: engine, initial: saved),
    );
  }

  Future<void> _push(BuildContext context, Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (context) => screen));
    unawaited(library?.refresh());
  }

  /// Reads [path], or shows why it cannot be and returns `null`.
  Future<MeasurementDocument?> _read(
    BuildContext context,
    String path, {
    VoidCallback? showInCustomers,
    String? forgetPath,
  }) async {
    try {
      return await hub.service.read(path);
    } on FormatException catch (error) {
      if (context.mounted) {
        _unreadable(
          context,
          error.message,
          showInCustomers: showInCustomers,
          forgetPath: forgetPath,
        );
      }
    } on FileSystemException catch (error) {
      if (context.mounted) {
        _unreadable(
          context,
          error.message,
          showInCustomers: showInCustomers,
          forgetPath: forgetPath,
        );
      }
    }
    return null;
  }

  void _unreadable(
    BuildContext context,
    String message, {
    VoidCallback? showInCustomers,
    String? forgetPath,
  }) {
    final text = message.isEmpty ? 'That file could not be opened.' : message;
    SnackBarAction? action;
    if (forgetPath != null) {
      action = SnackBarAction(
        label: 'Remove from recent',
        onPressed: () => hub.recent.forget(forgetPath),
      );
    } else if (showInCustomers != null) {
      action = SnackBarAction(
        label: 'Show in Customers',
        onPressed: showInCustomers,
      );
    }
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(text),
        duration: const Duration(seconds: 8),
        action: action,
      ),
    );
  }
}
