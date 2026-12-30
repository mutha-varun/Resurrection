import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:resurrection/json_data.dart';
import 'package:resurrection/canvas_ui.dart'; // change to your canvas file name

const _bg = Color(0xFF07050A);
const _panel = Color(0xFF150E16);
const _blood = Color(0xFF9B111E);
const _bone = Color(0xFFE8DCC4);
const _ash = Color(0xFF8C8478);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(seconds: 4))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _openCanvas(dynamic sketch, Stage stage) {
    Navigator.pop(context); // close the stage sheet
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => CanvasUI(sketch: sketch, stage: stage)),
    );
  }

  void _openStages(dynamic sketch) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _StageSheet(
        onTrace: () => _openCanvas(sketch, Stage.trace),
        onCopy: () => _openCanvas(sketch, Stage.copy),
        onMemory: () => _openCanvas(sketch, Stage.memory),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sketch = JsonData.instance.sketches.first;

    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          // breathing blood-red glow
          AnimatedBuilder(
            animation: _pulse,
            builder: (_, _) => Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.6),
                  radius: 1.2,
                  colors: [
                    Color.lerp(const Color(0xFF2A0A12), const Color(0xFF42101C),
                        _pulse.value)!,
                    _bg,
                  ],
                ),
              ),
            ),
          ),
          // dark vignette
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
            child: LayoutBuilder(builder: (context, c) {
              final w = c.maxWidth;
              final cols = w > 900 ? 3 : (w > 560 ? 2 : 1);
              const gap = 28.0;
              final cardW =
                  ((w - 48 - gap * (cols - 1)) / cols).clamp(200.0, 300.0);

              return SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                child: Center(
                  child: Column(
                    children: [
                      Text(
                        'Resurrection',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.unifrakturCook(
                          fontSize: w > 700 ? 84 : 52,
                          color: _bone,
                          shadows: [
                            Shadow(color: _blood.withAlpha(220), blurRadius: 26),
                            const Shadow(
                                color: Colors.black,
                                offset: Offset(2, 3),
                                blurRadius: 4),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'DRAW THE MASTERS BACK FROM THE GRAVE',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.cinzel(
                          fontSize: 13,
                          letterSpacing: 4,
                          color: _ash,
                        ),
                      ),
                      const SizedBox(height: 22),
                      const _Ornament(),
                      const SizedBox(height: 14),
                      Text(
                        'Choose a study to raise',
                        style: GoogleFonts.cinzel(
                          fontSize: 16,
                          color: _bone.withAlpha(200),
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(height: 30),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          _ArchFrame(
                            width: cardW,
                            sealed: false,
                            onTap: () => _openStages(sketch),
                            child: _StudyCardContent(
                              imagePath: 'assets/${sketch.image}',
                              title: 'The Skull',
                              credit: 'Hollar, after Leonardo, 1645',
                            ),
                          ),
                          _ArchFrame(
                            width: cardW,
                            sealed: true,
                            child: const _SealedContent(),
                          ),
                          _ArchFrame(
                            width: cardW,
                            sealed: true,
                            child: const _SealedContent(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 36),
                      const _Ornament(),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

// ---------- pointed gothic arch ----------

Path _archPath(Size s) {
  final w = s.width, h = s.height;
  final spring = w * 0.5;
  return Path()
    ..moveTo(0, h)
    ..lineTo(0, spring)
    ..arcToPoint(Offset(w / 2, 0), radius: Radius.circular(w), clockwise: true)
    ..arcToPoint(Offset(w, spring), radius: Radius.circular(w), clockwise: true)
    ..lineTo(w, h)
    ..close();
}

class _ArchClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => _archPath(size);

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _ArchPainter extends CustomPainter {
  final bool sealed;
  final bool foreground;
  _ArchPainter({required this.sealed, required this.foreground});

  @override
  void paint(Canvas canvas, Size size) {
    final path = _archPath(size);
    if (!foreground) {
      canvas.drawPath(
        path.shift(const Offset(0, 6)),
        Paint()
          ..color = sealed ? Colors.black.withAlpha(160) : _blood.withAlpha(110)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24),
      );
      canvas.drawPath(path, Paint()..color = _panel);
    } else {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..color = sealed ? const Color(0xFF3A3238) : _blood,
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = _bone.withAlpha(sealed ? 40 : 110),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ArchFrame extends StatelessWidget {
  final double width;
  final Widget child;
  final bool sealed;
  final VoidCallback? onTap;

  const _ArchFrame({
    required this.width,
    required this.child,
    required this.sealed,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor:
          onTap == null ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: width,
          height: width * 1.45,
          child: CustomPaint(
            painter: _ArchPainter(sealed: sealed, foreground: false),
            foregroundPainter: _ArchPainter(sealed: sealed, foreground: true),
            child: ClipPath(clipper: _ArchClipper(), child: child),
          ),
        ),
      ),
    );
  }
}

// ---------- card contents ----------

class _StudyCardContent extends StatelessWidget {
  final String imagePath;
  final String title;
  final String credit;

  const _StudyCardContent({
    required this.imagePath,
    required this.title,
    required this.credit,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          imagePath,
          fit: BoxFit.cover,
          alignment: const Alignment(-0.1, 0),
          color: const Color(0xFF3A1018),
          colorBlendMode: BlendMode.multiply,
        ),
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.black.withAlpha(235)],
              stops: const [0.45, 1],
            ),
          ),
        ),
        Positioned(
          left: 14,
          right: 14,
          bottom: 22,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: GoogleFonts.cinzel(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: _bone,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                credit,
                textAlign: TextAlign.center,
                style: GoogleFonts.cinzel(fontSize: 11, color: _ash),
              ),
              const SizedBox(height: 12),
              Text(
                'TAP TO RAISE',
                style: GoogleFonts.cinzel(
                  fontSize: 11,
                  letterSpacing: 3,
                  color: const Color(0xFFD2323F),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SealedContent extends StatelessWidget {
  const _SealedContent();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '†',
            style: GoogleFonts.unifrakturCook(
                fontSize: 96, color: const Color(0xFF24192A)),
          ),
          const SizedBox(height: 6),
          const Icon(Icons.lock_outline, size: 26, color: Color(0xFF4A4048)),
          const SizedBox(height: 10),
          Text(
            'SEALED',
            style: GoogleFonts.cinzel(
              fontSize: 14,
              letterSpacing: 5,
              color: _ash,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Coming soon',
            style: GoogleFonts.cinzel(
                fontSize: 11, color: const Color(0xFF5E555C)),
          ),
        ],
      ),
    );
  }
}

// ---------- ornament divider ----------

class _Ornament extends StatelessWidget {
  const _Ornament();

  Widget _line(bool fadeLeft) => Container(
        width: 90,
        height: 1,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: fadeLeft
                ? [Colors.transparent, _blood]
                : [_blood, Colors.transparent],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _line(true),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text('†',
              style: GoogleFonts.cinzel(color: _blood, fontSize: 24)),
        ),
        _line(false),
      ],
    );
  }
}

// ---------- stage picker ----------

class _StageSheet extends StatelessWidget {
  final VoidCallback onTrace;
  final VoidCallback onCopy;
  final VoidCallback onMemory;
  const _StageSheet(
      {required this.onTrace, required this.onCopy, required this.onMemory});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _blood, width: 1.5),
        boxShadow: [BoxShadow(color: _blood.withAlpha(90), blurRadius: 28)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'CHOOSE YOUR RITE',
            style: GoogleFonts.cinzel(
                fontSize: 16, letterSpacing: 4, color: _bone),
          ),
          const SizedBox(height: 16),
          _StageTile(
            title: 'Trace',
            blurb: "Follow the master's lines.",
            onTap: onTrace,
          ),
          _StageTile(
            title: 'Copy',
            blurb: 'Draw it again, reference beside you.',
            onTap: onCopy,
          ),
          _StageTile(
            title: 'Memory',
            blurb: 'Raise it from memory alone.',
            onTap: onMemory,
          ),
        ],
      ),
    );
  }
}

class _StageTile extends StatelessWidget {
  final String title;
  final String blurb;
  final VoidCallback? onTap;

  const _StageTile({required this.title, required this.blurb, this.onTap});

  @override
  Widget build(BuildContext context) {
    final locked = onTap == null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.black.withAlpha(locked ? 80 : 140),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: locked ? const Color(0xFF2E262E) : _blood.withAlpha(160)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.cinzel(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: locked ? const Color(0xFF5E555C) : _bone,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    blurb,
                    style: GoogleFonts.cinzel(
                      fontSize: 12,
                      color: locked ? const Color(0xFF4A4048) : _ash,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              locked ? Icons.lock_outline : Icons.chevron_right,
              color: locked ? const Color(0xFF4A4048) : _blood,
            ),
          ],
        ),
      ),
    );
  }
}