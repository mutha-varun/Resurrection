class SketchModel {
  final String name;
  final String artist;
  final int year;
  final String sourceUrl;
  final double width;
  final double height;
  final String image;
  final List<dynamic> lines;

  SketchModel({
    required this.name,
    required this.artist,
    required this.year,
    required this.sourceUrl,
    required this.width,
    required this.height,
    required this.image,
    required this.lines
  });

  factory SketchModel.fromJson(Map<String, dynamic> json) {
    return SketchModel(
      name: json['name'] as String,
      artist: json['artist'] as String,
      year: json['year'] as int,
      sourceUrl: json['sourceUrl'] as String,
      width: json['width'] as double,
      height: json['height'] as double,
      image: json['image'] as String,
      lines: json['lines'] as List<dynamic>
    );
  }
}