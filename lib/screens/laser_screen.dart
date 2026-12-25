import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/domain/resolved_panel.dart';
import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/laser/gcode_program.dart';
import 'package:vesteera_desktop/laser/grbl_machine.dart';
import 'package:vesteera_desktop/services/export_service.dart';
import 'package:vesteera_desktop/src/rust/gcode.dart';
import 'package:vesteera_desktop/state/draft_controller.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';
import 'package:vesteera_desktop/widgets/bed_size_dialog.dart';
import 'package:vesteera_desktop/widgets/laser_machine_panel.dart';

/// Previews a page of the laser job before anything is cut.
///
/// The drawing has more on it than the laser should touch: the stitch line,
/// the labels, the grain line. This page shows what is in the cut file and what
/// is only on screen, so the tailor can check before the first cut.
///
/// The page previews the job, then sends it to a GRBL laser over USB or
/// Bluetooth. Scanning lists the devices; Connect waits for the tailor.
class LaserScreen extends StatefulWidget {
  const LaserScreen({super.key, required this.controller, this.machine});

  final DraftController controller;
  final GrblMachine? machine;

  @override
  State<LaserScreen> createState() => _LaserScreenState();
}

class _LaserScreenState extends State<LaserScreen>
    with SingleTickerProviderStateMixin {
  static const _speeds = [1.0, 10.0, 60.0];
  static const _lineHeight = 20.0;

  late final Ticker _ticker;
  final _listing = ScrollController();

  int _page = 0;
  GcodeProgram? _program;
  String _gcode = '';
  ToolpathPlan? _plan;
  List<ResolvedPanel> _pieces = const [];
  bool _showLeftOut = true;

  double _elapsed = 0;
  double _speed = 10;
  bool _running = false;
  Duration _last = Duration.zero;
  int _shownLine = -1;
  late final GrblMachine _machine = widget.machine ?? GrblMachine();
  late final bool _ownsMachine = widget.machine == null;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    widget.controller.addListener(_onChanged);
    _machine.addListener(_onMachine);
    _load();
    _syncTableSize();
    unawaited(_machine.scan());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    _machine.removeListener(_onMachine);
    _ticker.dispose();
    _listing.dispose();
    if (_ownsMachine) {
      _machine.dispose();
    }
    super.dispose();
  }

  Future<void> _cut() async {
    final plan = _plan;
    if (plan == null || !plan.fitsOnBed || _gcode.isEmpty) {
      return;
    }
    await _machine.runJob(_gcode);
  }

  Future<void> _frame() async {
    final paths = _plan?.toolpaths ?? const <Toolpath>[];
    if (paths.isEmpty) {
      return;
    }
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = -double.infinity;
    var maxY = -double.infinity;
    for (final path in paths) {
      for (final point in path.points) {
        minX = math.min(minX, point.x);
        minY = math.min(minY, point.y);
        maxX = math.max(maxX, point.x);
        maxY = math.max(maxY, point.y);
      }
    }
    await _machine.frameJob(minX: minX, minY: minY, maxX: maxX, maxY: maxY);
  }

  /// The table size or the job options changed, so plan the page again.
  void _onChanged() {
    setState(_load);
    _syncTableSize();
  }

  /// The default size is not sent, so a board calibrated by hand is left alone.
  void _syncTableSize() {
    final settings = widget.controller.settings;
    if (!settings.isDefault) {
      final bed = settings.machine;
      unawaited(_machine.setTableSize(bed.bedWidthMm, bed.bedHeightMm));
    }
  }

  void _onMachine() {
    if (!mounted) {
      return;
    }
    setState(() {});
    if (_machine.sending) {
      _followListing();
    }
  }

  void _load() {
    _stop();
    _elapsed = 0;
    _shownLine = -1;
    final controller = widget.controller;
    _page = _page.clamp(0, controller.pageCount - 1);
    _plan = controller.planPage(_page);
    _gcode = controller.buildPageGcode(_page);
    _program = GcodeProgram.parse(_gcode);
    _pieces = controller.piecesOnPage(_page).toList(growable: false);
  }

  void _goToPage(int page) {
    setState(() {
      _page = page;
      _load();
    });
  }

  void _onTick(Duration now) {
    final program = _program;
    if (program == null) {
      return;
    }
    final dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    setState(() {
      _elapsed = math.min(_elapsed + dt * _speed, program.totalSeconds);
      if (_elapsed >= program.totalSeconds) {
        _stop();
      }
    });
    _followListing();
  }

  void _play() {
    final program = _program;
    if (program == null || program.moves.isEmpty) {
      return;
    }
    if (_elapsed >= program.totalSeconds) {
      _elapsed = 0;
    }
    // A ticker's clock restarts at zero each time it starts, so zero is the
    // right baseline for the first frame.
    _last = Duration.zero;
    _running = true;
    _ticker.start();
    setState(() {});
  }

  void _stop() {
    _running = false;
    if (_ticker.isActive) {
      _ticker.stop();
    }
  }

  void _reset() {
    setState(() {
      _stop();
      _elapsed = 0;
    });
    _followListing();
  }

  void _scrub(double seconds) {
    setState(() => _elapsed = seconds);
    _followListing();
  }

  void _followListing() {
    final program = _program;
    if (program == null || program.moves.isEmpty || !_listing.hasClients) {
      return;
    }
    final line = _activeListingLine(program);
    if (line == _shownLine) {
      return;
    }
    _shownLine = line;
    final viewport = _listing.position.viewportDimension;
    final target = (line * _lineHeight - viewport / 2).clamp(
      0.0,
      _listing.position.maxScrollExtent,
    );
    _listing.jumpTo(target);
  }

  int _activeListingLine(GcodeProgram program) {
    if (_machine.sending) {
      // GRBL reports the line the head is running. The sender is usually
      // several commands ahead, because `ok` means queued, not finished.
      final reported = program.listingLineForSent(_machine.executingLine);
      if (reported >= 0) {
        return reported;
      }
      final lastSent = program.listingLineForSent(_machine.sentLines);
      final near = program.lineNear(
        Offset(_machine.machineX, _machine.machineY),
        lastSentLine: lastSent < 0 ? program.lines.length : lastSent,
      );
      if (near >= 0) {
        return near;
      }
    }
    if (program.moves.isEmpty) {
      return -1;
    }
    final state = program.at(_elapsed);
    return program
        .moves[math.min(state.moveIndex, program.moves.length - 1)]
        .line;
  }

  Future<void> _save() async {
    final controller = widget.controller;
    final messenger = ScaffoldMessenger.of(context);
    final pages = controller.pageCount;
    final page = _page;
    try {
      final file = await ExportService.save(
        suggestedName: 'vesteera-page-${page + 1}-of-$pages.nc',
        contents: _gcode,
        typeLabel: 'G-code',
        extensions: const ['nc', 'gcode'],
      );
      if (file == null) {
        return;
      }
      final hasNext = page + 1 < pages;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            hasNext
                ? 'Saved page ${page + 1} of $pages. Cut it, then feed page ${page + 2}.'
                : 'Saved page ${page + 1} of $pages: ${file.path}',
          ),
          action: hasNext
              ? SnackBarAction(
                  label: 'Show page ${page + 2}',
                  onPressed: () => _goToPage(page + 1),
                )
              : null,
        ),
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('G-code export failed: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    final controller = widget.controller;
    final plan = _plan;
    final program = _program;
    final fits = plan?.fitsOnBed ?? false;
    final pages = controller.pageCount;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        leading: IconButton(
          tooltip: 'Back to studio',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text(
          'Laser job',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        actions: [
          Tooltip(
            message: fits ? 'Save page ${_page + 1} as a G-code file' : 'Something on this page does not fit the table, so there is nothing safe to save',
            child: FilledButton.icon(
              onPressed: fits && _gcode.isNotEmpty ? _save : null,
              icon: const Icon(Icons.save_alt, size: 18),
              label: Text(
                pages > 1 ? 'Save page ${_page + 1} G-code' : 'Save G-code',
              ),
            ),
          ),
          const SizedBox(width: Space.md),
        ],
      ),
      body: !controller.hasPanels || program == null
          ? Center(
              child: Text(
                'Draft a garment first. The laser job is made from its pieces.',
                style: TextStyle(color: colors.textSecondary),
              ),
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 320,
                  child: _SideColumn(
                    controller: controller,
                    plan: plan,
                    program: program,
                    pieces: _pieces,
                    page: _page,
                    showLeftOut: _showLeftOut,
                    onShowLeftOut: (value) =>
                        setState(() => _showLeftOut = value),
                    colors: colors,
                    machine: _machine,
                    canCut: fits && _gcode.isNotEmpty,
                    onCut: _cut,
                    onFrame: _frame,
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: _buildBed(colors, program, plan)),
                const VerticalDivider(width: 1),
                SizedBox(width: 340, child: _buildListing(colors, program)),
              ],
            ),
    );
  }

  Widget _buildPageTabs(StudioColors colors) {
    final controller = widget.controller;
    final pages = controller.pageCount;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: Space.md,
        vertical: Space.sm,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          if (pages > 1)
            SegmentedButton<int>(
              selectedIcon: Icon(Icons.check, size: 16, color: colors.accent),
              segments: [
                for (var i = 0; i < pages; i++)
                  ButtonSegment(value: i, label: Text('Page ${i + 1}')),
              ],
              selected: {_page},
              onSelectionChanged: (value) => _goToPage(value.first),
            )
          else
            const Text(
              'Page 1 of 1',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          const SizedBox(width: Space.md),
          Expanded(
            child: Text(
              pages > 1
                  ? '${_pieces.length} pieces on this page. Cut page ${_page + 1}, then feed '
                        '${_page + 1 < pages ? 'page ${_page + 2}' : 'nothing more: this is the last page'}.'
                  : '${_pieces.length} pieces on one page.',
              style: TextStyle(color: colors.textSecondary, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBed(
    StudioColors colors,
    GcodeProgram program,
    ToolpathPlan? plan,
  ) {
    final state = program.at(_elapsed);
    final total = program.totalSeconds;
    final hasMoves = program.moves.isNotEmpty;
    final controller = widget.controller;
    final live = _machine.connected;
    final head = live
        ? Offset(_machine.machineX, _machine.machineY)
        : state.position;

    return Column(
      children: [
        _buildPageTabs(colors),
        if (plan != null && !plan.fitsOnBed)
          _Banner(
            colors: colors,
            title: 'Does not fit the table',
            body:
                '${plan.issues.join('. ')}. The preview shows where the job would '
                'go, but it cannot be saved or run.',
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(Space.lg),
            child: hasMoves
                ? ClipRect(
                    child: CustomPaint(
                      painter: _BedPainter(
                        program: program,
                        toolpaths: plan?.toolpaths ?? const [],
                        leftOut: _showLeftOut
                            ? _LeftOut.from(_pieces, controller)
                            : null,
                        machine: controller.machine,
                        colors: colors,
                        head: head,
                        moveIndex: state.moveIndex,
                        started: _elapsed > 0 || _machine.sending,
                        laserOn: live
                            ? _machine.sending && state.laserOn
                            : state.laserOn && _running,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  )
                : Center(
                    child: Text(
                      'Nothing on this page would be cut.',
                      style: TextStyle(color: colors.textSecondary),
                    ),
                  ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.md,
            vertical: Space.sm,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(top: BorderSide(color: colors.border)),
          ),
          child: Row(
            children: [
              IconButton.filled(
                tooltip: _running ? 'Pause' : 'Run simulation',
                style: IconButton.styleFrom(
                  backgroundColor: VesteeraPalette.primary,
                  foregroundColor: Colors.white,
                ),
                onPressed: hasMoves
                    ? (_running ? () => setState(_stop) : _play)
                    : null,
                icon: Icon(_running ? Icons.pause : Icons.play_arrow),
              ),
              IconButton(
                tooltip: 'Back to start',
                onPressed: hasMoves ? _reset : null,
                icon: const Icon(Icons.skip_previous),
              ),
              const SizedBox(width: Space.sm),
              Text(
                _clock(_elapsed),
                style: StudioText.num(13, color: colors.textPrimary),
              ),
              Expanded(
                child: Slider(
                  value: total <= 0 ? 0 : _elapsed.clamp(0.0, total),
                  max: total <= 0 ? 1 : total,
                  onChanged: hasMoves ? _scrub : null,
                ),
              ),
              Text(
                _clock(total),
                style: StudioText.num(13, color: colors.textTertiary),
              ),
              const SizedBox(width: Space.md),
              SegmentedButton<double>(
                selectedIcon: Icon(Icons.check, size: 16, color: colors.accent),
                segments: [
                  for (final speed in _speeds)
                    ButtonSegment(
                      value: speed,
                      label: Text('${speed.round()}×'),
                    ),
                ],
                selected: {_speed},
                onSelectionChanged: (value) =>
                    setState(() => _speed = value.first),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildListing(StudioColors colors, GcodeProgram program) {
    final activeLine = _activeListingLine(program);

    return Container(
      color: colors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.md,
              Space.md,
              Space.md,
              Space.sm,
            ),
            child: Row(
              children: [
                const Text(
                  'G-code',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(width: Space.sm),
                Text(
                  '${program.lines.length} lines',
                  style: TextStyle(color: colors.textTertiary, fontSize: 12),
                ),
              ],
            ),
          ),
          Divider(color: colors.border),
          Expanded(
            child: ListView.builder(
              controller: _listing,
              itemExtent: _lineHeight,
              itemCount: program.lines.length,
              itemBuilder: (context, index) {
                final active = index == activeLine;
                return Container(
                  color: active ? colors.raised : null,
                  padding: const EdgeInsets.symmetric(horizontal: Space.md),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 36,
                        child: Text(
                          '${index + 1}',
                          style: StudioText.num(
                            11.5,
                            color: colors.textTertiary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          program.lines[index],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: StudioText.num(
                            12,
                            weight: active ? FontWeight.w500 : FontWeight.w400,
                            color: active
                                ? colors.textPrimary
                                : colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

String _clock(double seconds) {
  final whole = seconds.floor();
  final m = whole ~/ 60;
  final s = whole % 60;
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.colors,
    required this.title,
    required this.body,
  });

  final StudioColors colors;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Space.md),
      decoration: BoxDecoration(
        color: colors.error.withValues(alpha: 0.10),
        border: Border(
          bottom: BorderSide(color: colors.error.withValues(alpha: 0.5)),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, size: 18, color: colors.error),
          const SizedBox(width: Space.sm),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$title. ',
                    style: TextStyle(
                      color: colors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  TextSpan(
                    text: body,
                    style: TextStyle(color: colors.textSecondary),
                  ),
                ],
              ),
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

/// Colours that tell the kinds of line in the preview apart.
class _Ink {
  const _Ink(this.colors);

  final StudioColors colors;

  Color get cut => colors.primaryInk;
  Color get score => const Color(0xFFD7DEE8);
  Color get punch => Colors.white;
  Color get leftOut => colors.textTertiary;
}

class _SideColumn extends StatelessWidget {
  const _SideColumn({
    required this.controller,
    required this.plan,
    required this.program,
    required this.pieces,
    required this.page,
    required this.showLeftOut,
    required this.onShowLeftOut,
    required this.colors,
    required this.machine,
    required this.canCut,
    required this.onCut,
    required this.onFrame,
  });

  final DraftController controller;
  final ToolpathPlan? plan;
  final GcodeProgram program;
  final List<ResolvedPanel> pieces;
  final int page;
  final bool showLeftOut;
  final ValueChanged<bool> onShowLeftOut;
  final StudioColors colors;
  final GrblMachine machine;
  final bool canCut;
  final VoidCallback onCut;
  final VoidCallback onFrame;

  static double _length(Iterable<Toolpath> paths) {
    var total = 0.0;
    for (final path in paths) {
      for (var i = 0; i + 1 < path.points.length; i++) {
        final a = path.points[i];
        final b = path.points[i + 1];
        total += math.sqrt(math.pow(b.x - a.x, 2) + math.pow(b.y - a.y, 2));
      }
      if (path.closed && path.points.length > 1) {
        final a = path.points.last;
        final b = path.points.first;
        total += math.sqrt(math.pow(b.x - a.x, 2) + math.pow(b.y - a.y, 2));
      }
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final bed = controller.machine;
    const material = defaultMaterial;
    final options = controller.jobOptions;
    final ink = _Ink(colors);
    final paths = plan?.toolpaths ?? const <Toolpath>[];
    final cuts = paths.where((p) => p.intent == ToolpathIntent.cut).toList();
    final scores = paths
        .where((p) => p.intent == ToolpathIntent.score)
        .toList();
    final holes = paths.where((p) => p.intent == ToolpathIntent.hole).toList();

    final hasGrain = pieces.any(
      (p) => p.panel.grainline != null || p.panel.foldLine != null,
    );
    final hasNotches = pieces.any((p) => p.panel.notches.isNotEmpty);

    return ListView(
      padding: const EdgeInsets.all(Space.md),
      children: [
        LaserMachinePanel(
          machine: machine,
          canCut: canCut,
          onCut: onCut,
          onFrame: onFrame,
        ),
        const SizedBox(height: Space.lg),
        _Section('In the cut file', colors, [
          _LegendRow(
            swatch: _Line(ink.cut, thick: true),
            title: 'Cut outline',
            detail:
                '${cuts.length} ${cuts.length == 1 ? 'piece' : 'pieces'}, '
                '${_length(cuts).toStringAsFixed(0)} mm. This is the seam-allowance '
                'edge: the whole piece, allowance included, is cut out along it.',
            colors: colors,
          ),
          _OptionRow(
            value: options.scoreMarks,
            enabled: hasGrain,
            onChanged: (value) => controller.jobOptions = JobOptions(
              scoreMarks: value,
              punchNotches: options.punchNotches,
            ),
            swatch: _Line(ink.score, dashed: true),
            title: 'Score grain and fold lines',
            detail: options.scoreMarks
                ? '${scores.length} marks, ${_length(scores).toStringAsFixed(0)} mm, lightly scored, not cut through.'
                : 'Off. These stay on screen only.',
            colors: colors,
          ),
          _OptionRow(
            value: options.punchNotches,
            enabled: hasNotches,
            onChanged: (value) => controller.jobOptions = JobOptions(
              scoreMarks: options.scoreMarks,
              punchNotches: value,
            ),
            swatch: _Dot(ink.punch),
            title: 'Punch notches',
            detail: options.punchNotches
                ? '${holes.length} small holes.'
                : 'Off. Notches stay on screen only.',
            colors: colors,
          ),
        ]),
        _Section('Not cut: on screen only', colors, [
          _LegendRow(
            swatch: _Line(ink.leftOut, dashed: true),
            title: 'Stitch line',
            detail: 'The seam line you sew along. It is inside the cut edge and is never lasered.',
            colors: colors,
          ),
          _LegendRow(
            swatch: Text(
              'Ab',
              style: TextStyle(
                color: ink.leftOut,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            title: 'Labels',
            detail: 'Piece names and "3 of 12". Not engraved.',
            colors: colors,
          ),
          if (!options.scoreMarks && hasGrain)
            _LegendRow(
              swatch: _Line(ink.leftOut, dashed: true),
              title: 'Grain and fold lines',
              detail: 'Left out because scoring is off.',
              colors: colors,
            ),
          if (!options.punchNotches && hasNotches)
            _LegendRow(
              swatch: _Dot(ink.leftOut),
              title: 'Notch marks',
              detail: 'Left out because punching is off.',
              colors: colors,
            ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Show these faintly in the preview',
              style: TextStyle(fontSize: 13),
            ),
            value: showLeftOut,
            onChanged: onShowLeftOut,
          ),
        ]),
        _Section('Cutting table', colors, [
          _Row('Status', 'Ready to cut', colors),
          _Row(
            'Table',
            '${bed.bedWidthMm.round()} × ${bed.bedHeightMm.round()} mm',
            colors,
          ),
          _Row('Origin', bed.originCorner.replaceAll('_', ' '), colors),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => showBedSizeDialog(context, controller.settings),
              child: const Text('Change table size'),
            ),
          ),
        ]),
        _Section('Material', colors, [
          _Row(
            'Cut',
            '${material.feedCutMmMin.round()} mm/min · S${material.powerCut}',
            colors,
          ),
          _Row(
            'Score',
            '${material.feedScoreMmMin.round()} mm/min · S${material.powerScore}',
            colors,
          ),
          _Row('Kerf', '${material.kerfMm} mm', colors),
        ]),
        _Section('This page', colors, [
          _Row('Pieces', '${pieces.length}', colors),
          _Row(
            'Cut length',
            '${program.cutLengthMm.toStringAsFixed(0)} mm',
            colors,
          ),
          _Row(
            'Travel',
            '${program.travelLengthMm.toStringAsFixed(0)} mm',
            colors,
          ),
          _Row('Est. time', _clock(program.totalSeconds), colors),
        ]),
        Text(
          'This is a dry run of the saved file. Nothing here is sent to a laser. '
          'Open the saved G-code in your machine software to cut.',
          style: TextStyle(
            color: colors.textTertiary,
            fontSize: 12,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.colors, this.rows);

  final String title;
  final StudioColors colors;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: Space.sm),
          ...rows,
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, this.colors);

  final String label;
  final String value;
  final StudioColors colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(color: colors.textSecondary, fontSize: 13),
          ),
          const SizedBox(width: Space.sm),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: StudioText.num(12.5, color: colors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.swatch,
    required this.title,
    required this.detail,
    required this.colors,
  });

  final Widget swatch;
  final String title;
  final String detail;
  final StudioColors colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 36, height: 18, child: Center(child: swatch)),
          const SizedBox(width: Space.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 13, color: colors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.value,
    required this.enabled,
    required this.onChanged,
    required this.swatch,
    required this.title,
    required this.detail,
    required this.colors,
  });

  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;
  final Widget swatch;
  final String title;
  final String detail;
  final StudioColors colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 36,
            height: 24,
            child: Checkbox(
              value: value && enabled,
              onChanged: enabled ? (v) => onChanged(v ?? false) : null,
              visualDensity: VisualDensity.compact,
            ),
          ),
          const SizedBox(width: Space.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 28,
                      height: 14,
                      child: Center(child: swatch),
                    ),
                    const SizedBox(width: Space.xs),
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 13,
                          color: enabled
                              ? colors.textPrimary
                              : colors.textTertiary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  enabled ? detail : 'Nothing of this kind on this page.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.color, {this.dashed = false, this.thick = false});

  final Color color;
  final bool dashed;
  final bool thick;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(28, 4),
      painter: _LineSwatch(color, dashed, thick ? 2.5 : 1.5),
    );
  }
}

class _LineSwatch extends CustomPainter {
  _LineSwatch(this.color, this.dashed, this.width);

  final Color color;
  final bool dashed;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    if (!dashed) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      return;
    }
    for (var x = 0.0; x < size.width; x += 7) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + 4, size.width), y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_LineSwatch old) =>
      old.color != color || old.dashed != dashed || old.width != width;
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 8,
    height: 8,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: color, width: 1.5),
    ),
  );
}

/// Everything drawn on the page that the laser will not touch.
class _LeftOut {
  const _LeftOut({
    required this.stitch,
    required this.lines,
    required this.notches,
    required this.labels,
  });

  /// Closed stitch lines, in table coordinates (Y down).
  final List<List<Offset>> stitch;

  /// Grain and fold lines. Drawn as left out only when scoring is off.
  final List<List<Offset>> lines;
  final List<Offset> notches;
  final List<(String, Offset)> labels;

  static _LeftOut from(List<ResolvedPanel> pieces, DraftController controller) {
    Offset at(p) => Offset(p.x, p.y);
    final options = controller.jobOptions;
    return _LeftOut(
      stitch: [
        for (final piece in pieces)
          [for (final p in piece.panel.stitchLine) at(p)],
      ],
      lines: options.scoreMarks
          ? const []
          : [
              for (final piece in pieces) ...[
                if (piece.panel.grainline != null)
                  [
                    at(piece.panel.grainline!.start),
                    at(piece.panel.grainline!.end),
                  ],
                if (piece.panel.foldLine != null)
                  [for (final p in piece.panel.foldLine!) at(p)],
              ],
            ],
      notches: options.punchNotches
          ? const []
          : [
              for (final piece in pieces)
                for (final p in piece.notchPoints) at(p),
            ],
      labels: [
        for (final piece in pieces)
          if (piece.label.isNotEmpty)
            (
              piece.label,
              Offset(
                (piece.piece?.bounds.xMin ?? 0) / 2 +
                    (piece.piece?.bounds.xMax ?? 0) / 2,
                (piece.piece?.bounds.yMin ?? 0) / 2 +
                    (piece.piece?.bounds.yMax ?? 0) / 2,
              ),
            ),
      ],
    );
  }
}

/// Draws the table, what will be cut, and (faintly) what will not.
class _BedPainter extends CustomPainter {
  _BedPainter({
    required this.program,
    required this.toolpaths,
    required this.leftOut,
    required this.machine,
    required this.colors,
    required this.head,
    required this.moveIndex,
    required this.started,
    required this.laserOn,
  });

  final GcodeProgram program;
  final List<Toolpath> toolpaths;
  final _LeftOut? leftOut;
  final MachineProfile machine;
  final StudioColors colors;
  final Offset head;
  final int moveIndex;

  /// Once the run has begun the finished part is bright and the rest dims.
  final bool started;
  final bool laserOn;

  @override
  void paint(Canvas canvas, Size size) {
    final bedW = machine.bedWidthMm;
    final bedH = machine.bedHeightMm;
    final extent = program.extent;
    // Show the whole table, or the whole job when it overhangs the table.
    final viewW = math.max(bedW, extent.width) + 20;
    final viewH = math.max(bedH, extent.height) + 20;
    final scale = math.min(size.width / viewW, size.height / viewH);
    final origin = Offset(
      (size.width - viewW * scale) / 2 + 10 * scale,
      (size.height - viewH * scale) / 2 + 10 * scale,
    );
    // G-code Y grows upward from the bottom-left corner.
    Offset px(Offset mm) =>
        Offset(origin.dx + mm.dx * scale, origin.dy + (bedH - mm.dy) * scale);
    // Drawing coordinates have Y down; flip into G-code coordinates first.
    Offset fromDrawing(Offset mm) => Offset(mm.dx, bedH - mm.dy);

    final ink = _Ink(colors);

    final bed = Rect.fromPoints(px(Offset.zero), px(Offset(bedW, bedH)));
    canvas.drawRect(bed, Paint()..color = colors.surface);

    final minor = Paint()
      ..color = colors.border
      ..strokeWidth = 0.5;
    for (var x = 0.0; x <= bedW; x += 10) {
      canvas.drawLine(px(Offset(x, 0)), px(Offset(x, bedH)), minor);
    }
    for (var y = 0.0; y <= bedH; y += 10) {
      canvas.drawLine(px(Offset(0, y)), px(Offset(bedW, y)), minor);
    }
    canvas.drawRect(
      bed,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = colors.controlBorder,
    );
    canvas.drawCircle(px(Offset.zero), 4, Paint()..color = colors.textTertiary);

    // What the laser will not touch, drawn first and faintly.
    final out = leftOut;
    if (out != null) {
      final ghost = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = ink.leftOut.withValues(alpha: 0.75);
      for (final ring in out.stitch) {
        _dashed(
          canvas,
          [for (final p in ring) px(fromDrawing(p))],
          ghost,
          closed: true,
        );
      }
      for (final line in out.lines) {
        _dashed(canvas, [for (final p in line) px(fromDrawing(p))], ghost);
      }
      final dot = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = ink.leftOut.withValues(alpha: 0.75);
      for (final p in out.notches) {
        canvas.drawCircle(px(fromDrawing(p)), 3, dot);
      }
      for (final (text, centre) in out.labels) {
        final painter = TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              fontSize: 10,
              height: 1.3,
              color: ink.leftOut.withValues(alpha: 0.8),
            ),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: 120);
        final at = px(fromDrawing(centre));
        painter.paint(
          canvas,
          at - Offset(painter.width / 2, painter.height / 2),
        );
      }
    }

    // What the laser will do. Before a run it is all bright; during a run the
    // finished part is bright and the rest dims.
    for (final path in toolpaths) {
      final points = [for (final p in path.points) px(Offset(p.x, p.y))];
      final color = switch (path.intent) {
        ToolpathIntent.cut => ink.cut,
        ToolpathIntent.score || ToolpathIntent.etch => ink.score,
        ToolpathIntent.hole => ink.punch,
      };
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = path.intent == ToolpathIntent.cut ? 2 : 1.5
        ..color = started ? color.withValues(alpha: 0.28) : color;
      if (path.intent == ToolpathIntent.score ||
          path.intent == ToolpathIntent.etch) {
        _dashed(canvas, points, paint, closed: path.closed);
      } else {
        _solid(canvas, points, paint, closed: path.closed);
      }
    }

    if (started) {
      final rapid = Paint()
        ..color = colors.rulerTick.withValues(alpha: 0.5)
        ..strokeWidth = 1;
      final cutDone = Paint()
        ..color = ink.cut
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      final markDone = Paint()
        ..color = ink.score
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round;
      final cutPower = defaultMaterial.powerCut;
      for (var i = 0; i < program.moves.length && i <= moveIndex; i++) {
        final move = program.moves[i];
        if (!move.laserOn) {
          canvas.drawLine(px(move.from), px(move.to), rapid);
        } else if (i < moveIndex) {
          canvas.drawLine(
            px(move.from),
            px(move.to),
            move.power >= cutPower ? cutDone : markDone,
          );
        }
      }
    }

    // The head: a ring, filled while the beam is on.
    final h = px(head);
    canvas.drawCircle(
      h,
      7,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = colors.textPrimary,
    );
    if (laserOn) {
      canvas.drawCircle(h, 3.5, Paint()..color = colors.error);
    }
    final cross = Paint()
      ..color = colors.textPrimary
      ..strokeWidth = 1;
    canvas.drawLine(h + const Offset(-11, 0), h + const Offset(11, 0), cross);
    canvas.drawLine(h + const Offset(0, -11), h + const Offset(0, 11), cross);
  }

  void _solid(
    Canvas canvas,
    List<Offset> points,
    Paint paint, {
    bool closed = false,
  }) {
    if (points.length < 2) {
      return;
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    if (closed) {
      path.close();
    }
    canvas.drawPath(path, paint);
  }

  void _dashed(
    Canvas canvas,
    List<Offset> points,
    Paint paint, {
    bool closed = false,
  }) {
    if (points.length < 2) {
      return;
    }
    final ring = closed ? [...points, points.first] : points;
    const dash = 5.0;
    const gap = 4.0;
    for (var i = 0; i + 1 < ring.length; i++) {
      final from = ring[i];
      final to = ring[i + 1];
      final length = (to - from).distance;
      if (length < 0.01) {
        continue;
      }
      final direction = (to - from) / length;
      for (var d = 0.0; d < length; d += dash + gap) {
        canvas.drawLine(
          from + direction * d,
          from + direction * math.min(d + dash, length),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BedPainter old) =>
      old.head != head ||
      old.moveIndex != moveIndex ||
      old.laserOn != laserOn ||
      old.started != started ||
      old.program != program ||
      old.toolpaths != toolpaths ||
      old.leftOut != leftOut ||
      old.machine != machine;
}
