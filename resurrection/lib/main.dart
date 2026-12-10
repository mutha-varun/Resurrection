import 'package:material_ui/material_ui.dart';
import 'package:resurrection/json_data.dart';
import 'package:resurrection/resurrection.dart';

void main() async{
  WidgetsFlutterBinding.ensureInitialized();
  
  await JsonData.instance.init();
  
  runApp(const Resurrection());
}