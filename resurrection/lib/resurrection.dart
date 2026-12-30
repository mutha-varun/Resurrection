import 'package:material_ui/material_ui.dart';
import 'package:resurrection/home_screen.dart';

class Resurrection extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "Resurrection",
      home: const HomeScreen(),
    );
  }
}