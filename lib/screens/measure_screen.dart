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
  bool _busy = false;
  String? _error;
  String? _errorDetail;
  final _formKey = GlobalKey<FormState>();

  void _setGarment(GarmentKind garment) {
    setState(() {
      _request = widget.engine.sampleDraftRequest(garment);
      _error = null;
      _errorDetail = null;
    });
  }

  double _display(double millimetres) =>
      _inches ? millimetres / 25.4 : millimetres / 10.0;

  double _toMm(double entered) => _inches ? entered * 25.4 : entered * 10.0;

  void _setMm(DraftRequest Function(double millimetres) update, String raw) {
    // Invalid text is reported under the field by its validator, and Generate
    // refuses to run until it is fixed, so ignoring it here cannot go unseen.
    final parsed = double.tryParse(raw.trim());
    if (parsed == null || parsed < 0) {
      return;
    }
    setState(() => _request = update(_toMm(parsed)));
  }

  /// Largest value a body or length measurement may take, in millimetres (3 m).
  static const double _maxMm = 3000;

  /// A ghera (flare sweep) is the full circumference of the skirt hem, so it is
  /// far larger than a body measurement: the lehenga default is 3.6 m.
  static const double _maxGheraMm = 20000;

  String? _validateMm(
    String? raw, {
    required bool allowZero,
    double maxMm = _maxMm,
  }) {
    final text = raw?.trim() ?? '';
    if (text.isEmpty) {
      return 'Enter a number';
    }
    final parsed = double.tryParse(text);
    if (parsed == null) {
      return 'Numbers only, like 92 or 36.5';
    }
    if (parsed < 0) {
      return 'Cannot be negative';
    }
    if (parsed == 0 && !allowZero) {
      return 'Must be more than 0';
    }
    if (_toMm(parsed) > maxMm) {
      return 'Too large. Check the unit (${_inches ? 'inches' : 'cm'})';
    }
    return null;
  }

  String? _validateCount(String? raw) {
    final parsed = int.tryParse(raw?.trim() ?? '');
    if (parsed == null) {
      return 'Enter a whole number';
    }
    if (parsed < 1 || parsed > 99) {
      return 'Between 1 and 99';
    }
    return null;
  }

  Future<void> _generate() async {
    if (_busy) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      setState(() {
        _error = 'Fix the highlighted measurements, then generate again.';
        _errorDetail = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _errorDetail = null;
    });
    // Drafting runs synchronously in Rust, so give the busy state one frame to
    // paint before the UI thread is occupied.
    await Future<void>.delayed(const Duration(milliseconds: 32));
    try {
      final panels = widget.engine.generateGarment(_request);
      if (!mounted) {
        return;
      }
      setState(() => _busy = false);
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => StudioScreen(
            engine: widget.engine,
            panels: panels,
            title: _garmentLabel(_request.garment),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _error = 'Could not draft this pattern. Check the measurements and try again.';
        _errorDetail = error.toString();
      });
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
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Space.lg),
            child: Form(
              key: _formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    'Measure snug, over the clothes she will wear. Style fields '
                    'left at 0 use the drafting formula; you can adjust the '
                    'pattern on the canvas afterwards.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: Space.lg),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Wrap(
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
                      ),
                      const SizedBox(width: Space.md),
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: false, label: Text('cm')),
                          ButtonSegment(value: true, label: Text('inches')),
                        ],
                        selected: {_inches},
                        onSelectionChanged: (value) =>
                            setState(() => _inches = value.first),
                      ),
                    ],
                  ),
                  ..._sectionsFor(_request.garment, colors),
                  if (_error != null) ...[
                    const SizedBox(height: Space.lg),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: colors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (_errorDetail != null) ...[
                      const SizedBox(height: Space.xs),
                      SelectableText(
                        _errorDetail!,
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: Space.lg),
                  FilledButton.icon(
                    onPressed: _busy ? null : _generate,
                    icon: _busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.architecture),
                    label: Text(_busy ? 'Drafting...' : 'Generate pattern'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Fields grouped the way a tailor takes them: the body, then lengths or
  /// skirt, then optional style choices.
  List<Widget> _sectionsFor(GarmentKind garment, StudioColors colors) {
    final r = _request;
    switch (garment) {
      case GarmentKind.sareeBlouse:
        return [
          _section('Body', colors, [
            _mmField('Bust', r.bustMm, (v) => r.copyWith(bustMm: v)),
            _mmField('Waist', r.waistMm, (v) => r.copyWith(waistMm: v)),
            _mmField(
              'Shoulder',
              r.shoulderMm,
              (v) => r.copyWith(shoulderMm: v),
            ),
          ]),
          _section('Lengths', colors, [
            _mmField(
              'Blouse length',
              r.blouseLengthMm,
              (v) => r.copyWith(blouseLengthMm: v),
            ),
            _mmField(
              'Bust level',
              r.bustLevelMm,
              (v) => r.copyWith(bustLevelMm: v),
            ),
            _mmField(
              'Sleeve length',
              r.sleeveLengthMm,
              (v) => r.copyWith(sleeveLengthMm: v),
            ),
            _mmField(
              'Sleeve round',
              r.sleeveRoundMm,
              (v) => r.copyWith(sleeveRoundMm: v),
            ),
          ]),
          _section('Style (optional)', colors, [
            _mmField(
              'Front neck depth',
              r.frontNeckMm,
              (v) => r.copyWith(frontNeckMm: v),
              formula: true,
            ),
            _mmField(
              'Back neck depth',
              r.backNeckMm,
              (v) => r.copyWith(backNeckMm: v),
              formula: true,
            ),
            _mmField(
              'Armhole depth',
              r.armholeDepthMm,
              (v) => r.copyWith(armholeDepthMm: v),
              formula: true,
            ),
          ]),
        ];
      case GarmentKind.lehenga:
        return [
          _section('Body', colors, [
            _mmField('Waist', r.waistMm, (v) => r.copyWith(waistMm: v)),
            _mmField('Hip', r.hipMm, (v) => r.copyWith(hipMm: v)),
          ]),
          _section('Skirt', colors, [
            _mmField(
              'Lehenga length',
              r.skirtLengthMm,
              (v) => r.copyWith(skirtLengthMm: v),
            ),
            _mmField(
              'Ghera / flare',
              r.gheraMm,
              (v) => r.copyWith(gheraMm: v),
              maxMm: _maxGheraMm,
            ),
            _mmField(
              'Waist ease',
              r.waistEaseMm,
              (v) => r.copyWith(waistEaseMm: v),
              allowZero: true,
            ),
            _intField(
              'Kali count',
              r.kaliCount,
              (v) => r.copyWith(kaliCount: v),
            ),
          ]),
        ];
      case GarmentKind.petticoat:
        return [
          _section('Body', colors, [
            _mmField('Waist', r.waistMm, (v) => r.copyWith(waistMm: v)),
            _mmField('Hip', r.hipMm, (v) => r.copyWith(hipMm: v)),
          ]),
          _section('Skirt', colors, [
            _mmField(
              'Petticoat length',
              r.skirtLengthMm,
              (v) => r.copyWith(skirtLengthMm: v),
            ),
            _mmField(
              'Waist ease',
              r.waistEaseMm,
              (v) => r.copyWith(waistEaseMm: v),
              allowZero: true,
            ),
            _mmField(
              'Belt width',
              r.beltWidthMm,
              (v) => r.copyWith(beltWidthMm: v),
            ),
            _intField(
              'Panel count',
              r.panelCount,
              (v) => r.copyWith(panelCount: v),
            ),
          ]),
        ];
      case GarmentKind.kameez:
        return [
          _section('Body', colors, [
            _mmField('Bust', r.bustMm, (v) => r.copyWith(bustMm: v)),
            _mmField('Waist', r.waistMm, (v) => r.copyWith(waistMm: v)),
            _mmField('Hip', r.hipMm, (v) => r.copyWith(hipMm: v)),
            _mmField(
              'Across back',
              r.acrossBackMm,
              (v) => r.copyWith(acrossBackMm: v),
            ),
          ]),
          _section('Lengths', colors, [
            _mmField(
              'Kameez length',
              r.kameezLengthMm,
              (v) => r.copyWith(kameezLengthMm: v),
            ),
            _mmField(
              'Sleeve length',
              r.sleeveLengthMm,
              (v) => r.copyWith(sleeveLengthMm: v),
            ),
            _mmField(
              'Sleeve round',
              r.sleeveRoundMm,
              (v) => r.copyWith(sleeveRoundMm: v),
            ),
          ]),
          _section('Style (optional)', colors, [
            _mmField(
              'Front neck depth',
              r.frontNeckMm,
              (v) => r.copyWith(frontNeckMm: v),
              formula: true,
            ),
            _mmField(
              'Back neck depth',
              r.backNeckMm,
              (v) => r.copyWith(backNeckMm: v),
              formula: true,
            ),
            _mmField(
              'Armhole depth',
              r.armholeDepthMm,
              (v) => r.copyWith(armholeDepthMm: v),
              formula: true,
            ),
            _mmField(
              'Side slit',
              r.slitLengthMm,
              (v) => r.copyWith(slitLengthMm: v),
              formula: true,
            ),
          ]),
        ];
    }
  }

  Widget _section(String title, StudioColors colors, List<Widget> fields) {
    return Padding(
      padding: const EdgeInsets.only(top: Space.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: Space.sm),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoColumns = constraints.maxWidth >= 520;
              final width = twoColumns
                  ? (constraints.maxWidth - Space.md) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: Space.md,
                runSpacing: Space.md,
                children: [
                  for (final field in fields)
                    SizedBox(width: width, child: field),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _mmField(
    String label,
    double millimetres,
    DraftRequest Function(double millimetres) update, {
    bool formula = false,
    bool allowZero = false,
    double maxMm = _maxMm,
  }) {
    return TextFormField(
      key: ValueKey('$label-${_request.garment}-$_inches'),
      initialValue: _display(millimetres).toStringAsFixed(1),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        suffixText: _inches ? 'in' : 'cm',
        helperText: formula ? '0 uses the drafting formula' : null,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      validator: (raw) =>
          _validateMm(raw, allowZero: formula || allowZero, maxMm: maxMm),
      onChanged: (raw) => _setMm(update, raw),
    );
  }

  Widget _intField(
    String label,
    int value,
    DraftRequest Function(int value) update,
  ) {
    return TextFormField(
      key: ValueKey('$label-${_request.garment}'),
      initialValue: '$value',
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      validator: _validateCount,
      onChanged: (raw) {
        final parsed = int.tryParse(raw.trim());
        if (parsed != null && parsed >= 1 && parsed <= 99) {
          setState(() => _request = update(parsed));
        }
      },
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
