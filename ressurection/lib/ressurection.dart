import 'package:material_ui/material_ui.dart';
import 'package:ressurection/canvas_ui.dart';

class Ressurection extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: const CanvasUI(),
    );
  }
}