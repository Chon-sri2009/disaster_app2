import 'dart:math';

import 'package:disaster_app2/data/demo_roads.dart';
import 'package:disaster_app2/models/road_flood.dart';
import 'package:disaster_app2/services/road_flood_demo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('demo roads: about a dozen, unique ids, 2+ vertices each', () {
    final roads = DemoRoads.segments;
    expect(roads.length, inInclusiveRange(10, 14));
    expect({for (final r in roads) r.id}.length, roads.length);
    for (final r in roads) {
      expect(r.points.length, greaterThanOrEqualTo(2));
    }
  });

  test('nothing is generated before start', () {
    final d = RoadFloodDemo(segments: DemoRoads.segments, random: Random(1));
    expect(d.classes, isEmpty);
    d.dispose();
  });

  test('start generates a class for every segment at once', () {
    final d = RoadFloodDemo(segments: DemoRoads.segments, random: Random(1))
      ..start();
    expect(d.classes.keys.toSet(), {for (final r in DemoRoads.segments) r.id});
    d.dispose();
  });

  test('classOf falls back to noData, never clear', () {
    final d = RoadFloodDemo(segments: DemoRoads.segments, random: Random(1));
    expect(d.classOf('unknown'), RoadFloodClass.noData);
    d.dispose();
  });

  test('tick draws again and notifies', () {
    final d = RoadFloodDemo(segments: DemoRoads.segments, random: Random(7))
      ..start();
    final first = d.classes.toString();
    var calls = 0;
    d.addListener(() => calls++);
    var changed = false;
    for (var i = 0; i < 5; i++) {
      d.tick();
      if (d.classes.toString() != first) changed = true;
    }
    expect(calls, 5);
    expect(changed, isTrue);
    d.dispose();
  });

  test('all four classes can occur', () {
    final d = RoadFloodDemo(segments: DemoRoads.segments, random: Random(3))
      ..start();
    final seen = <RoadFloodClass>{...d.classes.values};
    for (var i = 0; i < 40; i++) {
      d.tick();
      seen.addAll(d.classes.values);
    }
    expect(seen, RoadFloodClass.values.toSet());
    d.dispose();
  });

  testWidgets('the timer ticks once per period (default 1 minute)', (
    tester,
  ) async {
    final d = RoadFloodDemo(segments: DemoRoads.segments, random: Random(5))
      ..start();
    expect(d.period, const Duration(minutes: 1));
    var calls = 0;
    d.addListener(() => calls++);
    await tester.pump(const Duration(seconds: 59));
    expect(calls, 0);
    await tester.pump(const Duration(seconds: 2));
    expect(calls, 1);
    await tester.pump(const Duration(minutes: 1));
    expect(calls, 2);
    d.dispose();
  });

  testWidgets('dispose cancels the timer; a late tick does not notify', (
    tester,
  ) async {
    final d = RoadFloodDemo(
      segments: DemoRoads.segments,
      random: Random(5),
      period: const Duration(seconds: 10),
    )..start();
    d.dispose();
    d.tick();
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('start twice keeps one timer', (tester) async {
    final d = RoadFloodDemo(
      segments: DemoRoads.segments,
      random: Random(5),
      period: const Duration(seconds: 10),
    )..start();
    d.start();
    var calls = 0;
    d.addListener(() => calls++);
    await tester.pump(const Duration(seconds: 10));
    expect(calls, 1);
    d.dispose();
  });
}
