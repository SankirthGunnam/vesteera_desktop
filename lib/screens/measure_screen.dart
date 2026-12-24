import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/domain/draft_request_ops.dart';
import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/screens/studio_screen.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// Measurement form: pick a garment, enter the customer's numbers, draft.
class MeasureScreen extends StatefulWidget {
  const MeasureScreen({super.key, required this.engine});

  final PatternEngine engine;

  @override
  State<MeasureScreen> createState() => _MeasureScreenState();
}

class _MeasureScreenState extends State<MeasureScreen> {
  late DraftRequest _request = widget.engine.sampleDraftRequest(
    GarmentKind.sareeBlouse,
  );
  bool _inches = false;
  String? _error;

  void _setGarment(GarmentKind garment) {
    setState(() {
      _request = widget.engine.sampleDraftRequest(garment);
      _error = null;
    });
  }

  double _display(double millimetres) =>
      _inches ? millimetres / 25.4 : millimetres / 10.0;

  double _toMm(double entered) => _inches ? entered * 25.4 : entered * 10.0;

  void _setMm(DraftRequest Function(double millimetres) update, String raw) {
    final parsed = double.tryParse(raw.trim());
    if (parsed == null) {
      return;
    }
    setState(() => _request = update(_toMm(parsed)));
  }

  void _generate() {
    try {
      final panels = widget.engine.generateGarment(_request);
      if (!mounted) {
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => StudioScreen(
            engine: widget.engine,
            panels: panels,
            title: _garmentLabel(_request.garment),
          ),
        ),
      );
    } catch (error) {
      setState(() => _error = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('New pattern'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) => StudioScreen(engine: widget.engine),
                ),
              );
            },
            child: const Text('Open blank studio'),
          ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(Space.lg),
            children: [
              Text(
                'Customer measurements',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: Space.sm),
              Text(
                'Take body measurements snug, over the clothes she will wear. '
                'Leave a style field at 0 to use the drafting formula, then '
                'adjust the generated pattern on the canvas.',
                style: TextStyle(fontSize: 13, color: colors.textSecondary),
              ),
              const SizedBox(height: Space.lg),
              Wrap(
                spacing: Space.sm,
                runSpacing: Space.sm,
                children: [
                  for (final garment in GarmentKind.values)
                    ChoiceChip(
                      label: Text(_garmentLabel(garment)),
                      selected: _request.garment == garment,
                      onSelected: (_) => _setGarment(garment),
                    ),
                ],
              ),
              const SizedBox(height: Space.md),
              Align(
                alignment: Alignment.centerLeft,
                child: SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('cm')),
                    ButtonSegment(value: true, label: Text('inches')),
                  ],
                  selected: {_inches},
                  onSelectionChanged: (value) =>
                      setState(() => _inches = value.first),
                ),
              ),
              const SizedBox(height: Space.lg),
              ..._fieldsFor(_request.garment),
              if (_error != null) ...[
                const SizedBox(height: Space.md),
                Text(_error!, style: const TextStyle(color: VesteeraPalette.error)),
              ],
              const SizedBox(height: Space.lg),
              FilledButton.icon(
                onPressed: _generate,
                icon: const Icon(Icons.architecture),
                label: const Text('Generate pattern'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _fieldsFor(GarmentKind garment) {
    switch (garment) {
      case GarmentKind.sareeBlouse:
        return [
          _mmField('Bust', _request.bustMm, (v) => _request.copyWith(bustMm: v)),
          _mmField('Waist', _request.waistMm, (v) => _request.copyWith(waistMm: v)),
          _mmField('Shoulder', _request.shoulderMm, (v) => _request.copyWith(shoulderMm: v)),
          _mmField('Blouse length', _request.blouseLengthMm, (v) => _request.copyWith(blouseLengthMm: v)),
          _mmField('Bust level', _request.bustLevelMm, (v) => _request.copyWith(bustLevelMm: v)),
          _mmField('Sleeve length', _request.sleeveLengthMm, (v) => _request.copyWith(sleeveLengthMm: v)),
          _mmField('Sleeve round', _request.sleeveRoundMm, (v) => _request.copyWith(sleeveRoundMm: v)),
          _mmField('Front neck depth (0 = formula)', _request.frontNeckMm, (v) => _request.copyWith(frontNeckMm: v)),
          _mmField('Back neck depth (0 = formula)', _request.backNeckMm, (v) => _request.copyWith(backNeckMm: v)),
          _mmField('Armhole depth (0 = formula)', _request.armholeDepthMm, (v) => _request.copyWith(armholeDepthMm: v)),
        ];
      case GarmentKind.lehenga:
        return [
          _mmField('Waist', _request.waistMm, (v) => _request.copyWith(waistMm: v)),
          _mmField('Hip', _request.hipMm, (v) => _request.copyWith(hipMm: v)),
          _mmField('Lehenga length', _request.skirtLengthMm, (v) => _request.copyWith(skirtLengthMm: v)),
          _mmField('Ghera / flare', _request.gheraMm, (v) => _request.copyWith(gheraMm: v)),
          _mmField('Waist ease', _request.waistEaseMm, (v) => _request.copyWith(waistEaseMm: v)),
          _intField('Kali count', _request.kaliCount, (v) => _request.copyWith(kaliCount: v)),
        ];
      case GarmentKind.petticoat:
        return [
          _mmField('Waist', _request.waistMm, (v) => _request.copyWith(waistMm: v)),
          _mmField('Hip', _request.hipMm, (v) => _request.copyWith(hipMm: v)),
          _mmField('Petticoat length', _request.skirtLengthMm, (v) => _request.copyWith(skirtLengthMm: v)),
          _mmField('Waist ease', _request.waistEaseMm, (v) => _request.copyWith(waistEaseMm: v)),
          _mmField('Belt width', _request.beltWidthMm, (v) => _request.copyWith(beltWidthMm: v)),
          _intField('Panel count', _request.panelCount, (v) => _request.copyWith(panelCount: v)),
        ];
      case GarmentKind.kameez:
        return [
          _mmField('Bust', _request.bustMm, (v) => _request.copyWith(bustMm: v)),
          _mmField('Waist', _request.waistMm, (v) => _request.copyWith(waistMm: v)),
          _mmField('Hip', _request.hipMm, (v) => _request.copyWith(hipMm: v)),
          _mmField('Across back', _request.acrossBackMm, (v) => _request.copyWith(acrossBackMm: v)),
          _mmField('Kameez length', _request.kameezLengthMm, (v) => _request.copyWith(kameezLengthMm: v)),
          _mmField('Sleeve length', _request.sleeveLengthMm, (v) => _request.copyWith(sleeveLengthMm: v)),
          _mmField('Sleeve round', _request.sleeveRoundMm, (v) => _request.copyWith(sleeveRoundMm: v)),
          _mmField('Front neck depth (0 = formula)', _request.frontNeckMm, (v) => _request.copyWith(frontNeckMm: v)),
          _mmField('Back neck depth (0 = formula)', _request.backNeckMm, (v) => _request.copyWith(backNeckMm: v)),
          _mmField('Armhole depth (0 = formula)', _request.armholeDepthMm, (v) => _request.copyWith(armholeDepthMm: v)),
          _mmField('Side slit (0 = formula)', _request.slitLengthMm, (v) => _request.copyWith(slitLengthMm: v)),
        ];
    }
  }

  Widget _mmField(
    String label,
    double millimetres,
    DraftRequest Function(double millimetres) update,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.sm),
      child: TextFormField(
        key: ValueKey('$label-${_request.garment}-$_inches'),
        initialValue: _display(millimetres).toStringAsFixed(1),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          suffixText: _inches ? 'in' : 'cm',
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: (raw) => _setMm(update, raw),
      ),
    );
  }

  Widget _intField(String label, int value, DraftRequest Function(int value) update) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.sm),
      child: TextFormField(
        key: ValueKey('$label-${_request.garment}'),
        initialValue: '$value',
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: (raw) {
          final parsed = int.tryParse(raw.trim());
          if (parsed != null) {
            setState(() => _request = update(parsed));
          }
        },
      ),
    );
  }

  String _garmentLabel(GarmentKind garment) {
    switch (garment) {
      case GarmentKind.sareeBlouse:
        return 'Saree blouse';
      case GarmentKind.lehenga:
        return 'Lehenga';
      case GarmentKind.petticoat:
        return 'Petticoat';
      case GarmentKind.kameez:
        return 'Kameez';
    }
  }
}
