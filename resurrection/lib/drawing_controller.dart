import 'package:material_ui/material_ui.dart';
import 'package:resurrection/stroke.dart';

class DrawingController extends ChangeNotifier{
  List<Stroke> strokes=[];
  Stroke? _currentStroke;

  Stroke? get currentStroke => _currentStroke;

  void startStroke(StrokePoint point){
    _currentStroke = Stroke(stroke: [point]);
    notifyListeners();
  }

  void extendStroke(StrokePoint point){
    if(_currentStroke == null){
      return ;
    }
    else{
      _currentStroke!.stroke.add(point);
    }
   
    notifyListeners();
  }

  void finishStroke(){
    if(_currentStroke == null){
      return ;
    }

    strokes.add(_currentStroke!);
    _currentStroke = null;
    notifyListeners();
  }
  int i =0;
  void record(){
    for(var str in strokes){
      
      print(i);
      for(var pts in str.stroke){
        print("${pts.x} / ${pts.y}");
      }
      i++;
    }
  }

  void discardStroke(){
    if(_currentStroke == null){
      return ;
    }
    _currentStroke = null;
    notifyListeners();
  }

  void undoStroke(){
    if(strokes.isEmpty){
      return ;
    }
    int newLength = strokes.length - 1;
    strokes = strokes.sublist(0, newLength);
    notifyListeners();
  }

  void replaceStrokes(List<Stroke> kept){
    strokes = kept;
    notifyListeners();
  }

  void clear(){
    strokes = [];
    _currentStroke = null;
    notifyListeners();
  }
}