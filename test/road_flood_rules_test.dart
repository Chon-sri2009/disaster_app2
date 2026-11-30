import 'package:disaster_app2/models/road_flood.dart';
import 'package:disaster_app2/services/road_flood_rules.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

RoadSegment seg(String id, List<LatLng> pts) =>
    RoadSegment(id: id, name: id, nameTh: id, points: pts);

void main() {
  // One degree of latitude is about 111 km, so 0.001 deg is about 111 m.
  final a = seg('a', const [
    LatLng(13.7500, 100.5000),
    LatLng(13.7510, 100.5000),
  ]);
  final nearB = seg('b', const [
    LatLng(13.7530, 100.5000),
    LatLng(13.7540, 100.5000),
  ]);
  final farC = seg('c', const [
    LatLng(13.7700, 100.5000),
    LatLng(13.7710, 100.5000),
  ]);

  test('haversine: zero for the same point, about 111 km per degree', () {
    const p = LatLng(13.75, 100.5);
    expect(RoadFloodRules.haversineMeters(p, p), 0);
    final d = RoadFloodRules.haversineMeters(
      const LatLng(13.0, 100.5),
      const LatLng(14.0, 100.5),
    );
    expect(d, closeTo(111195, 200));
  });

  test('segment distance is the closest pair of vertices', () {
    final d = RoadFloodRules.segmentDistanceMeters(a, nearB);
    expect(
      d,
      RoadFloodRules.haversineMeters(a.points.last, nearB.points.first),
    );
  });

  test('radius is a DRAFT constant of 500 m', () {
    expect(RoadFloodRules.nearFloodRadiusMeters, 500);
  });

  group('nearFlood', () {
    test('clear road with a mild road inside the radius is near flood', () {
      final classes = {'a': RoadFloodClass.clear, 'b': RoadFloodClass.mild};
      expect(RoadFloodRules.nearFlood(a, [a, nearB], classes), isTrue);
    });

    test('severe neighbour counts too', () {
      final classes = {'a': RoadFloodClass.clear, 'b': RoadFloodClass.severe};
      expect(RoadFloodRules.nearFlood(a, [a, nearB], classes), isTrue);
    });

    test('exactly at the radius counts, just outside does not', () {
      final d = RoadFloodRules.segmentDistanceMeters(a, nearB);
      final classes = {'a': RoadFloodClass.clear, 'b': RoadFloodClass.mild};
      expect(
        RoadFloodRules.nearFlood(a, [a, nearB], classes, radiusMeters: d),
        isTrue,
      );
      expect(
        RoadFloodRules.nearFlood(
          a,
          [a, nearB],
          classes,
          radiusMeters: d - 0.001,
        ),
        isFalse,
      );
    });

    test('a flooded road beyond the radius does not count', () {
      final classes = {'a': RoadFloodClass.clear, 'c': RoadFloodClass.severe};
      expect(RoadFloodRules.nearFlood(a, [a, farC], classes), isFalse);
    });

    test('noData neighbours are not flood', () {
      final classes = {'a': RoadFloodClass.clear, 'b': RoadFloodClass.noData};
      expect(RoadFloodRules.nearFlood(a, [a, nearB], classes), isFalse);
    });

    test('clear neighbours are not flood', () {
      final classes = {'a': RoadFloodClass.clear, 'b': RoadFloodClass.clear};
      expect(RoadFloodRules.nearFlood(a, [a, nearB], classes), isFalse);
    });

    test('only a clear road gets the notice', () {
      for (final own in [
        RoadFloodClass.noData,
        RoadFloodClass.mild,
        RoadFloodClass.severe,
      ]) {
        final classes = {'a': own, 'b': RoadFloodClass.severe};
        expect(RoadFloodRules.nearFlood(a, [a, nearB], classes), isFalse);
      }
    });

    test('a missing class is no data, never a flood', () {
      expect(
        RoadFloodRules.nearFlood(a, [a, nearB], {'a': RoadFloodClass.clear}),
        isFalse,
      );
    });

    test('a road is not its own neighbour', () {
      expect(
        RoadFloodRules.nearFlood(a, [a], {'a': RoadFloodClass.clear}),
        isFalse,
      );
    });
  });

  test('nearFloodIds lists only the clear roads near flood', () {
    final classes = {
      'a': RoadFloodClass.clear,
      'b': RoadFloodClass.mild,
      'c': RoadFloodClass.clear,
    };
    expect(RoadFloodRules.nearFloodIds([a, nearB, farC], classes), {'a'});
  });

  test('isFlooded is true for mild and severe only', () {
    expect(RoadFloodClass.noData.isFlooded, isFalse);
    expect(RoadFloodClass.clear.isFlooded, isFalse);
    expect(RoadFloodClass.mild.isFlooded, isTrue);
    expect(RoadFloodClass.severe.isFlooded, isTrue);
  });
}
