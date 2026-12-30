import 'dart:math';
import 'dart:ui';

/// Moves and resizes a freehand copy so it sits over the study before scoring.
/// Position and size mistakes are forgiven, shape mistakes are not.
class Alignment2D {
  final double scale, dx, dy;
  const Alignment2D(this.scale, this.dx, this.dy);

  Offset apply(Offset p) => Offset(p.dx * scale + dx, p.dy * scale + dy);
}

const _minScale = 0.6;
const _maxScale = 1.7;

Alignment2D findAlignment(
    List<Offset> drawn, List<Offset> target, double tolerance) {
  const none = Alignment2D(1, 0, 0);
  if (drawn.length < 10 || target.isEmpty) return none;

  // a few hundred points are enough and keep it fast
  final step = max(1, drawn.length ~/ 400);
  final pts = [for (int i = 0; i < drawn.length; i += step) drawn[i]];

  // try from where it was drawn, and from a size-matched centred start
  var best = none;
  var bestFit = _fit(none, pts, target, tolerance);
  for (final start in [none, _boxStart(pts, target)]) {
    var a = start;
    for (int i = 0; i < 12; i++) {
      a = _improve(a, pts, target);
    }
    final fit = _fit(a, pts, target, tolerance);
    if (fit > bestFit) {
      best = a;
      bestFit = fit;
    }
  }
  return best;
}

Rect _box(List<Offset> pts) {
  var r = Rect.fromPoints(pts.first, pts.first);
  for (final p in pts) {
    r = r.expandToInclude(Rect.fromPoints(p, p));
  }
  return r;
}

Alignment2D _boxStart(List<Offset> pts, List<Offset> target) {
  final a = _box(pts), b = _box(target);
  final size = a.size.longestSide;
  final s = size == 0
      ? 1.0
      : (b.size.longestSide / size).clamp(_minScale, _maxScale).toDouble();
  return Alignment2D(
      s, b.center.dx - a.center.dx * s, b.center.dy - a.center.dy * s);
}

Offset _nearest(Offset p, List<Offset> target) {
  var best = target.first;
  var bestD = double.infinity;
  for (final t in target) {
    final d = (t - p).distanceSquared;
    if (d < bestD) {
      bestD = d;
      best = t;
    }
  }
  return best;
}

// pair each point with its closest spot on the study, then solve for the best
// size and shift, ignoring the worst fifth (stray marks)
Alignment2D _improve(Alignment2D a, List<Offset> pts, List<Offset> target) {
  final pairs = <(Offset, Offset, double)>[];
  for (final p in pts) {
    final q = a.apply(p);
    final n = _nearest(q, target);
    pairs.add((p, n, (n - q).distanceSquared));
  }
  pairs.sort((x, y) => x.$3.compareTo(y.$3));
  final kept = pairs.sublist(0, (pairs.length * 0.8).ceil());

  var mp = Offset.zero, mn = Offset.zero;
  for (final k in kept) {
    mp += k.$1;
    mn += k.$2;
  }
  mp = mp / kept.length.toDouble();
  mn = mn / kept.length.toDouble();

  double top = 0, bottom = 0;
  for (final k in kept) {
    final p = k.$1 - mp, n = k.$2 - mn;
    top += p.dx * n.dx + p.dy * n.dy;
    bottom += p.distanceSquared;
  }
  if (bottom == 0) return a;
  final s = (top / bottom).clamp(_minScale, _maxScale).toDouble();
  return Alignment2D(s, mn.dx - mp.dx * s, mn.dy - mp.dy * s);
}

// good fit: the drawing is near the study AND the study is covered
double _fit(Alignment2D a, List<Offset> pts, List<Offset> target, double tol) {
  final moved = [for (final p in pts) a.apply(p)];
  final limit = tol * tol;
  int near = 0, covered = 0;
  for (final p in moved) {
    if ((_nearest(p, target) - p).distanceSquared <= limit) near++;
  }
  for (final t in target) {
    if ((_nearest(t, moved) - t).distanceSquared <= limit) covered++;
  }
  return (near / moved.length) * (covered / target.length);
}
