import 'package:material_ui/material_ui.dart';
import 'package:ressurection/json_data.dart';
import 'package:ressurection/ressurection.dart';

void main() async{
  WidgetsFlutterBinding.ensureInitialized();
  
  await JsonData.instance.init();
  
  runApp(const Ressurection());
}