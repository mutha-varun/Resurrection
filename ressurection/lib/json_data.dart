import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:ressurection/sketch_model.dart';

class JsonData {
  JsonData._internal();
  static final JsonData instance = JsonData._internal();

  List<SketchModel>? _cachedSketches;

  Future<void> init() async {
    if (_cachedSketches != null) return;

    final String jsonString = await rootBundle.loadString('assets/assets.json');
    final Map<String, dynamic> decoded = jsonDecode(jsonString);

    final List<dynamic> rawList = decoded['skteches'] as List<dynamic>;
    _cachedSketches = rawList
        .map((item) => SketchModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  List<SketchModel> get sketches {
    if (_cachedSketches == null) {
      throw StateError('JsonData has not been initialized. Call init() first.');
    }
    return _cachedSketches!;
  }
}
