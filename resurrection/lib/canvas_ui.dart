import 'dart:ui';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';
import 'package:resurrection/drawing_controller.dart';
import 'package:resurrection/json_data.dart';
import 'package:resurrection/stroke.dart';

class CanvasUI extends StatefulWidget {
  const new({super.key});

  @override
  State<CanvasUI> createState() => _CanvasUIState();
}

class _CanvasUIState extends State<CanvasUI> {
  late DrawingController _controller;
  int? activeId;
  bool _showLines = false;

  @override
  void initState() {
    super.initState();
    _controller = DrawingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _isAllowed(PointerEvent event){
    if(event.kind == PointerDeviceKind.stylus || event.kind == PointerDeviceKind.mouse){
      return true;
    }

    return false;
  }

  StrokePoint _pointerMaker(PointerEvent event, BoxConstraints constraints){
    double pressure = event.pressureMax == event.pressureMin? 0.5: (event.pressure - event.pressureMin)/(event.pressureMax - event.pressureMin);
    return StrokePoint(
      x: clampDouble((event.localPosition.dx/constraints.maxWidth), 0.0, 1.0), 
      y: clampDouble((event.localPosition.dy/constraints.maxHeight), 0.0, 1.0), 
      pressure: clampDouble(pressure, 0.0, 1.0)
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLandscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    
    final allSketches = JsonData.instance.sketches;
    final firstSketch = allSketches.first;

    return Scaffold(
      backgroundColor: Colors.blueGrey.shade300,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned(
              top: 15,
              left: 25,
              child: isLandscape?
              ElevatedButton.icon(
                icon: Icon(Icons.delete_outlined),
                onPressed: (){
                  _controller.clear();
                }, 
                label: const Text("Clear")
              ):
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  shape: CircleBorder(),
                  padding: const EdgeInsets.all(16),
                ),
                onPressed: (){
                  _controller.clear();
                }, 
                child: const Icon(Icons.delete_outlined)
              )
            ),
            Positioned(
              top: isLandscape? 65: 75,
              left: 25,
              child: isLandscape?
              ElevatedButton.icon(
                icon: Icon(Icons.undo_rounded),
                onPressed: (){
                  _controller.undoStroke();
                }, 
                label: const Text("Undo")
              ):
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  shape: CircleBorder(),
                  padding: const EdgeInsets.all(16),
                ),
                onPressed: (){
                  _controller.undoStroke();
                }, 
                child: const Icon(Icons.undo_rounded)
              )
            ),
            Positioned(
              top: isLandscape? 115: 125,
              left: 25,
              child: isLandscape?
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  padding: EdgeInsets.zero
                ),
                icon: _showLines? const Icon(Icons.visibility_off):const Icon(Icons.visibility),
                onPressed: (){
                  _controller.undoStroke();
                }, 
                label: const Text("Show Line")
              ):
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  shape: CircleBorder(),
                  padding: const EdgeInsets.all(16),
                ),
                onPressed: (){
                  setState(() {
                    _showLines = true;
                  });
                }, 
                child: _showLines?const Icon(Icons.visibility_off):const Icon(Icons.visibility)
              )
            ),
            if(kDebugMode)
              Positioned(
              top: 165,
              left: 25,
              child: isLandscape?
              ElevatedButton.icon(
                icon: Icon(Icons.record_voice_over),
                onPressed: (){
                  _controller.record();
                }, 
                label: const Text("Record")
              ):
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  shape: CircleBorder(),
                  padding: const EdgeInsets.all(16),
                ),
                onPressed: (){
                  _controller.record();
                }, 
                child: const Icon(Icons.record_voice_over)
              )
            ),
            Center(
              child: AspectRatio(
                aspectRatio: firstSketch.width/firstSketch.height,
                child: LayoutBuilder(
                  builder: (contex, constraints) {
                    return Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (event) {
                        if(_isAllowed(event) && activeId == null){
                          activeId = event.pointer;
                          final brush = _pointerMaker(event, constraints);
                          _controller.startStroke(brush);
                        }
                      },
                      onPointerMove: (event) {
                        if(activeId == event.pointer){
                          final brush = _pointerMaker(event, constraints);
                          _controller.extendStroke(brush);
                        }
                      },
                      onPointerUp: (event) {
                        if(activeId == event.pointer){
                          _controller.finishStroke();
                          activeId = null;
                        }
                      },
                      onPointerCancel: (event) {
                        if(activeId == event.pointer){
                          _controller.discardStroke();
                          activeId = null;
                        }
                      },
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset("assets/${firstSketch.image}"),
                          Container(
                            height: firstSketch.height,
                            width: firstSketch.width,
                            color: Colors.black.withAlpha(140),
                          ),
                          IgnorePointer(
                            child: CustomPaint(
                              painter: Reference(
                                lines: firstSketch.lines),
                            ),
                          ),
                          CustomPaint(
                            painter: CanvasCustom(controller: _controller),
                          ),
                        ]
                      ),
                    );
                  }
                ),
              ),
            ),
          ]
        )
      ),
    );
  }
}


class CanvasCustom extends CustomPainter{

  final DrawingController controller;
  Paint brush = Paint();

  CanvasCustom({required this.controller}) :super(repaint: controller);

  void _drawOneStroke(Canvas canvas, Size size, Stroke strokes){
    
    brush.color = Colors.white;
    brush.strokeCap = StrokeCap.round;
    brush.style = PaintingStyle.stroke;
    final c = Offset(size.width*strokes.stroke[0].x, size.height*strokes.stroke[0].y);
    canvas.drawCircle(c, 0.5, brush..strokeWidth =strokes.stroke[0].pressure..style=PaintingStyle.fill);
    for(int i =1; i<strokes.stroke.length;i++){
      final avg = (strokes.stroke[i-1].pressure + strokes.stroke[i].pressure)/2.0;
      canvas.drawLine(
        Offset(size.width*strokes.stroke[i-1].x, size.height*strokes.stroke[i-1].y), 
        Offset(size.width*strokes.stroke[i].x, size.height*strokes.stroke[i].y), 
        brush..strokeWidth = 1+(5*avg)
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
    return false;
  }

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