import 'dart:ui' show PathMetric;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/measure/garment_spec.dart';
import 'package:vesteera_desktop/measure/measure_form.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// Building blocks of the guided measurement screen.

// ---------------------------------------------------------------------------
// Dashed outline
// ---------------------------------------------------------------------------

class DashedBorderPainter extends CustomPainter {
  const DashedBorderPainter({
    required this.color,
    this.radius = Corners.sm,
    this.dash = 3,
    this.gap = 3,
    this.width = 1,
    this.circle = false,
  });

  final Color color;
  final double radius;
  final double dash;
  final double gap;
  final double width;
  final bool circle;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(width / 2);
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          rect,
          Radius.circular(circle ? size.shortestSide : radius),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    for (final PathMetric metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + dash), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(DashedBorderPainter old) =>
      old.color != color ||
      old.radius != radius ||
      old.width != width ||
      old.circle != circle;
}

/// A child with a dashed rounded outline.
class DashedBox extends StatelessWidget {
  const DashedBox({
    super.key,
    required this.child,
    required this.color,
    this.radius = Corners.sm,
    this.padding = EdgeInsets.zero,
    this.fill,
  });

  final Widget child;
  final Color color;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color? fill;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: DashedBorderPainter(color: color, radius: radius),
    child: Container(
      padding: padding,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: child,
    ),
  );
}

// ---------------------------------------------------------------------------
// Tick
// ---------------------------------------------------------------------------

enum TickState { empty, measured, fromSize, error }

TickState tickStateOf(MeasureFormState form, String key) {
  if (form.issueOf(key)?.isError ?? false) return TickState.error;
  return switch (form.sourceOf(key)) {
    FieldSource.typed => TickState.measured,
    FieldSource.fromSize => TickState.fromSize,
    FieldSource.empty => TickState.empty,
  };
}

class FieldTick extends StatelessWidget {
  const FieldTick({super.key, required this.state});
  final TickState state;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    const size = 16.0;
    switch (state) {
      case TickState.empty:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: c.controlBorder, width: 1.5),
          ),
        );
      case TickState.measured:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: c.primaryInk,
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.check, size: 12, color: c.background),
        );
      case TickState.fromSize:
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: DashedBorderPainter(
              color: c.textSecondary,
              dash: 2.5,
              gap: 2.5,
              width: 1.5,
              circle: true,
            ),
          ),
        );
      case TickState.error:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: c.error, width: 1.5),
          ),
          alignment: Alignment.center,
          child: Text(
            '!',
            style: TextStyle(
              fontSize: 10,
              height: 1,
              fontWeight: FontWeight.w700,
              color: c.error,
            ),
          ),
        );
    }
  }
}

// ---------------------------------------------------------------------------
// Field cell
// ---------------------------------------------------------------------------

/// One measurement: label with tick, input, and a status line that always
/// takes the same height so rows never jump.
class FieldCell extends StatefulWidget {
  const FieldCell({
    super.key,
    required this.form,
    required this.field,
    required this.focusNode,
    required this.onAdvance,
    this.enabled = true,
  });

  final MeasureFormState form;
  final MeasureFieldSpec field;
  final FocusNode focusNode;

  /// Enter (+1) and Shift+Enter (-1).
  final void Function(String key, int direction) onAdvance;
  final bool enabled;

  @override
  State<FieldCell> createState() => _FieldCellState();
}

