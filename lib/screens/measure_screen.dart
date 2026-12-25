import 'dart:io' show FileSystemException;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/documents/contract.dart';
import 'package:vesteera_desktop/documents/documents_scope.dart';
import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/measure/garment_spec.dart';
import 'package:vesteera_desktop/measure/measure_form.dart';
import 'package:vesteera_desktop/measure/measure_widgets.dart';
import 'package:vesteera_desktop/measure/style_cards.dart';
import 'package:vesteera_desktop/measure/style_step.dart';
import 'package:vesteera_desktop/styles/style_catalogue.dart';
import 'package:vesteera_desktop/styles/style_search.dart';
import 'package:vesteera_desktop/styles/style_selection.dart';
import 'package:vesteera_desktop/screens/studio_screen.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/studio/ids.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';
import 'package:vesteera_desktop/widgets/garment_plate.dart';

/// 0 or 7 to 15 digits; spaces, + - ( ) are allowed as separators.
String? validatePhone(String? raw) {
  final text = raw?.trim() ?? '';
  if (text.isEmpty) {
    return null;
  }
  const message = 'Phone numbers have 7 to 15 digits';
  if (!RegExp(r'^[0-9 +\-()]+$').hasMatch(text)) {
    return message;
  }
  final digits = text.replaceAll(RegExp(r'[^0-9]'), '').length;
  return digits >= 7 && digits <= 15 ? null : message;
}

/// Guided measurement form ("fitting sheet"): the customer's identity on top,
/// the numbers on the left, the drawing and tip on the right, progress and
/// Get pattern pinned to the bottom.
class MeasureScreen extends StatefulWidget {
  const MeasureScreen({
    super.key,
    required this.engine,
    this.initial,
    this.draft,
    this.startGarment,
    this.onSaved,
    this.initialStyle,
  });

  final PatternEngine engine;

  /// An UNSAVED starting document: a new customer, or a new garment for an
  /// existing one. Its identity and measurements prefill the form; it has no
  /// file yet, so the first save asks where to put it. Wins over
  /// [startGarment] and [initial]. Numbers equal to the engine's sample values
  /// are treated as not yet measured, so a new customer starts blank.
  final MeasurementDocument? draft;

  /// The garment tab to start on when there is no [draft].
  final GarmentKind? startGarment;

  /// Style choices to start from (picked on the Styles page). Applied to the
  /// form for [startGarment]; not a change the tailor still has to save.
  final StyleSelection? initialStyle;

  /// Called after every successful save.
  final ValueChanged<SavedDocument>? onSaved;

  /// A customer's saved work to continue. When omitted the form starts blank.
  final SavedDocument? initial;

  @override
  State<MeasureScreen> createState() => _MeasureScreenState();
}

class _MeasureScreenState extends State<MeasureScreen> {
  /// The document the form starts from, if any.
  MeasurementDocument? get _seed => widget.draft ?? widget.initial?.document;

  late final MeasureFormState _form;
  late final TextEditingController _name = TextEditingController(
    text: _seed?.customerName ?? '',
  );
  late final TextEditingController _phone = TextEditingController(
    text: _seed?.phone ?? '',
  );
  late final TextEditingController _notes = TextEditingController(
    text: _seed?.notes ?? '',
  );

  /// Never shown. Kept from the draft/file, or assigned once when missing.
  late String _customerId = _seed?.customerId ?? '';

  /// The document as last saved (or as opened); the form is "unsaved" when it
  /// differs from this.
  late MeasurementDocument _base;
  late String? _path = widget.draft != null ? null : widget.initial?.path;
  bool _busy = false;
  bool _saving = false;
  String? _notice;

  final Map<String, FocusNode> _nodes = {};
  final FocusNode _getNode = FocusNode(debugLabel: 'get-pattern');
  String? _focusedKey;
  int _summaryTab = 0;
  MeasureStep _step = MeasureStep.measurements;
  final ValueNotifier<StylePreview?> _preview = ValueNotifier(null);

  @override
  void initState() {
    super.initState();
    final seed = _seed;
    final hub = DocumentsScope.maybeOf(context);
    if (seed != null) {
      _form = MeasureFormState.fromDocument(
        seed,
        sample: widget.draft == null
            ? null
            : widget.engine.sampleDraftRequest(widget.draft!.request.garment),
      );
    } else {
      _form = MeasureFormState(
        garment: widget.startGarment ?? GarmentKind.sareeBlouse,
        inches: hub?.studio?.defaultInches ?? true,
      );
    }
    final start = widget.initialStyle;
    if (start != null && widget.initial == null) _form.setSelection(start);
    final now = DateTime.now();
    final style = _form.styleForDocument;
    _base =
        seed?.copyWith(
          request: _form.buildRequest(),
          style: style,
          clearStyle: style == null,
          styleMeasurements: _form.styleMeasurements,
        ) ??
        MeasurementDocument(
          customerName: '',
          request: _form.buildRequest(),
          inches: _form.inches,
          createdAt: now,
          updatedAt: now,
          style: style,
          styleMeasurements: _form.styleMeasurements,
        );
    _form.addListener(_onFormChanged);
  }

