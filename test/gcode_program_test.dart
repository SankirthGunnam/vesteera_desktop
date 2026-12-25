import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/laser/gcode_program.dart';

// The shape of the generator's output (rust/src/gcode.rs).
const _job = '''
; Vesteera pattern G-code
G21 ; millimeters
G90 ; absolute positioning
M5 ; laser off
G0 X0 Y0 ; home

; Toolpath 1: Cut
M5 ; laser off
G0 X10.0000 Y10.0000 ; rapid to start
M3 S800 ; laser on at power 800
G1 F1200 ; set feed rate
G1 X70.0000 Y10.0000
G1 X70.0000 Y50.0000
G1 X10.0000 Y10.0000 ; close path
M5 ; laser off

M5 ; laser off
G0 X0 Y0 ; return to origin
M2 ; end program
''';

void main() {
  final program = GcodeProgram.parse(_job);

  test('only moves made with the laser on count as cutting', () {
    final cuts = program.moves.where((m) => m.laserOn).toList();
    expect(cuts, hasLength(3));
    expect(cuts.every((m) => m.power == 800 && m.feedMmMin == 1200), isTrue);
    // Rapids never fire the laser, even though M3 was set earlier in the job.
    final rapids = program.moves.where((m) => !m.laserOn).toList();
    expect(rapids, hasLength(3));
    expect(rapids.every((m) => m.power == 0), isTrue);
  });

  test('cut length is the sum of the cutting moves', () {
    // 60 + 40 + sqrt(60^2 + 40^2)
    expect(program.cutLengthMm, closeTo(60 + 40 + 72.111, 0.01));
  });

  test('time uses the feed for cuts and the rapid speed for travel', () {
    final cutSeconds = program.cutLengthMm / 1200 * 60;
    final travelSeconds = program.travelLengthMm / GcodeProgram.rapidMmMin * 60;
    expect(program.totalSeconds, closeTo(cutSeconds + travelSeconds, 1e-6));
  });

  test('the head position follows elapsed time and ends at the last move', () {
    expect(program.at(0).position.dx, closeTo(0, 1e-6));
    final end = program.at(program.totalSeconds + 5);
    expect(end.position.dx, closeTo(0, 1e-6));
    expect(end.position.dy, closeTo(0, 1e-6));
    expect(end.moveIndex, program.moves.length);
    expect(end.laserOn, isFalse);
  });

  test('comments, blank lines and unknown codes do not move the head', () {
    final p = GcodeProgram.parse('; nothing\n\nG4 P1\nM8\n');
    expect(p.moves, isEmpty);
    expect(p.lines, hasLength(4));
  });

  test('extent reports the farthest X and Y', () {
    expect(program.extent.width, 70);
    expect(program.extent.height, 50);
  });

  test('a sent line number maps back to the listing, skipping comments', () {
    // N1 is G21, the first command after the opening comment.
    expect(program.lines[program.listingLineForSent(1)], 'G21 ; millimeters');
    expect(
      program.lines[program.listingLineForSent(6)],
      'G0 X10.0000 Y10.0000 ; rapid to start',
    );
  });

  test('the live head stays on the move it is cutting', () {
    final cut = program.moves.firstWhere((move) => move.laserOn);
    final mid = Offset.lerp(cut.from, cut.to, 0.5)!;
    final line = program.lineNear(mid, lastSentLine: program.lines.length);
    expect(program.lines[line], contains('G1 X70.0000 Y10.0000'));
  });

  test(
    'a queued close path does not steal the line the head is still cutting',
    () {
      final page = GcodeProgram.parse('''
G0 X645.0750 Y595.0750
G1 X645.0750 Y154.9250
G1 X4.9250 Y154.9250
G1 X4.9250 Y595.0750
G1 X645.0750 Y595.0750
M5
''');
      final line = page.lineNear(
        const Offset(645.08, 405.47),
        lastSentLine: page.lines.length,
      );
      expect(page.lines[line], 'G1 X645.0750 Y154.9250');
    },
  );
}
