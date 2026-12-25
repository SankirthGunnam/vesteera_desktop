import 'dart:math' as math;
import 'dart:ui';

/// One straight move parsed from a G-code program.
class GcodeMove {
  const GcodeMove({
    required this.line,
    required this.from,
    required this.to,
    required this.laserOn,
    required this.feedMmMin,
    required this.power,
  });

  /// Zero-based index of the source line, for highlighting in the listing.
  final int line;
  final Offset from;
  final Offset to;

  /// False for rapids and for any move made with the laser off.
  final bool laserOn;
  final double feedMmMin;
  final int power;

  double get length => (to - from).distance;

  /// Seconds the machine needs for this move. Rapids use [rapidMmMin].
  double seconds(double rapidMmMin) {
    final feed = laserOn ? feedMmMin : rapidMmMin;
    return feed <= 0 ? 0 : length / feed * 60;
  }
}

/// A GRBL laser program reduced to what a preview needs: the moves in order.
///
/// Only the commands the Vesteera generator emits are understood (G0, G1, G21,
/// G90, M2, M3, M4, M5, F and S words). Anything else is kept in [lines] so the
/// listing stays faithful, but it does not move the preview.
class GcodeProgram {
  GcodeProgram._(this.lines, this.moves);

  factory GcodeProgram.parse(String source) {
    final lines = source.split('\n');
    if (lines.isNotEmpty && lines.last.isEmpty) {
      lines.removeLast();
    }

    final moves = <GcodeMove>[];
    var position = Offset.zero;
    var laserOn = false;
    var feed = 0.0;
    var power = 0;

    for (var index = 0; index < lines.length; index++) {
      final code = lines[index].split(';').first.trim().toUpperCase();
      if (code.isEmpty) {
        continue;
      }
      final words = code.split(RegExp(r'\s+'));
      String? command;
      double? x;
      double? y;
      for (final word in words) {
        final letter = word[0];
        final value = double.tryParse(word.substring(1));
        if (value == null) {
          continue;
        }
        switch (letter) {
          case 'G':
          case 'M':
            command = word;
          case 'X':
            x = value;
          case 'Y':
            y = value;
          case 'F':
            feed = value;
          case 'S':
            power = value.round();
        }
      }

      switch (command) {
        case 'M3':
        case 'M4':
          laserOn = true;
        case 'M5':
        case 'M2':
          laserOn = false;
        case 'G0':
        case 'G00':
        case 'G1':
        case 'G01':
          if (x != null || y != null) {
            final target = Offset(x ?? position.dx, y ?? position.dy);
            final cutting = (command == 'G1' || command == 'G01') && laserOn;
            moves.add(
              GcodeMove(
                line: index,
                from: position,
                to: target,
                laserOn: cutting,
                feedMmMin: feed,
                power: cutting ? power : 0,
              ),
            );
            position = target;
          }
      }
    }

    return GcodeProgram._(List.unmodifiable(lines), List.unmodifiable(moves));
  }

  final List<String> lines;
  final List<GcodeMove> moves;

  /// Machine rapid speed used for time estimates. GRBL's default `$110` is far
  /// higher; this is a conservative figure so the estimate is not optimistic.
  static const rapidMmMin = 3000.0;

  double get cutLengthMm =>
      moves.where((m) => m.laserOn).fold(0.0, (sum, m) => sum + m.length);

  double get travelLengthMm =>
      moves.where((m) => !m.laserOn).fold(0.0, (sum, m) => sum + m.length);

  double get totalSeconds =>
      moves.fold(0.0, (sum, m) => sum + m.seconds(rapidMmMin));

  /// Highest X and Y reached by any move, in millimetres.
  Size get extent {
    var maxX = 0.0;
    var maxY = 0.0;
    for (final move in moves) {
      maxX = math.max(maxX, math.max(move.from.dx, move.to.dx));
      maxY = math.max(maxY, math.max(move.from.dy, move.to.dy));
    }
    return Size(maxX, maxY);
  }

  /// Listing line for the [n]th command sent to GRBL, counting from 1.
  ///
  /// Comments and blank lines are not sent, so this skips them.
  int listingLineForSent(int n) {
    if (n <= 0) {
      return -1;
    }
    var seen = 0;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].split(';').first.trim().isEmpty) {
        continue;
      }
      seen++;
      if (seen == n) {
        return i;
      }
    }
    return -1;
  }

  /// The move the head is on at [head], among moves already sent.
  ///
  /// A later move is ignored until the head has reached the end of the current
  /// one, so a path that returns to the same corner does not jump ahead.
  int lineNear(Offset head, {required int lastSentLine}) {
    GcodeMove? onPath;
    GcodeMove? nearest;
    var nearestDistance = double.infinity;
    for (final move in moves) {
      if (move.line > lastSentLine) {
        break;
      }
      final distance = _distanceToSegment(head, move.from, move.to);
      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearest = move;
      }
      if (distance <= 2.0) {
        onPath = move;
        // Still travelling this segment. A later queued move is ignored even
        // when the path comes back to the same corner.
        if ((head - move.to).distance > 1.5) {
          return move.line;
        }
      }
    }
    return (onPath ?? nearest)?.line ?? -1;
  }

  static double _distanceToSegment(Offset point, Offset from, Offset to) {
    final span = to - from;
    final length2 = span.dx * span.dx + span.dy * span.dy;
    if (length2 <= 1e-9) {
      return (point - from).distance;
    }
    final t =
        (((point.dx - from.dx) * span.dx + (point.dy - from.dy) * span.dy) /
                length2)
            .clamp(0.0, 1.0);
    final closest = Offset(from.dx + span.dx * t, from.dy + span.dy * t);
    return (point - closest).distance;
  }

  /// Where the head is [elapsedSeconds] into the job, and which move it is on.
  ({Offset position, int moveIndex, bool laserOn}) at(double elapsedSeconds) {
    var remaining = elapsedSeconds;
    for (var i = 0; i < moves.length; i++) {
      final move = moves[i];
      final duration = move.seconds(rapidMmMin);
      if (remaining <= duration && duration > 0) {
        final t = remaining / duration;
        return (
          position: Offset.lerp(move.from, move.to, t)!,
          moveIndex: i,
          laserOn: move.laserOn,
        );
      }
      remaining -= duration;
    }
    final end = moves.isEmpty ? Offset.zero : moves.last.to;
    return (position: end, moveIndex: moves.length, laserOn: false);
  }
}