  @override
  void dispose() {
    _form.removeListener(_onFormChanged);
    _form.dispose();
    _preview.dispose();
    _name.dispose();
    _phone.dispose();
    _notes.dispose();
    for (final node in _nodes.values) {
      node.dispose();
    }
    _getNode.dispose();
    super.dispose();
  }

  void _onFormChanged() {
    if (_notice != null) _notice = null;
  }

  DocumentsHub? get _hub => DocumentsScope.maybeOf(context);

  DraftRequest get _request => _form.buildRequest();

  bool get _dirty =>
      _hub != null &&
      (_name.text.trim() != _base.customerName ||
          _phone.text.trim() != _base.phone ||
          _notes.text.trim() != _base.notes ||
          _request != _base.request ||
          _form.styleForDocument != _base.style ||
          !mapEquals(_form.styleMeasurements, _base.styleMeasurements) ||
          _form.inches != _base.inches);

  String get _title => documentTitle(_name.text, _form.garment);

  /// The form as a document. Pattern panels from an earlier drafting are kept
  /// only while the measurements are unchanged, since otherwise they are stale.
  MeasurementDocument _currentDocument() {
    if (_customerId.isEmpty) {
      _customerId = newCustomerId();
    }
    final request = _request;
    final style = _form.styleForDocument;
    return _base.copyWith(
      style: style,
      clearStyle: style == null,
      styleMeasurements: _form.styleMeasurements,
      customerId: _customerId,
      phone: _phone.text.trim(),
      customerName: _name.text.trim(),
      notes: _notes.text.trim(),
      request: request,
      inches: _form.inches,
      clearPanels: request != _base.request,
      updatedAt: DateTime.now(),
    );
  }

  /// Whether this form edits someone already in the customer database.
  bool get _isExistingCustomer =>
      _path != null || (widget.draft?.customerName.trim().isNotEmpty ?? false);

