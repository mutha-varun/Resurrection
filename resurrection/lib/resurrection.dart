import 'package:material_ui/material_ui.dart';
import 'package:resurrection/canvas_ui.dart';

class Resurrection extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: const CanvasUI(),
    );
  }
}