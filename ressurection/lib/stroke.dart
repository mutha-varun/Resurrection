class StrokePoint {
  final double x;
  final double y;
  final double pressure;

  StrokePoint({
    required this.x, 
    required this.y,
    required this.pressure
  });
}

class Stroke {
  final List<StrokePoint> stroke;

  Stroke({required this.stroke});
}