  void _message(String text) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 3)),
    );
  }

  // ---- focus ----

  FocusNode _nodeFor(String key) {
    final id = '${_form.garment.name}/$key';
    return _nodes.putIfAbsent(id, () {
      final node = FocusNode(debugLabel: id);
      node.addListener(() {
        if (node.hasFocus && mounted && _focusedKey != key) {
          setState(() => _focusedKey = key);
        }
      });
      return node;
    });
  }

  /// Fields the style added that sit above the essentials.
  List<MeasureFieldSpec> get _added => [
    for (final x in _form.addedByStyle) x.spec,
  ];

  List<MeasureFieldSpec> get _order => [
    ..._added,
    ..._form.spec.essentials,
    if (_form.advancedOpen)
      for (final f in _form.spec.advanced)
        if (!_added.any((a) => a.key == f.key)) f,
  ];

  void _advance(String key, int direction) {
    final order = _order;
    final index = order.indexWhere((f) => f.key == key);
    if (index < 0) return;
    final next = index + direction;
    if (next >= order.length) {
      _getNode.requestFocus();
    } else if (next >= 0) {
      _nodeFor(order[next].key).requestFocus();
    }
  }

  void _jumpTo(String key) {
    final field = _form.fieldSpec(key);
    if (field == null) return;
    if (_step != MeasureStep.measurements) {
      setState(() => _step = MeasureStep.measurements);
    }
    if (!field.isEssential &&
        !_added.any((a) => a.key == key) &&
        !_form.advancedOpen) {
      _form.setAdvancedOpen(true);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _nodeFor(key).requestFocus();
    });
  }

  // ---- save ----

  /// Saves to the customer's file, asking where the first time. Returns
  /// whether it was saved.
  Future<bool> _save({bool quiet = false}) async {
    final hub = _hub;
    if (hub == null || _saving) {
      return false;
    }
    if (validatePhone(_phone.text) != null) {
      setState(() => _notice = 'Fix the phone number, then save again.');
      return false;
    }
    _saving = true;
    try {
      final document = _currentDocument();
      final path = _path;
      final SavedDocument? saved;
      if (path == null) {
        final name = document.customerName;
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
        _base = saved!.document;
        _path = saved.path;
        _notice = null;
      });
      if (!quiet) {
        _message('Saved');
      }
      return true;
    } on FileSystemException catch (error) {
      if (mounted) {
        _message(
          'Could not save: ${error.message}. Try again, or choose another '
          'folder.',
        );
      }
      return false;
    } finally {
      _saving = false;
    }
  }

  Future<void> _onBack() async {
    final choice = await askSaveChanges(context, _title);
    if (choice == UnsavedChoice.cancel) {
      return;
    }
    if (choice == UnsavedChoice.save && !await _save(quiet: true)) {
      return;
    }
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  // ---- drafting ----

  /// Why Get pattern cannot run yet, and where to look.
  void _explainNotReady() {
    final errors = _form.errorFields;
    if (errors.isNotEmpty) {
      _jumpTo(errors.first.key);
      return;
    }
    final missing = _form.missingEssentials;
    if (missing.isNotEmpty) {
      _jumpTo(missing.first.key);
      setState(() => _notice = 'Still needed: ${_names(missing)}.');
    }
  }

  Future<void> _generate() async {
    if (_busy) {
      return;
    }
    if (!_form.canDraft) {
      _explainNotReady();
      return;
    }
    setState(() {
      _busy = true;
      _notice = null;
    });
    _form.clearCoreError();
    // Drafting runs synchronously in Rust, so give the busy state one frame to
    // paint before the UI thread is occupied.
    await Future<void>.delayed(const Duration(milliseconds: 32));
    try {
      // A customer who already has a file keeps it up to date, so the studio
      // can be resumed later.
      if (_hub != null && _path != null) {
        await _save(quiet: true);
      }
      if (!mounted) {
        return;
      }
      final request = _request;
      final saved = _base;
      final resume =
          _hub != null && saved.panels != null && request == saved.request;
      final panels = resume
          ? saved.panels!
          : widget.engine.generateGarment(request);
      setState(() => _busy = false);
      final document = _hub == null ? null : _currentDocument();
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => StudioScreen(
            engine: widget.engine,
            panels: panels,
            title: garmentName(request.garment),
            document: document,
            path: _path,
            onSaved: (saved) {
              if (mounted) {
                setState(() {
                  _base = saved.document;
                  _path = saved.path;
                });
              }
            },
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _busy = false);
      final core = _form.setCoreError(error.toString());
      if (core.fieldKey != null) _jumpTo(core.fieldKey!);
    }
  }

  void _clear() {
    final snapshot = _form.clear();
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: const Text('Measurements cleared'),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => _form.restore(snapshot),
        ),
      ),
    );
  }

  // ---- build ----

  @override
  Widget build(BuildContext context) {
    final hub = _hub;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _onBack();
        }
      },
      child: CallbackShortcuts(
        bindings: {
          if (hub != null) ...{
            const SingleActivator(LogicalKeyboardKey.keyS, meta: true): _save,
            const SingleActivator(LogicalKeyboardKey.keyS, control: true):
                _save,
          },
          const SingleActivator(LogicalKeyboardKey.enter, meta: true):
              _generate,
          const SingleActivator(LogicalKeyboardKey.enter, control: true):
              _generate,
        },
        child: Focus(
          autofocus: true,
          child: ListenableBuilder(
            listenable: _form,
            builder: (context, _) => _buildScaffold(hub),
          ),
        ),
      ),
    );
  }

  Widget _buildScaffold(DocumentsHub? hub) {
    final c = StudioColors.of(context);
    final core = _form.coreError;
    return Scaffold(
      backgroundColor: c.background,
      body: Column(
        children: [
          _topBar(c, hub),
          if (validatePhone(_phone.text) != null) _phoneStrip(c),
          _tabsRow(c),
          Expanded(
            child: AbsorbPointer(absorbing: _busy, child: _body(c)),
          ),
          if (core != null)
            _coreBanner(c, core)
          else if (_notice != null)
            _noticeBanner(c, _notice!),
          _bottomBar(c),
        ],
      ),
    );
  }

  // ---- top bar ----

  Widget _topBar(StudioColors c, DocumentsHub? hub) {
    final isMac = defaultTargetPlatform == TargetPlatform.macOS;
    final canPop = Navigator.of(context).canPop();
    final narrow = MediaQuery.sizeOf(context).width < 1000;
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        children: [
          if (canPop) ...[
            // Pops through PopScope, so unsaved changes ask first.
            BackButton(
              key: const ValueKey('back-button'),
              color: c.textPrimary,
              style: const ButtonStyle(
                fixedSize: WidgetStatePropertyAll(Size(36, 36)),
                padding: WidgetStatePropertyAll(EdgeInsets.zero),
              ),
            ),
            const SizedBox(width: 12),
          ],
          if (hub == null)
            Text(
              'New pattern',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            )
          else ...[
            SizedBox(
              width: narrow ? 190 : 252,
              child: _barField(
                c,
                key: const ValueKey('name-field'),
                controller: _name,
                hint: 'Customer name (optional)',
                bold: true,
                capitalization: TextCapitalization.words,
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: narrow ? 130 : 148,
              child: _barField(
                c,
                key: const ValueKey('phone-field'),
                controller: _phone,
                hint: 'Phone',
                invalid: validatePhone(_phone.text) != null,
                formatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9 +\-()]')),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _barField(
                c,
                key: const ValueKey('notes-field'),
                controller: _notes,
                hint: 'Notes: fabric, fit, deadline...',
              ),
            ),
            const SizedBox(width: 16),
            _saveState(c),
            const SizedBox(width: 12),
            OutlinedButton(
              key: const ValueKey('save-button'),
              onPressed: () => _save(),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                foregroundColor: c.textPrimary,
                side: BorderSide(color: c.controlBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.save_outlined, size: 16),
                  const SizedBox(width: 8),
                  const Text('Save'),
                  const SizedBox(width: 8),
                  _KeyCap(isMac ? '⌘S' : 'Ctrl S'),
                ],
              ),
            ),
          ],
          if (hub == null) const Spacer(),
        ],
      ),
    );
  }

  Widget _saveState(StudioColors c) {
    final dirty = _dirty;
    final String text;
    if (dirty) {
      text = 'Unsaved changes';
    } else if (_path != null) {
      text = 'Saved ${_clock(_base.updatedAt.toLocal())}';
    } else {
      text = 'Not saved yet';
    }
    return Row(
      key: const ValueKey('save-state'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Tooltip(
          message: dirty ? 'Unsaved changes' : '',
          child: Container(
            key: dirty ? const ValueKey('unsaved-dot') : null,
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: dirty ? VesteeraPalette.primaryInk : null,
              shape: BoxShape.circle,
              border: dirty ? null : Border.all(color: c.textTertiary),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(fontSize: 12, color: c.textTertiary)),
      ],
    );
  }

  String _clock(DateTime t) {
    final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final minute = t.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${t.hour < 12 ? 'am' : 'pm'}';
  }

  Widget _barField(
    StudioColors c, {
    required Key key,
    required TextEditingController controller,
    required String hint,
    bool bold = false,
    bool invalid = false,
    TextCapitalization capitalization = TextCapitalization.none,
    List<TextInputFormatter>? formatters,
  }) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(Corners.sm),
          borderSide: BorderSide(color: color, width: width),
        );
    return SizedBox(
      height: 36,
      child: TextField(
        key: key,
        controller: controller,
        textCapitalization: capitalization,
        inputFormatters: formatters,
        enabled: !_busy,
        maxLines: 1,
        cursorColor: c.primaryInk,
        style: TextStyle(
          fontSize: bold ? 15 : 13.5,
          fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
          color: c.textPrimary,
        ),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: c.background,
          hintText: hint,
          hintStyle: TextStyle(
            fontSize: bold ? 15 : 13.5,
            fontWeight: FontWeight.w400,
            color: c.textTertiary,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 9,
          ),
          border: border(invalid ? c.error : c.controlBorder),
          enabledBorder: border(invalid ? c.error : c.controlBorder),
          focusedBorder: border(c.primaryInk, 2),
        ),
        onChanged: (_) => setState(() {}),
      ),
    );
  }

  Widget _phoneStrip(StudioColors c) => Container(
    width: double.infinity,
    color: c.surface,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
    child: Row(
      children: [
        Icon(Icons.error_outline, size: 13, color: c.error),
        const SizedBox(width: 6),
        Text(
          validatePhone(_phone.text)!,
          style: TextStyle(fontSize: 12, color: c.error),
        ),
      ],
    ),
  );

  // ---- tabs ----

  Widget _tabsRow(StudioColors c) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      color: c.background,
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final spec in GarmentSpec.all) ...[
                    _GarmentTab(
                      key: ValueKey('tab-${spec.garment.name}'),
                      spec: spec,
                      selected: _form.garment == spec.garment,
                      count: _countFor(spec),
                      onTap: () {
                        _form.setGarment(spec.garment);
                        setState(() => _focusedKey = null);
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (_isExistingCustomer && _hub != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        'Saved customer · changes update their file',
                        key: const ValueKey('saved-customer-note'),
                        style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text('Units', style: TextStyle(fontSize: 12, color: c.textTertiary)),
          const SizedBox(width: 8),
          _UnitsToggle(form: _form),
        ],
      ),
    );
  }

  int _countFor(GarmentSpec spec) {
    return spec.garment == _form.garment
        ? _form.progress
        : _form.typedCount(spec.garment);
  }

  // ---- body ----

  Widget _body(StudioColors c) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 1260;
        final left = !compact
            ? 600.0
            : (constraints.maxWidth < 1000 ? 456.0 : 500.0);
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: left, child: _formCard(c, left)),
              const SizedBox(width: 16),
              Expanded(child: _rightColumn(c, compact, constraints.maxHeight)),
            ],
          ),
        );
      },
    );
  }

  Widget _formCard(StudioColors c, double width) {
    return Container(
      decoration: _card(c),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: StepSwitch(
              form: _form,
              step: _step,
              onChanged: (s) => setState(() => _step = s),
            ),
          ),
          Divider(height: 1, color: c.border),
          Expanded(
            child: _step == MeasureStep.style
                ? StyleStep(
                    key: ValueKey('style-step-${_form.garment.name}'),
                    form: _form,
                    preview: _preview,
                    enabled: !_busy,
                    onGoMeasurements: () =>
                        setState(() => _step = MeasureStep.measurements),
                  )
                : _measurementsBody(c, width),
          ),
        ],
      ),
    );
  }

  Widget _measurementsBody(StudioColors c, double width) {
    final spec = _form.spec;
    // Card border (1px a side) + padding (20 a side) eat into the pane.
    final inner = width - 2 - 40;
    // Two columns whenever the pane is wide enough; one only when narrow.
    final cols = width >= 440 ? 2 : 1;
    final cell = ((inner - 16 * (cols - 1)) / cols).floorToDouble();
    Widget grid(List<MeasureFieldSpec> fields) => Wrap(
      spacing: 16,
      runSpacing: 4,
      children: [
        for (final f in fields)
          SizedBox(
            width: cell,
            child: FieldCell(
              key: ValueKey('cell-${_form.garment.name}-${f.key}'),
              form: _form,
              field: f,
              focusNode: _nodeFor(f.key),
              enabled: !_busy,
              onAdvance: _advance,
            ),
          ),
      ],
    );
    final added = _added;
    final advanced = [
      for (final f in spec.advanced)
        if (!added.any((a) => a.key == f.key)) f,
    ];
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            key: const ValueKey('form-scroll'),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (added.isNotEmpty) ...[
                  Row(
                    children: [
                      Text(
                        'Added by your style',
                        key: const ValueKey('added-group'),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _form.styleSummary,
                          textAlign: TextAlign.right,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: c.textTertiary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  grid(added),
                  const SizedBox(height: 12),
                  Divider(height: 1, color: c.border),
                  const SizedBox(height: 16),
                ],
                if (spec.provisional) ...[
                  DashedBox(
                    color: c.controlBorder,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 16,
                          color: c.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            spec.provisionalNote ?? 'Provisional fields.',
                            key: const ValueKey('provisional-note'),
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.4,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Row(
                  children: [
                    Text(
                      'Start from a size',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'Optional',
                      style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizeTape(form: _form, enabled: !_busy),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Text(
                      'Measurements',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _KeyCap('Enter'),
                            const SizedBox(width: 4),
                            Text(
                              'next field',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: c.textTertiary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            _KeyCap('↑ ↓'),
                            const SizedBox(width: 4),
                            Text(
                              _form.inches ? 'nudge ¼ in' : 'nudge ½ cm',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: c.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                grid(spec.essentials),
                if (advanced.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Divider(height: 1, color: c.border),
                  InkWell(
                    key: const ValueKey('more-measurements'),
                    onTap: () => _form.setAdvancedOpen(!_form.advancedOpen),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        children: [
                          AnimatedRotation(
                            turns: _form.advancedOpen ? 0 : -0.25,
                            duration: const Duration(milliseconds: 120),
                            child: Icon(
                              Icons.expand_more,
                              size: 18,
                              color: c.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'More measurements',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _moreSummary(advanced.length),
                              key: const ValueKey('more-summary'),
                              textAlign: TextAlign.right,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: c.textTertiary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_form.advancedOpen) grid(advanced),
                ],
              ],
            ),
          ),
        ),
        Divider(height: 1, color: c.border),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Style never blocks Get pattern.',
                  style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                ),
              ),
              TextButton(
                key: const ValueKey('next-style'),
                onPressed: () => setState(() => _step = MeasureStep.style),
                child: Text(
                  'Next: Style  ›',
                  style: TextStyle(color: c.primaryInk, fontSize: 12.5),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _moreSummary(int total) {
    final added = _form.addedAdvanced.length;
    return added == 0 ? '$total optional' : '$total optional · $added added';
  }

  BoxDecoration _card(StudioColors c) => BoxDecoration(
    color: c.surface,
    borderRadius: BorderRadius.circular(Corners.md),
    border: Border.all(color: c.border),
  );

  // ---- right column ----

  Widget _rightColumn(StudioColors c, bool compact, double height) {
    final spec = _form.spec;
    final plateKey = _focusedKey ?? spec.essentials.first.key;
    final field = _form.fieldSpec(plateKey) ?? spec.essentials.first;
    final mm = _form.mmOf(field.key);
    final valueLabel = mm == null
        ? '– ${field.isCount ? '' : _form.unitLabel}'.trim()
        : '${_form.formatMm(mm, key: field.key)}'
              '${field.isCount ? '' : ' ${_form.unitLabel}'}';
    final plate = ClipRRect(
      borderRadius: BorderRadius.circular(Corners.md),
      child: ValueListenableBuilder<StylePreview?>(
        valueListenable: _preview,
        builder: (context, shown, _) {
          // Previewing what is already chosen is not a preview.
          final preview =
              shown != null &&
                  shown.ids.entries.any(
                    (e) => _form.selection.optionIdFor(e.key) != e.value,
                  )
              ? shown
              : null;
          return Stack(
            children: [
              Positioned.fill(
                child: GarmentPlate(
                  garment: _form.garment,
                  focusKey: field.key,
                  valueLabel: valueLabel,
                  styleIds: {..._form.styleIds, ...?preview?.ids},
                ),
              ),
              _plateCaption(preview),
            ],
          );
        },
      ),
    );
    final tip = TipCard(form: _form, field: field);

    if (!compact && height >= 680) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: plate),
          const SizedBox(height: 16),
          tip,
          const SizedBox(height: 16),
          SizedBox(height: 252, child: _cardsRow()),
        ],
      );
    }
    return ListView(
      key: const ValueKey('right-scroll'),
      children: [
        SizedBox(height: 300, child: plate),
        const SizedBox(height: 16),
        tip,
        const SizedBox(height: 16),
        if (compact)
          _tabbedCard(c)
        else
          SizedBox(height: 252, child: _cardsRow()),
      ],
    );
  }

  Widget _cardsRow() => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(flex: 5, child: SummaryCard(form: _form)),
      const SizedBox(width: 16),
      Expanded(flex: 5, child: PatternUseCard(form: _form)),
      const SizedBox(width: 16),
      Expanded(
        flex: 4,
        child: AddedToMeasurementsCard(form: _form, onGo: _goMeasurements),
      ),
    ],
  );

  void _goMeasurements() => setState(() => _step = MeasureStep.measurements);

  /// Title and notes laid over the plate: what is drawn, preview, note tag.
  Widget _plateCaption(StylePreview? preview) {
    final c = StudioColors.of(context);
    const ink = Color(0xFF1565C0);
    const inkSoft = Color(0xFF4A5666);
    final selection = _form.selection;
    final note = plateNoteOption(
      selection,
      previewAxis: preview?.axisId,
      previewOption: preview?.option?.id,
    );
    final title = preview != null
        ? 'Preview: ${preview.title ?? ''}'
        : (selection.isEmpty
              ? 'Your style: defaults'
              : 'Your style: ${_form.styleSummary}');
    final axisLabel = note == null
        ? null
        : StyleCatalogue.instance
              .forGarment(selection.garment)
              .axis(note.axisId)
              ?.label;
    return Positioned.fill(
      child: IgnorePointer(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      key: const ValueKey('plate-title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ),
                  if (preview != null) ...[
                    const SizedBox(width: 8),
                    const Text(
                      'not chosen yet',
                      key: ValueKey('plate-preview-caption'),
                      style: TextStyle(fontSize: 11.5, color: ink),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              if (note != null)
                Container(
                  key: const ValueKey('plate-note-tag'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xE6FFFFFF),
                    borderRadius: BorderRadius.circular(Corners.sm),
                    border: Border.all(color: inkSoft.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.description_outlined,
                        size: 13,
                        color: inkSoft,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Saved as a note. ${axisLabel ?? note.axisId}: '
                          '${note.label} is on the customer\'s file; the '
                          'drawing stays the standard one.',
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.3,
                            color: c.background,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabbedCard(StudioColors c) {
    Widget tab(int index, String label) => InkWell(
      key: ValueKey('summary-tab-$index'),
      onTap: () => setState(() => _summaryTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: _summaryTab == index ? c.accent : Colors.transparent,
              width: 1.5,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: _summaryTab == index ? c.textPrimary : c.textSecondary,
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _card(c),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              tab(0, 'Summary'),
              const SizedBox(width: 16),
              tab(1, 'Pattern'),
              const SizedBox(width: 16),
              tab(
                2,
                _form.addedByStyle.isEmpty
                    ? 'Added'
                    : 'Added +${_form.addedByStyle.length}',
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_summaryTab == 0)
            SummaryCard(form: _form, bare: true)
          else if (_summaryTab == 1)
            PatternUseCard(form: _form, bare: true)
          else
            AddedToMeasurementsCard(
              form: _form,
              bare: true,
              onGo: _goMeasurements,
            ),
        ],
      ),
    );
  }

  // ---- banners ----

  Widget _coreBanner(StudioColors c, CoreError core) {
    final key = core.fieldKey;
    final field = key == null ? null : _form.spec.field(key);
    return Container(
      key: const ValueKey('core-error-banner'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.error)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, size: 16, color: c.error),
          const SizedBox(width: 8),
          Expanded(
            child: SelectableText(
              core.message,
              style: TextStyle(fontSize: 13, color: c.textPrimary),
            ),
          ),
          if (field != null)
            TextButton(
              key: const ValueKey('core-error-go'),
              onPressed: () => _jumpTo(field.key),
              child: Text(
                'Go to ${field.label}',
                style: TextStyle(color: c.primaryInk),
              ),
            ),
        ],
      ),
    );
  }

  Widget _noticeBanner(StudioColors c, String text) => Container(
    key: const ValueKey('notice-banner'),
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
    decoration: BoxDecoration(
      color: c.surface,
      border: Border(top: BorderSide(color: c.border)),
    ),
    child: Text(text, style: TextStyle(fontSize: 13, color: c.textSecondary)),
  );

  // ---- bottom bar ----

  String _names(List<MeasureFieldSpec> fields) {
    final names = [for (final f in fields) f.shortLabel];
    if (names.length <= 2) return names.join(' and ');
    return '${names[0]}, ${names[1]} and ${names.length - 2} more';
  }

  Widget _bottomBar(StudioColors c) {
    final ready = _form.canDraft;
    final spec = _form.spec;
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: Row(
        children: [
          ProgressTape(form: _form),
          const SizedBox(width: 12),
          Text(
            '${_form.progress} of ${_form.totalCount}',
            key: const ValueKey('progress-count'),
            style: StudioText.num(13, color: c.textSecondary),
          ),
          const SizedBox(width: 16),
          Expanded(child: _statusSentence(c, ready, spec)),
          if (MediaQuery.sizeOf(context).width >= 1240) ...[
            _styleButton(c),
            const SizedBox(width: 8),
          ],
          TextButton(
            key: const ValueKey('clear-button'),
            onPressed: _busy ? null : _clear,
            child: Text(
              'Clear measurements',
              style: TextStyle(color: c.primaryInk, fontSize: 13),
            ),
          ),
          const SizedBox(width: 16),
          _getPatternButton(c, ready),
        ],
      ),
    );
  }

  Widget _styleButton(StudioColors c) => OutlinedButton(
    key: const ValueKey('bar-style'),
    onPressed: () => setState(() => _step = MeasureStep.style),
    style: OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      minimumSize: const Size(0, 44),
      side: BorderSide(color: c.controlBorder),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Style', style: TextStyle(fontSize: 10.5, color: c.textTertiary)),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 140),
          child: Text(
            _form.styleSummary,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _statusSentence(StudioColors c, bool ready, GarmentSpec spec) {
    final base = TextStyle(fontSize: 13, color: c.textPrimary);
    Widget link(MeasureFieldSpec f) => InkWell(
      key: ValueKey('jump-${f.key}'),
      onTap: () => _jumpTo(f.key),
      child: Text(f.shortLabel, style: base.copyWith(color: c.primaryInk)),
    );
    List<Widget> links(List<MeasureFieldSpec> fields, {int max = 2}) {
      final shown = fields.take(max).toList();
      final out = <Widget>[];
      for (var i = 0; i < shown.length; i++) {
        if (i > 0) {
          out.add(
            Text(
              i == shown.length - 1 && fields.length <= max ? ' and ' : ', ',
              style: base,
            ),
          );
        }
        out.add(link(shown[i]));
      }
      if (fields.length > max) {
        out.add(Text(' and ${fields.length - max} more', style: base));
      }
      return out;
    }

    final errors = _form.errorFields;
    final List<Widget> children;
    if (errors.isNotEmpty) {
      children = [
        Text(
          errors.length == 1
              ? 'Fix 1 value: '
              : 'Fix ${errors.length} values: ',
          style: base.copyWith(color: c.error),
        ),
        ...links(errors),
      ];
    } else if (!ready) {
      children = [
        Text('Still needed: ', style: base.copyWith(color: c.textSecondary)),
        ...links(_form.missingEssentials),
      ];
    } else {
      final styles = _form.selection.isEmpty ? '' : _form.styleSummary;
      final notes = _form.selection
          .chosenOptions(StyleCatalogue.instance)
          .where((o) => o.availability == StyleAvailability.savesAsNote)
          .length;
      children = [
        Text('Ready to draft.', style: base),
        if (styles.isNotEmpty)
          Text(' $styles.', style: base.copyWith(color: c.textSecondary)),
        if (notes > 0)
          Text(
            ' $notes ${notes == 1 ? 'note' : 'notes'} only.',
            key: const ValueKey('notes-only'),
            style: base.copyWith(color: c.textSecondary),
          ),
      ];
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          key: const ValueKey('status-sentence'),
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      ),
    );
  }

  Widget _getPatternButton(StudioColors c, bool ready) {
    final isMac = defaultTargetPlatform == TargetPlatform.macOS;
    final Widget label = _busy
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
              const Text('Drafting pattern...'),
            ],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Get pattern'),
              if (ready) ...[
                const SizedBox(width: 10),
                _KeyCap(isMac ? '⌘↵' : 'Ctrl ↵', onPrimary: true),
              ],
            ],
          );
    final enabled = ready && !_busy;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled || _busy ? null : _explainNotReady,
      child: Semantics(
        button: true,
        enabled: enabled,
        child: FilledButton(
          key: const ValueKey('get-pattern'),
          focusNode: _getNode,
          onPressed: enabled ? _generate : null,
          style: FilledButton.styleFrom(
            minimumSize: const Size(160, 44),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            backgroundColor: _busy
                ? VesteeraPalette.primary
                : VesteeraPalette.primary,
            foregroundColor: Colors.white,
            disabledBackgroundColor: c.raised,
            disabledForegroundColor: c.textTertiary,
            textStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          child: label,
        ),
      ),
    );
  }
}

class _KeyCap extends StatelessWidget {
  const _KeyCap(this.text, {this.onPrimary = false});
  final String text;
  final bool onPrimary;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final color = onPrimary ? Colors.white70 : c.textTertiary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: onPrimary ? Colors.white38 : c.controlBorder),
      ),
      child: Text(
        text,
        style: StudioText.num(11, weight: FontWeight.w400, color: color),
      ),
    );
  }
}

class _GarmentTab extends StatelessWidget {
  const _GarmentTab({
    super.key,
    required this.spec,
    required this.selected,
    required this.count,
    required this.onTap,
  });

  final GarmentSpec spec;
  final bool selected;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final chip = Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: selected ? c.raised : null,
        borderRadius: BorderRadius.circular(Corners.sm),
        border: selected
            ? Border.all(color: c.accent, width: 1.5)
            : spec.provisional
            ? null
            : Border.all(color: c.controlBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            spec.label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: selected ? c.textPrimary : c.textSecondary,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count/${spec.essentialCount}',
            style: StudioText.num(
              11.5,
              weight: FontWeight.w400,
              color: c.textTertiary,
            ),
          ),
        ],
      ),
    );
    return Tooltip(
      message: spec.provisional ? 'Provisional fields' : spec.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Corners.sm),
        child: spec.provisional && !selected
            ? CustomPaint(
                foregroundPainter: DashedBorderPainter(color: c.controlBorder),
                child: chip,
              )
            : chip,
      ),
    );
  }
}

class _UnitsToggle extends StatelessWidget {
  const _UnitsToggle({required this.form});
  final MeasureFormState form;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    Widget segment(String label, bool inches, Key key) {
      final selected = form.inches == inches;
      return InkWell(
        key: key,
        onTap: () => form.setInches(inches),
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          color: selected ? c.raised : null,
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                Icon(Icons.check, size: 13, color: c.textPrimary),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: selected ? c.textPrimary : c.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Corners.sm),
        border: Border.all(color: c.controlBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          segment('inches', true, const ValueKey('units-in')),
          Container(width: 1, height: 32, color: c.controlBorder),
          segment('cm', false, const ValueKey('units-cm')),
        ],
      ),
    );
  }
}
