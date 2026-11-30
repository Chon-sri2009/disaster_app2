import 'package:latlong2/latlong.dart';

// How flooded one road is. DEMO ONLY for now (roadmap M1 to M6): there is no real source.
// noData is the default and is never drawn green: missing data is not "clear" (hard rule 1).
enum RoadFloodClass {
  noData,
  clear,
  mild,
  severe;

  // Mild and severe are flooding; noData and clear are not.
  bool get isFlooded => this == mild || this == severe;
}

// One road as a polyline of WGS84 points (lat, lng).
class RoadSegment {
  const RoadSegment({
    required this.id,
    required this.name,
    required this.nameTh,
    required this.points,
  });

  final String id;
  final String name;
  final String nameTh;
  final List<LatLng> points;

  // Middle vertex: where the road's icon marker sits.
  LatLng get middle => points[points.length ~/ 2];
}
