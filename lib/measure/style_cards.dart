import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/measure/measure_form.dart';
import 'package:vesteera_desktop/measure/style_tiles.dart';
import 'package:vesteera_desktop/styles/style_catalogue.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// The sentence under every style list.
const String kStyleFooterLine =
    "Notes are saved on the customer's file. The pattern stays the base draft "
    'until the shape is built.';

BoxDecoration _card(StudioColors c) => BoxDecoration(
  color: c.surface,
  borderRadius: BorderRadius.circular(Corners.md),
  border: Border.all(color: c.border),
);

/// "What the pattern will use": a row per choice with what it does today.
class PatternUseCard extends StatelessWidget {
  const PatternUseCard({super.key, required this.form, this.bare = false});

  final MeasureFormState form;
  final bool bare;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final rows = form.selection.chosenOptions(StyleCatalogue.instance);
    final catalogue = StyleCatalogue.instance.forGarment(
      form.selection.garment,
    );
    final shape = rows
        .where((o) => o.availability == StyleAvailability.draftsToday)
        .length;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!bare)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'What the pattern will use',
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                if (rows.isNotEmpty)
                  Text(
                    '$shape of ${rows.length} shape the pattern',
                    key: const ValueKey('pattern-use-count'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                  ),
              ],
            ),
          ),
        if (rows.isEmpty)
          Text(
            'Nothing chosen yet. The pattern uses the standard '
            '${form.spec.label.toLowerCase()} draft.',
            key: const ValueKey('pattern-use-empty'),
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: c.textSecondary,
            ),
          )
        else
          for (final o in rows)
            Container(
              key: ValueKey('use-${o.axisId}'),
              padding: const EdgeInsets.symmetric(vertical: 5),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: c.border.withValues(alpha: 0.6)),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    o.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                  Row(
                    children: [
                      Text(
                        '${catalogue.axis(o.axisId)?.label ?? o.axisId} · ',
                        maxLines: 1,
                        style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                      ),
                      Flexible(
                        child: AvailabilityTag(o.availability, fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
            ),
      ],
    );
    if (bare) return body;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _card(c),
      child: SingleChildScrollView(child: body),
    );
  }
}

/// "Added to Measurements": the extra fields the chosen options need.
class AddedToMeasurementsCard extends StatelessWidget {
  const AddedToMeasurementsCard({
    super.key,
    required this.form,
    required this.onGo,
    this.bare = false,
  });

  final MeasureFormState form;
  final VoidCallback onGo;
  final bool bare;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final extras = form.styleExtras;
    final added = form.addedByStyle;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Added to Measurements',
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: bare ? 12.5 : 13,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                added.isEmpty ? 'none' : '${added.length} added',
                key: const ValueKey('added-count'),
                style: TextStyle(fontSize: 11.5, color: c.textTertiary),
              ),
            ],
          ),
        ),
        if (added.isEmpty)
          Text(
            extras.isEmpty
                ? 'This style uses only the standard measurements. Choose an '
                      'option that needs more, like padded cups, and the extra '
                      'fields appear here.'
                : 'Everything this style needs is already on the Measurements '
                      'list.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: c.textSecondary,
            ),
          )
        else ...[
          for (final x in added)
            Container(
              key: ValueKey('added-${x.key}'),
              padding: const EdgeInsets.symmetric(vertical: 5),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: c.border.withValues(alpha: 0.6)),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          x.spec.label,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                        Text(
                          x.forLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: c.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    x.movedUp ? 'moved up' : 'new field',
                    style: StudioText.num(
                      10.5,
                      weight: FontWeight.w400,
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const ValueKey('go-to-measurements'),
              onPressed: onGo,
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: Text(
                'Go to Measurements',
                style: TextStyle(color: c.primaryInk, fontSize: 12.5),
              ),
            ),
          ),
        ],
      ],
    );
    if (bare) return body;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _card(c),
      child: SingleChildScrollView(child: body),
    );
  }
}
