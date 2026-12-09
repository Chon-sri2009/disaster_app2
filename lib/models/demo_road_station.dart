import 'package:latlong2/latlong.dart' show LatLng;

import 'road_flood.dart';

// One station from the owner's DEMO feed: a road name, a simulated class and, when BMA gives
// one, a position. Without a position it is only listed by name, never placed by guess.
class DemoRoadStation {
  const DemoRoadStation({
    required this.road,
    required this.station,
    required this.level,
    this.point,
  });

  final String road;
  final String station;
  final RoadFloodClass level;
  final LatLng? point;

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
    return DemoRoadStation(
      road: road,
      station: station,
      level: level,
      point: _point(json['point']),
    );
  }

  // [lon, lat] inside a generous box around Bangkok (same box as the backend), so a swapped or
  // broken pair gives no position. NaN fails every comparison.
  static LatLng? _point(Object? p) {
    if (p case [final num lon, final num lat]
        when lat >= 13.0 && lat <= 14.5 && lon >= 99.8 && lon <= 101.5) {
      return LatLng(lat.toDouble(), lon.toDouble());
    }
    return null;
  }
}