class _FieldCellState extends State<FieldCell> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.form.textOf(widget.field.key),
  );
  double? _syncedMm;
  late bool _syncedInches = widget.form.inches;
  bool _typing = false;

  String get _key => widget.field.key;

  @override
  void initState() {
    super.initState();
    _syncedMm = widget.form.mmOf(_key);
    widget.form.addListener(_sync);
    widget.focusNode.addListener(_onFocus);
    widget.focusNode.onKeyEvent = _onKey;
  }

  @override
  void didUpdateWidget(FieldCell old) {
    super.didUpdateWidget(old);
    if (old.form != widget.form) {
      old.form.removeListener(_sync);
      widget.form.addListener(_sync);
    }
    if (old.focusNode != widget.focusNode) {
      old.focusNode.removeListener(_onFocus);
      widget.focusNode.addListener(_onFocus);
      widget.focusNode.onKeyEvent = _onKey;
    }
  }

  @override
  void dispose() {
    widget.form.removeListener(_sync);
    widget.focusNode.removeListener(_onFocus);
    _controller.dispose();
    super.dispose();
  }

  /// Pulls the form's value into the text box when something other than this
  /// box's own typing changed it (size picker, Up/Down, units, Clear, Undo).
  void _sync() {
    if (_typing || !mounted) return;
    final mm = widget.form.mmOf(_key);
    final inches = widget.form.inches;
    if (mm != _syncedMm || inches != _syncedInches) {
      _syncedMm = mm;
      _syncedInches = inches;
      _controller.text = widget.form.textOf(_key);
      if (widget.focusNode.hasFocus) _selectAll();
    }
  }

  void _selectAll() {
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _controller.text.length,
    );
  }

  void _onFocus() {
    if (widget.focusNode.hasFocus) {
      _selectAll();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.focusNode.hasFocus) {
          Scrollable.maybeOf(context)?.position.ensureVisible(
            context.findRenderObject()!,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
            duration: const Duration(milliseconds: 100),
          );
        }
      });
    } else {
      // Tidy what was typed ("36.50" -> "36.5") once the field is left.
      final mm = widget.form.mmOf(_key);
      if (mm != null) _controller.text = widget.form.formatMm(mm, key: _key);
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final keyboard = HardwareKeyboard.instance;
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (keyboard.isMetaPressed || keyboard.isControlPressed) {
        return KeyEventResult.ignored; // Cmd+Enter belongs to Get pattern
      }
      if (event is KeyRepeatEvent) return KeyEventResult.handled;
      widget.form.confirm(_key);
      widget.onAdvance(_key, keyboard.isShiftPressed ? -1 : 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown) {
      widget.form.nudge(_key, key == LogicalKeyboardKey.arrowUp ? 1 : -1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _onChanged(String text) {
    _typing = true;
    widget.form.setText(_key, text);
    _syncedMm = widget.form.mmOf(_key);
    _syncedInches = widget.form.inches;
    _typing = false;
  }

  @override
  Widget build(BuildContext context) {
    final form = widget.form;
    final f = widget.field;
    final c = StudioColors.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([form, widget.focusNode]),
      builder: (context, _) {
        final value = form.valueOf(f.key);
        final issue = form.issueOf(f.key);
        final focused = widget.focusNode.hasFocus;
        final fromSize = value.source == FieldSource.fromSize;
        final error = issue?.isError ?? false;
        final hint = value.isEmpty ? form.styleDefaultFor(f) : null;
        final hintText = hint?.split(' ').first;

        final inputBorderColor = error ? c.error : c.controlBorder;
        final input = Container(
          height: 38,
          decoration: BoxDecoration(
            color: c.background,
            borderRadius: BorderRadius.circular(Corners.sm),
            border: fromSize && !focused
                ? null
                : Border.all(
                    color: focused ? c.primaryInk : inputBorderColor,
                    width: focused ? 2 : 1,
                  ),
          ),
          child: CustomPaint(
            foregroundPainter: fromSize && !focused
                ? DashedBorderPainter(color: c.controlBorder)
                : null,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: ValueKey('field-${f.key}'),
                    controller: _controller,
                    focusNode: widget.focusNode,
                    enabled: widget.enabled,
                    textAlign: TextAlign.right,
                    cursorColor: c.primaryInk,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                        f.isCount ? RegExp(r'[0-9]') : RegExp(r'[0-9.,/ ]'),
                      ),
                    ],
                    style: StudioText.num(
                      15,
                      color: fromSize ? c.textSecondary : c.textPrimary,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      hintText: hintText,
                      hintStyle: StudioText.num(
                        15,
                        color: c.textTertiary.withValues(alpha: 0.6),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    onChanged: _onChanged,
                  ),
                ),
                if (!f.isCount)
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.raised,
                      borderRadius: const BorderRadius.horizontal(
                        right: Radius.circular(Corners.sm - 1),
                      ),
                    ),
                    child: Text(
                      form.unitLabel,
                      style: StudioText.num(
                        12.5,
                        weight: FontWeight.w400,
                        color: c.textTertiary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    f.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: focused ? c.textPrimary : c.textSecondary,
                    ),
                  ),
                ),
                FieldTick(
                  key: ValueKey('tick-${f.key}'),
                  state: tickStateOf(form, f.key),
                ),
              ],
            ),
            const SizedBox(height: 6),
            input,
            const SizedBox(height: 4),
            SizedBox(
              height: 16,
              child: _StatusLine(form: form, field: f, issue: issue),
            ),
          ],
        );
      },
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({
    required this.form,
    required this.field,
    required this.issue,
  });

  final MeasureFormState form;
  final MeasureFieldSpec field;
  final FieldIssue? issue;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final style = TextStyle(fontSize: 11.5, height: 1.2, color: c.textTertiary);
    final key = field.key;
    final value = form.valueOf(key);
    final issue = this.issue;

    if (issue != null) {
      final color = issue.isError ? c.error : c.textSecondary;
      return Row(
        key: ValueKey('status-$key'),
        children: [
          Icon(
            issue.isError ? Icons.error_outline : Icons.warning_amber_rounded,
            size: 12,
            color: color,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              issue.message,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style.copyWith(color: color),
            ),
          ),
        ],
      );
    }
    final echo = form.echoOf(key);
    if (value.source == FieldSource.fromSize) {
      return Row(
        key: ValueKey('status-$key'),
        children: [
          Flexible(
            flex: 3,
            child: DashedBox(
              color: c.textTertiary,
              radius: 2,
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Text(
                'from Size ${_sizeLabel(form.selectedSize)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
          ),
          if (echo != null) ...[
            const SizedBox(width: 6),
            Flexible(
              flex: 2,
              child: Text(
                echo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: StudioText.num(
                  11.5,
                  weight: FontWeight.w400,
                  color: c.textTertiary,
                ),
              ),
            ),
          ],
        ],
      );
    }
    if (echo != null) {
      return Text(
        echo,
        key: ValueKey('status-$key'),
        style: StudioText.num(
          11.5,
          weight: FontWeight.w400,
          color: c.textTertiary,
        ),
      );
    }
    if (value.isEmpty) {
      final styleDefault = form.styleDefaultFor(field);
      final note = styleDefault != null
          ? 'Style default $styleDefault. Not filled.'
          : form.emptyNoteFor(field);
      if (note.isNotEmpty) {
        return Text(
          note,
          key: ValueKey('status-$key'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        );
      }
    }
    return const SizedBox.shrink();
  }
}

String _sizeLabel(num? size) {
  if (size == null) return '';
  return size == size.roundToDouble() ? size.toStringAsFixed(0) : '$size';
}

// ---------------------------------------------------------------------------
// Size tape
// ---------------------------------------------------------------------------

class SizeTape extends StatelessWidget {
  const SizeTape({super.key, required this.form, this.enabled = true});

  final MeasureFormState form;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final spec = form.spec;
    if (!spec.hasSizes) {
      return DashedBox(
        color: c.controlBorder,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(Icons.info_outline, size: 16, color: c.textTertiary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'No size templates for ${spec.label.toLowerCase()} yet. '
                'Type each measurement.',
                style: TextStyle(fontSize: 12.5, color: c.textSecondary),
              ),
            ),
          ],
        ),
      );
    }
    final selected = form.selectedSize;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 42,
          decoration: BoxDecoration(
            border: Border.all(color: c.controlBorder),
            borderRadius: BorderRadius.circular(Corners.sm),
          ),
          child: Row(
            children: [
              for (final size in spec.sizes)
                Expanded(
                  child: _SizeCell(
                    key: ValueKey('size-$size'),
                    size: size,
                    selected: selected == size,
                    enabled: enabled,
                    onTap: () => selected == size
                        ? form.removeSize()
                        : form.applySize(size),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                selected == null
                    ? 'Pick a size to pre-fill. Armhole and neck depths are '
                          'never filled.'
                    : 'Starting values for a typical Size '
                          '${_sizeLabel(selected)}. Measure your customer.',
                style: TextStyle(fontSize: 12, color: c.textSecondary),
              ),
            ),
            if (selected != null)
              InkWell(
                key: const ValueKey('remove-size'),
                onTap: enabled ? form.removeSize : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Text(
                    'Remove size values',
                    style: TextStyle(fontSize: 12, color: c.primaryInk),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _SizeCell extends StatelessWidget {
  const _SizeCell({
    super.key,
    required this.size,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final int size;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: 'Size $size',
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Container(
          margin: selected ? const EdgeInsets.all(1) : EdgeInsets.zero,
          decoration: BoxDecoration(
            color: selected ? c.raised : null,
            borderRadius: BorderRadius.circular(Corners.sm),
            border: selected ? Border.all(color: c.accent, width: 1.5) : null,
          ),
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: Container(width: 1, color: selected ? null : c.border),
              ),
              Center(
                child: Text(
                  '$size',
                  style: StudioText.num(
                    14,
                    color: selected ? c.textPrimary : c.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tip card
// ---------------------------------------------------------------------------

class TipCard extends StatelessWidget {
  const TipCard({super.key, required this.form, required this.field});

  final MeasureFormState form;
  final MeasureFieldSpec field;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Container(
      key: const ValueKey('tip-card'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: _cardDecoration(c),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.straighten, size: 18, color: c.primaryInk),
              const SizedBox(width: 10),
              Flexible(
                flex: 3,
                child: Text(
                  field.label,
                  key: const ValueKey('tip-label'),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
              ),
              if (!field.isEssential || field.placeholderTip) ...[
                const SizedBox(width: 10),
                DashedBox(
                  color: c.textTertiary,
                  radius: 2,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  child: Text(
                    field.placeholderTip ? 'Placeholder tip' : 'Optional',
                    style: TextStyle(fontSize: 11, color: c.textSecondary),
                  ),
                ),
              ],
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  form.usualFor(field),
                  key: const ValueKey('tip-usual'),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StudioText.num(
                    12,
                    weight: FontWeight.w400,
                    color: c.textTertiary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            form.tipFor(field),
            key: const ValueKey('tip-text'),
            style: TextStyle(fontSize: 14, height: 1.5, color: c.textPrimary),
          ),
        ],
      ),
    );
  }
}

BoxDecoration _cardDecoration(StudioColors c) => BoxDecoration(
  color: c.surface,
  borderRadius: BorderRadius.circular(Corners.md),
  border: Border.all(color: c.border),
);

// ---------------------------------------------------------------------------
// Summary and Style cards
// ---------------------------------------------------------------------------

class SummaryCard extends StatelessWidget {
  const SummaryCard({super.key, required this.form, this.bare = false});

  final MeasureFormState form;

  /// Without its own card chrome (inside the tabbed card).
  final bool bare;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final fromSize = form.fromSizeCount;
    final measured = form.progress;
    final head = fromSize > 0
        ? '$measured measured · $fromSize from Size '
              '${_sizeLabel(form.selectedSize)}'
        : '$measured measured';
    final essentials = form.spec.essentials;
    final half = (essentials.length / 2).ceil();
    final added = form.addedAdvanced;
    final footer = added.isEmpty
        ? 'Stored in millimetres, shown in ${form.inches ? 'inches' : 'cm'}'
        : 'Also: ${[for (final f in added) '${f.shortLabel} ${form.formatMm(form.mmOf(f.key)!, key: f.key)}'].join(', ')}'
              '${form.inches ? ' in' : ' cm'}';

    Widget column(List<MeasureFieldSpec> items) => Column(
      children: [for (final f in items) _SummaryRow(form: form, field: f)],
    );

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!bare)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Text(
                  'Summary',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    head,
                    key: const ValueKey('summary-head'),
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                  ),
                ),
              ],
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: column(essentials.sublist(0, half))),
            const SizedBox(width: 24),
            Expanded(child: column(essentials.sublist(half))),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          footer,
          key: const ValueKey('summary-footer'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11.5, color: c.textTertiary),
        ),
      ],
    );
    if (bare) return body;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(c),
      child: body,
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.form, required this.field});
  final MeasureFormState form;
  final MeasureFieldSpec field;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final value = form.valueOf(field.key);
    final error = form.issueOf(field.key)?.isError ?? false;
    final fromSize = value.source == FieldSource.fromSize;
    final Color color = error
        ? c.error
        : fromSize
        ? c.textSecondary
        : c.textPrimary;
    final text = value.isEmpty ? '–' : form.formatMm(value.mm!, key: field.key);
    return Container(
      height: 30,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: c.border.withValues(alpha: 0.6)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              field.shortLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: c.textSecondary),
            ),
          ),
          Text(
            text,
            key: ValueKey('summary-${field.key}'),
            style:
                StudioText.num(
                  13.5,
                  color: value.isEmpty ? c.textTertiary : color,
                ).copyWith(
                  decoration: fromSize ? TextDecoration.underline : null,
                  decorationStyle: TextDecorationStyle.dashed,
                  decorationColor: c.textTertiary,
                ),
          ),
          if (!value.isEmpty && !field.isCount) ...[
            const SizedBox(width: 3),
            Text(
              form.unitLabel,
              style: StudioText.num(
                11,
                weight: FontWeight.w400,
                color: c.textTertiary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Progress tape
// ---------------------------------------------------------------------------

class ProgressTape extends StatelessWidget {
  const ProgressTape({super.key, required this.form});
  final MeasureFormState form;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final narrow = form.totalCount > 10;
    return Row(
      key: const ValueKey('progress-tape'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final f in form.spec.essentials)
          Padding(
            padding: const EdgeInsets.only(right: 3),
            child: _Segment(
              state: tickStateOf(form, f.key),
              colors: c,
              narrow: narrow,
            ),
          ),
        // Fields the style added: the same, dashed until measured.
        for (final x in form.addedByStyle)
          Padding(
            padding: const EdgeInsets.only(right: 3),
            child: _Segment(
              key: ValueKey('tape-${x.key}'),
              state: switch (tickStateOf(form, x.key)) {
                TickState.empty => TickState.fromSize,
                final other => other,
              },
              colors: c,
              narrow: narrow,
            ),
          ),
      ],
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    super.key,
    required this.state,
    required this.colors,
    this.narrow = false,
  });
  final TickState state;
  final StudioColors colors;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final c = colors;
    final w = narrow ? 14.0 : 20.0;
    const h = 8.0;
    switch (state) {
      case TickState.measured:
        return Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: c.primaryInk,
            borderRadius: BorderRadius.circular(1),
          ),
        );
      case TickState.fromSize:
        return SizedBox(
          width: w,
          height: h,
          child: CustomPaint(
            painter: DashedBorderPainter(
              color: c.primaryInk,
              radius: 1,
              dash: 3,
              gap: 2,
            ),
          ),
        );
      case TickState.error:
        return Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(1),
            border: Border.all(color: c.error, width: 1.5),
          ),
        );
      case TickState.empty:
        return Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(1),
            border: Border.all(color: c.controlBorder),
          ),
        );
    }
  }
}
