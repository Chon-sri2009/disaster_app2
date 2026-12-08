import 'road_flood.dart';

// One station from the owner's DEMO feed: a road name and a simulated class. No position (the
// BMA list has none), so it is only ever listed by name, never drawn on the map.
class DemoRoadStation {
  const DemoRoadStation({
    required this.road,
    required this.station,
    required this.level,
  });

  final String road;
  final String station;
  final RoadFloodClass level;

  // Null for anything but a known simulated class: an unknown level is skipped, never "clear".
  static DemoRoadStation? tryParse(Object? json) {
    if (json is! Map) return null;
    final road = json['road'];
    final station = json['station'];
    final level = switch (json['level']) {
      'clear' => RoadFloodClass.clear,
      'mild' => RoadFloodClass.mild,
      'severe' => RoadFloodClass.severe,
      _ => null,
    };
    if (road is! String || station is! String || level == null) return null;
    return DemoRoadStation(road: road, station: station, level: level);
  }
}
