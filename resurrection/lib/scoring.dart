import 'dart:math';
import 'dart:ui';

class Piece {
  final double ax, ay, bx, by;
  final int segment;
  Piece(this.ax, this.ay, this.bx, this.by, this.segment);
}

class CheckPoint {
  final double x, y;
  final int segment;
  bool covered = false;
  CheckPoint(this.x, this.y, this.segment);
}

class ScoreResult {
  final double accuracy;
  final double completion;
  final List<double> segmentCompletion;
  ScoreResult(this.accuracy, this.completion, this.segmentCompletion);
}

class TraceScorer {
  final List<dynamic> lines;
  final double tolerance;
  final double checkGap;

  final List<Piece> pieces = [];
  final List<CheckPoint> checkPoints = [];
  final List<String> segmentNames = [];
  final List<double> segmentLengths = [];
  final double breakFactor;

  TraceScorer(this.lines, {this.tolerance = 0.02, this.checkGap = 0.01, this.breakFactor = 2.0}) {
    _build();
    _makeCheckPoints();
  }

  void _build() {
    for (final m in lines) {
      for (final seg in m['segments']) {
        final index = segmentNames.length;
        segmentNames.add(m['name'] as String);

        final pts = <List<double>>[
          for (final p in seg)
            [(p[0] as num).toDouble(), (p[1] as num).toDouble()]
        ];
        if (m['closed'] == true && pts.length > 2) {
          pts.add(pts.first);
        }

        double length = 0;
        for (int i = 0; i < pts.length - 1; i++) {
          final piece = Piece(
              pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], index);
          pieces.add(piece);
          length += sqrt(pow(piece.bx - piece.ax, 2) +
              pow(piece.by - piece.ay, 2));
        }
        segmentLengths.add(length);
      }
    }
  }

  bool isOnTarget(double x, double y) {
    for (final s in pieces) {
      if (distanceToPiece(x, y, s) <= tolerance) return true;
    }
    return false;
  }

  // drops a check point about every checkGap along every piece
  void _makeCheckPoints() {
    for (final s in pieces) {
      final dx = s.bx - s.ax;
      final dy = s.by - s.ay;
      final len = sqrt(dx * dx + dy * dy);
      final count = max(1, (len / checkGap).round());
      for (int i = 0; i <= count; i++) {
        final t = i / count;
        checkPoints.add(CheckPoint(s.ax + t * dx, s.ay + t * dy, s.segment));
      }
    }
  }

  static double distanceToPiece(double px, double py, Piece s) {
    final dx = s.bx - s.ax;
    final dy = s.by - s.ay;
    final lenSq = dx * dx + dy * dy;

    double t = 0;
    if (lenSq > 0) {
      t = ((px - s.ax) * dx + (py - s.ay) * dy) / lenSq;
      t = t.clamp(0.0, 1.0).toDouble();
    }

    final cx = s.ax + t * dx;
    final cy = s.ay + t * dy;
    return sqrt((px - cx) * (px - cx) + (py - cy) * (py - cy));
  }

  // strokes: every stroke is a list of points already in 0 to 1
  ScoreResult score(List<List<Offset>> strokes) {
    for (final c in checkPoints) {
      c.covered = false;
    }

    int total = 0;
    int onTarget = 0;
    final tolSq = tolerance * tolerance;

    for (final stroke in strokes) {
      bool started = false;
      bool broken = false;

      for (final p in stroke) {
        total++;

        double nearest = double.infinity;
        for (final s in pieces) {
          final d = distanceToPiece(p.dx, p.dy, s);
          if (d < nearest) nearest = d;
        }

        // once on the line, wandering far away breaks the stroke for good
        if (started && nearest > tolerance * breakFactor) broken = true;
        if (broken || nearest > tolerance) continue;

        started = true;
        onTarget++;

        for (final c in checkPoints) {
          if (c.covered) continue;
          final dx = c.x - p.dx;
          final dy = c.y - p.dy;
          if (dx * dx + dy * dy <= tolSq) c.covered = true;
        }
      }
    }

    final accuracy = total == 0 ? 0.0 : onTarget / total;

    // completion per segment
    final segCount = segmentNames.length;
    final segTotal = List<int>.filled(segCount, 0);
    final segCovered = List<int>.filled(segCount, 0);
    for (final c in checkPoints) {
      segTotal[c.segment]++;
      if (c.covered) segCovered[c.segment]++;
    }

    final segmentCompletion = List<double>.filled(segCount, 0);
    double weighted = 0;
    double totalLength = 0;
    for (int i = 0; i < segCount; i++) {
      segmentCompletion[i] =
          segTotal[i] == 0 ? 0 : segCovered[i] / segTotal[i];
      weighted += segmentCompletion[i] * segmentLengths[i];
      totalLength += segmentLengths[i];
    }
    final completion = totalLength == 0 ? 0.0 : weighted / totalLength;

    return ScoreResult(accuracy, completion, segmentCompletion);
  }
}