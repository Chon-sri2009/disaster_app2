import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../models/road_flood.dart';

// Pure rules for the demo road-flood layer. No clock, no network.
abstract final class RoadFloodRules {
  // DRAFT: radius is owner decision M6
  static const double nearFloodRadiusMeters = 500;

  static const double _earthRadiusMeters = 6371008.8;

  // Great-circle distance in metres, unrounded so a test can sit exactly on a radius.
  static double haversineMeters(LatLng a, LatLng b) {
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(b.latitude - a.latitude);
    final dLon = rad(b.longitude - a.longitude);
    final h =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(a.latitude)) *
            math.cos(rad(b.latitude)) *
            math.pow(math.sin(dLon / 2), 2);
    return 2 * _earthRadiusMeters * math.asin(math.min(1, math.sqrt(h)));
  }

  // Closest pair of vertices. Segments are short, so vertices stand in for the lines.
  static double segmentDistanceMeters(RoadSegment a, RoadSegment b) {
    var best = double.infinity;
    for (final p in a.points) {
      for (final q in b.points) {
        final d = haversineMeters(p, q);
        if (d < best) best = d;
      }
    }
    return best;
  }

  // True only for a road that is clear AND has a mild or severe road within the radius.
  // A road with no class counts as no data: never clear, never a flood.
  static bool nearFlood(
    RoadSegment road,
    List<RoadSegment> all,
    Map<String, RoadFloodClass> classes, {
    double radiusMeters = nearFloodRadiusMeters,
  }) {
    if (classes[road.id] != RoadFloodClass.clear) return false;
    for (final other in all) {
      if (other.id == road.id) continue;
      if (!(classes[other.id]?.isFlooded ?? false)) continue;
      if (segmentDistanceMeters(road, other) <= radiusMeters) return true;
    }
    return false;
  }

  static Set<String> nearFloodIds(
    List<RoadSegment> all,
    Map<String, RoadFloodClass> classes, {
    double radiusMeters = nearFloodRadiusMeters,
  }) => {
    for (final r in all)
      if (nearFlood(r, all, classes, radiusMeters: radiusMeters)) r.id,
  };
}
