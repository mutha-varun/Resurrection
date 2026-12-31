import 'dart:async';
import 'dart:ui';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:resurrection/aligner.dart';
import 'package:resurrection/drawing_controller.dart';
import 'package:resurrection/scoring.dart';
import 'package:resurrection/sketch_model.dart';
import 'package:resurrection/stroke.dart';

const _bg = Color(0xFF07050A);
const _panel = Color(0xFF150E16);
const _blood = Color(0xFF9B111E);
const _bloodBright = Color(0xFFD2323F);
const _bone = Color(0xFFE8DCC4);
const _ash = Color(0xFF8C8478);

enum Stage { trace, copy, memory }

class CanvasUI extends StatefulWidget {
  final SketchModel sketch;
  final Stage stage;
  const CanvasUI({super.key, required this.sketch, this.stage = Stage.trace});

  @override
  State<CanvasUI> createState() => _CanvasUIState();
}

class _CanvasUIState extends State<CanvasUI>
    with SingleTickerProviderStateMixin {
  late DrawingController _controller;
  int? activeId;
  bool _erasing = false; // Copy and Memory: touching a stroke removes it
  late bool _showLines;
  late final TraceScorer scorer;
  ScoreResult? result;
  late final AnimationController _bleedAnim;
  late final Listenable _repaint;
  final Map<Stroke, int> _wrongAt = {};
  final Set<Stroke> _judged = {};
  bool _checking = false; // Copy: the answer is being shown
  List<Stroke> _asDrawn = []; // strokes before they were moved to match

  static const _memoriseSeconds = 10;
  static const _peekSeconds = 5;
  static const _maxPeeks = 3;
  int _peeksLeft = _maxPeeks;
  Timer? _timer;
  int _secondsLeft = 0; // above 0 while the study is being memorised

  bool get _isCopy => widget.stage == Stage.copy;
  bool get _isMemory => widget.stage == Stage.memory;
  bool get _isFreehand => _isCopy || _isMemory; // drawn without tracing
  // Copy and Memory hide the answer except while checking
  bool get _revealed => !_isFreehand || _checking;

  @override
  void initState() {
    super.initState();
    _showLines = false;
    _bleedAnim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1500));
    _controller = DrawingController();
    _repaint = Listenable.merge([_controller, _bleedAnim]);
    // copying by eye is harder: wider band and no break rule
    scorer = _isFreehand
        ? TraceScorer(widget.sketch.lines,
            tolerance: _isMemory ? 0.04 : 0.03, breakFactor: double.infinity)
        : TraceScorer(widget.sketch.lines, tolerance: 0.005);
    _controller.addListener(_rescore);
    if (_isMemory) _showStudy(_memoriseSeconds);
  }

  void _showStudy(int seconds) {
    _timer?.cancel();
    _secondsLeft = seconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) t.cancel();
    });
  }

  // another short look, keeping everything drawn so far
  void _peek() {
    if (_peeksLeft == 0) return;
    _controller.discardStroke();
    activeId = null;
    setState(() {
      _peeksLeft--;
      _showStudy(_peekSeconds);
    });
  }

  void _ready() {
    _timer?.cancel();
    setState(() => _secondsLeft = 0);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.removeListener(_rescore);
    _controller.dispose();
    _bleedAnim.dispose();
    super.dispose();
  }

  void _judgeNewStrokes() {
    if (_controller.strokes.isEmpty) {
      _wrongAt.clear();
      _judged.clear();
      return;
    }
    for (final s in _controller.strokes) {
      if (_judged.contains(s)) continue;
      _judged.add(s);
      int off = 0;
      for (final p in s.stroke) {
        if (!scorer.isOnTarget(p.x, p.y)) off++;
      }
      if (off / s.stroke.length > 0.5) {
        _wrongAt[s] = DateTime.now().millisecondsSinceEpoch;
        _bleedAnim.forward(from: 0);
      }
    }
  }

  List<List<Offset>> toScoringStrokes(List<Stroke> strokes) {
    return [
      for (final s in strokes)
        [for (final p in s.stroke) Offset(p.x, p.y)]
    ];
  }

  bool _isAllowed(PointerEvent event) {
    return event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.mouse;
  }

  void _rescore() {
    if (_controller.currentStroke != null) return;
    if (_isFreehand) {
      // nothing is judged until Check is pressed
      if (_controller.strokes.isEmpty) {
        _wrongAt.clear();
        result = null;
      }
      setState(() {});
      return;
    }
    _judgeNewStrokes();
    setState(() {
      result = scorer.score(toScoringStrokes(_controller.strokes));
    });
  }

  void _check() {
    if (_controller.strokes.isEmpty) return;

    final drawn = toScoringStrokes(_controller.strokes);
    final a = findAlignment(
      [for (final s in drawn) ...s],
      [for (final c in scorer.checkPoints) Offset(c.x, c.y)],
      scorer.tolerance,
    );

    _asDrawn = _controller.strokes;

    // redraw the strokes where they were matched, so they sit on the study
    _controller.strokes = [
      for (final s in _controller.strokes)
        Stroke(stroke: [
          for (final p in s.stroke)
            StrokePoint(
              x: p.x * a.scale + a.dx,
              y: p.y * a.scale + a.dy,
              pressure: p.pressure,
            )
        ])
    ];
    _judgeNewStrokes();

    setState(() {
      result = scorer.score(toScoringStrokes(_controller.strokes));
      _checking = true;
      _showLines = true;
    });
    _bleedAnim.forward(from: 0);
  }

  // back to drawing, with the strokes exactly where they were
  void _resume() {
    _controller.strokes = _asDrawn;
    _wrongAt.clear();
    _judged.clear();
    setState(() {
      result = null;
      _checking = false;
      _showLines = false;
    });
  }

  void _clear() {
    setState(() {
      _checking = false;
      _peeksLeft = _maxPeeks;
      _erasing = false;
      if (_isFreehand) _showLines = false;
    });
    _controller.clear();
  }

  // removes every whole stroke that passes under the pointer
  void _eraseAt(PointerEvent event, BoxConstraints constraints) {
    const reach = 12.0; // in screen pixels
    final w = constraints.maxWidth, h = constraints.maxHeight;
    final at = event.localPosition;

    bool touches(Stroke s) {
      final pts = s.stroke;
      for (int i = 0; i < pts.length; i++) {
        final a = pts[i];
        final b = pts[i + 1 < pts.length ? i + 1 : i];
        final piece = Piece(a.x * w, a.y * h, b.x * w, b.y * h, 0);
        if (TraceScorer.distanceToPiece(at.dx, at.dy, piece) <= reach) {
          return true;
        }
      }
      return false;
    }

    final kept = [
      for (final s in _controller.strokes)
        if (!touches(s)) s
    ];
    if (kept.length != _controller.strokes.length) {
      _controller.replaceStrokes(kept);
    }
  }

  StrokePoint _pointerMaker(PointerEvent event, BoxConstraints constraints) {
    double pressure = event.pressureMax == event.pressureMin
        ? 0.5
        : (event.pressure - event.pressureMin) /
            (event.pressureMax - event.pressureMin);
    return StrokePoint(
      x: clampDouble(event.localPosition.dx / constraints.maxWidth, 0.0, 1.0),
      y: clampDouble(event.localPosition.dy / constraints.maxHeight, 0.0, 1.0),
      pressure: clampDouble(pressure, 0.0, 1.0),
    );
  }

  // ---------- pieces of the screen ----------

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        children: [
          _RiteButton(
            icon: Icons.arrow_back,
            label: 'Back',
            onTap: () => Navigator.pop(context),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'The Skull',
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.unifrakturCook(
                    fontSize: 32,
                    color: _bone,
                    shadows: [
                      Shadow(color: _blood.withAlpha(220), blurRadius: 18),
                    ],
                  ),
                ),
                Text(
                  'HOLLAR, AFTER LEONARDO, 1645',
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cinzel(
                      fontSize: 10, letterSpacing: 2.5, color: _ash),
                ),
              ],
            ),
          ),
          _ScoreGauge(
              label: 'ACCURACY',
              value: _revealed ? result?.accuracy ?? 0 : null),
          const SizedBox(width: 16),
          _ScoreGauge(
              label: 'COMPLETION',
              value: _revealed ? result?.completion ?? 0 : null),
        ],
      ),
    );
  }

  Widget _toolRail(bool vertical) {
    final items = <Widget>[
      _RiteButton(icon: Icons.delete_outlined, label: 'Clear', onTap: _clear),
      if (!_checking)
        _RiteButton(
            icon: Icons.undo_rounded,
            label: 'Undo',
            onTap: _controller.undoStroke),
      if (_isFreehand && !_checking)
        _RiteButton(
            icon: Icons.auto_fix_normal,
            label: 'Erase',
            active: _erasing,
            onTap: () => setState(() => _erasing = !_erasing)),
      if (_isMemory && !_checking)
        _RiteButton(
            icon: Icons.remove_red_eye_outlined,
            label: 'Peek $_peeksLeft',
            onTap: _peek),
      if (_isFreehand && !_checking)
        _RiteButton(
            icon: _isMemory ? Icons.check : Icons.search,
            label: _isMemory ? 'Done' : 'Check',
            onTap: _check),
      if (_isCopy && _checking)
        _RiteButton(
            icon: Icons.edit, label: 'Resume', active: true, onTap: _resume),
      if (!_isFreehand)
        _RiteButton(
          icon: _showLines ? Icons.visibility_off : Icons.visibility,
          label: 'Lines',
          active: _showLines,
          onTap: () => setState(() => _showLines = !_showLines),
        ),
      if (kDebugMode)
        _RiteButton(
            icon: Icons.fiber_manual_record,
            label: 'Record',
            onTap: _controller.record),
    ];

    final spaced = <Widget>[];
    for (int i = 0; i < items.length; i++) {
      if (i > 0) spaced.add(const SizedBox(width: 18, height: 18));
      spaced.add(items[i]);
    }
    return vertical
        ? Column(mainAxisSize: MainAxisSize.min, children: spaced)
        : Row(mainAxisSize: MainAxisSize.min, children: spaced);
  }

  Widget _framedCanvas(SketchModel sketch) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: _panel,
        border: Border.all(color: _blood, width: 2.5),
        boxShadow: [
          BoxShadow(color: _blood.withAlpha(110), blurRadius: 32),
          const BoxShadow(color: Colors.black, blurRadius: 14),
        ],
      ),
      child: AspectRatio(
        aspectRatio: sketch.width / sketch.height,
        child: LayoutBuilder(builder: (context, constraints) {
          return Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (event) {
              if (!_checking && _isAllowed(event) && activeId == null) {
                activeId = event.pointer;
                if (_erasing) {
                  _eraseAt(event, constraints);
                } else {
                  _controller.startStroke(_pointerMaker(event, constraints));
                }
              }
            },
            onPointerMove: (event) {
              if (activeId == event.pointer) {
                if (_erasing) {
                  _eraseAt(event, constraints);
                } else {
                  _controller.extendStroke(_pointerMaker(event, constraints));
                }
              }
            },
            onPointerUp: (event) {
              if (activeId == event.pointer) {
                _controller.finishStroke();
                activeId = null;
              }
            },
            onPointerCancel: (event) {
              if (activeId == event.pointer) {
                _controller.discardStroke();
                activeId = null;
              }
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_revealed) ...[
                  Image.asset("assets/${sketch.image}", fit: BoxFit.fill),
                  IgnorePointer(
                    child: CustomPaint(
                      painter: RestorePainter(scorer: scorer, result: result),
                    ),
                  ),
                ],
                if (_isFreehand)
                  IgnorePointer(child: CustomPaint(painter: GridPainter())),
                if (_showLines)
                  IgnorePointer(
                    child: CustomPaint(
                      painter: Reference(lines: sketch.lines),
                    ),
                  ),
                CustomPaint(
                  painter: CanvasCustom(
                    controller: _controller,
                    wrongAt: _wrongAt,
                    repaint: _repaint,
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  // Memory: the study is shown alone, then taken away
  Widget _memoriseView(SketchModel sketch) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Text(
            'REMEMBER HIM  $_secondsLeft',
            style: GoogleFonts.cinzel(
                fontSize: 18, letterSpacing: 4, color: _bone),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: sketch.width / sketch.height,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset("assets/${sketch.image}", fit: BoxFit.fill),
                    CustomPaint(painter: GridPainter()),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _RiteButton(icon: Icons.check, label: 'Ready', onTap: _ready),
        ],
      ),
    );
  }

  // the canvas, with a small reference next to it in Copy
  Widget _workArea(SketchModel sketch, bool isLandscape) {
    final canvas = Center(child: _framedCanvas(sketch));
    if (!_isCopy) {
      return Padding(padding: const EdgeInsets.all(16), child: canvas);
    }

    final reference = Center(
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: _panel,
          border: Border.all(color: _blood, width: 1.5),
        ),
        child: AspectRatio(
          aspectRatio: sketch.width / sketch.height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset("assets/${sketch.image}", fit: BoxFit.fill),
              CustomPaint(painter: GridPainter()),
            ],
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Flex(
        direction: isLandscape ? Axis.horizontal : Axis.vertical,
        children: isLandscape
            ? [
                Expanded(flex: 3, child: canvas),
                const SizedBox(width: 16),
                Expanded(flex: 2, child: reference),
              ]
            : [
                Expanded(flex: 2, child: reference),
                const SizedBox(height: 16),
                Expanded(flex: 3, child: canvas),
              ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final sketch = widget.sketch;

    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.6),
                radius: 1.2,
                colors: [Color(0xFF2A0A12), _bg],
              ),
            ),
          ),
          IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  radius: 1.1,
                  colors: [Colors.transparent, Colors.black.withAlpha(210)],
                  stops: const [0.55, 1],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _topBar(),
                Expanded(
                  child: _secondsLeft > 0
                      ? _memoriseView(sketch)
                      : isLandscape
                      ? Row(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(left: 16, right: 8),
                              child: Center(child: _toolRail(true)),
                            ),
                            Expanded(child: _workArea(sketch, isLandscape)),
                          ],
                        )
                      : Column(
                          children: [
                            Expanded(child: _workArea(sketch, isLandscape)),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: _toolRail(false),
                            ),
                          ],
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

// ---------- gothic widgets ----------

class _RiteButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  const _RiteButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? _blood.withAlpha(90) : _panel,
              border: Border.all(
                color: active ? _bloodBright : _blood.withAlpha(160),
                width: 1.5,
              ),
              boxShadow: active
                  ? [BoxShadow(color: _blood.withAlpha(150), blurRadius: 16)]
                  : [],
            ),
            child: Icon(icon, color: _bone, size: 22),
          ),
          const SizedBox(height: 4),
          Text(
            label.toUpperCase(),
            style: GoogleFonts.cinzel(
                fontSize: 9, letterSpacing: 2, color: _ash),
          ),
        ],
      ),
    );
  }
}

class _ScoreGauge extends StatelessWidget {
  final String label;
  final double? value; // null while the score is hidden
  const _ScoreGauge({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 124,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: GoogleFonts.cinzel(
                    fontSize: 9, letterSpacing: 1.5, color: _ash),
              ),
              const Spacer(),
              Text(
                value == null ? '?' : '${(value! * 100).round()}%',
                style: GoogleFonts.cinzel(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: _bone,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Container(
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFF2A1F2A),
              borderRadius: BorderRadius.circular(2),
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: (value ?? 0).clamp(0.0, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    color: _bloodBright,
                    borderRadius: BorderRadius.circular(2),
                    boxShadow: [
                      BoxShadow(color: _blood.withAlpha(180), blurRadius: 6),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CanvasCustom extends CustomPainter{

  final DrawingController controller;
  final Map<Stroke, int> wrongAt;
  Paint brush = Paint();

  CanvasCustom({
    required this.controller,
    required this.wrongAt,
    required Listenable repaint,
  }) : super(repaint: repaint);

 void _drawOneStroke(Canvas canvas, Size size, Stroke stroke) {
    Color color = Colors.white;
    double blur = 0;
    double extra = 0;

    final start = wrongAt[stroke];
    if (start != null) {
      final age = DateTime.now().millisecondsSinceEpoch - start;
      final t = (age / 1500).clamp(0.0, 1.0);
      color = Color.lerp(
          Colors.redAccent, Colors.red.shade900.withAlpha(170), t)!;
      blur = (1 - t) * 8;
      extra = (1 - t) * 6;
    }

    brush.color = color;
    brush.strokeCap = StrokeCap.round;
    brush.maskFilter =
        blur > 0.1 ? MaskFilter.blur(BlurStyle.normal, blur) : null;

    final pts = stroke.stroke;
    brush.style = PaintingStyle.fill;
    canvas.drawCircle(
        Offset(size.width * pts[0].x, size.height * pts[0].y), 0.5 + extra / 2, brush);

    brush.style = PaintingStyle.stroke;
    for (int i = 1; i < pts.length; i++) {
      final avg = (pts[i - 1].pressure + pts[i].pressure) / 2.0;
      brush.strokeWidth = 1 + (5 * avg) + extra;
      canvas.drawLine(
        Offset(size.width * pts[i - 1].x, size.height * pts[i - 1].y),
        Offset(size.width * pts[i].x, size.height * pts[i].y),
        brush,
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {

    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, size.height));

    for(int i = 0; i<controller.strokes.length; i++){
      _drawOneStroke(canvas, size, controller.strokes[i]);
    }

    if(!(controller.currentStroke == null)){
      _drawOneStroke(canvas, size, controller.currentStroke!);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return true; // strokes can be swapped while checking
  }

}

class GridPainter extends CustomPainter {
  static const int cells = 4; // squares across and down

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = _bloodBright.withAlpha(110)
      ..strokeWidth = 1;
    for (int i = 1; i < cells; i++) {
      final x = size.width * i / cells;
      final y = size.height * i / cells;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class Reference extends CustomPainter{
  
  List<dynamic> lines;
  Reference({required this.lines});

    Paint brush = Paint();
    

  @override
  void paint(Canvas canvas, Size size){

    late double x, y;
    brush.color = Colors.grey.shade500.withAlpha(180);
    brush.style = PaintingStyle.stroke;
    brush.strokeWidth = 1.5;
    brush.strokeCap = StrokeCap.round;
    brush.strokeJoin = StrokeJoin.round;

    
    //canvas.clipRect(Rect.fromLTWH(0, 0, size.width, size.height));
    
    for(var m in lines){
      for(var pts in m["segments"]){
        Path path = Path();
        bool first = true;
        for(var p in pts){
         
          x = (p[0].toDouble())*size.width;
          y = (p[1].toDouble())*size.height;
          if(first){
            path.moveTo(x, y);
            first = false;
          }
          else{
            path.lineTo(x, y);
          }
        }
        if(m["closed"]){
          path.close();
        }

        canvas.drawPath(path, brush);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return false;
  }
}

class RestorePainter extends CustomPainter {
  final TraceScorer scorer;
  final ScoreResult? result;
  RestorePainter({required this.scorer, required this.result});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.saveLayer(rect, Paint());
    canvas.drawRect(rect, Paint()..color = Colors.black.withAlpha(140));

    final hole = Paint()
      ..blendMode = BlendMode.clear
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    final r = scorer.tolerance * 1.2 * size.width;

    for (final c in scorer.checkPoints) {
      if (c.covered) {
        canvas.drawCircle(Offset(c.x * size.width, c.y * size.height), r, hole);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(RestorePainter old) => old.result != result;
}