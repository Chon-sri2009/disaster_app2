import 'dart:math';

import 'package:disaster_app2/models/road_flood.dart';
import 'package:disaster_app2/screens/map_screen.dart';
import 'package:disaster_app2/services/road_flood_demo.dart';
import 'package:disaster_app2/services/road_flood_rules.dart';
import 'package:disaster_app2/services/sensor_service.dart';
import 'package:disaster_app2/services/storage_service.dart';
import 'package:disaster_app2/theme/app_theme.dart';
import 'package:disaster_app2/theme/app_tokens.dart';
import 'package:disaster_app2/widgets/road_flood_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

// M-2: the DEMO road-flood layer on the Map tab. It must exist only in demo mode, say DEMO on
// screen, and show icon + word for every class.

// Returns the given class indexes in order (RoadFloodClass.values order), then repeats the last.
class _Fixed implements Random {
  _Fixed(this.values);
  final List<int> values;
  var _i = 0;
  @override
  int nextInt(int max) => values[min(_i++, values.length - 1)];
  @override
  bool nextBool() => false;
  @override
  double nextDouble() => 0;
}

RoadSegment _road(String id, double lat) => RoadSegment(
  id: id,
  name: 'Road $id',
  nameTh: 'ถนน $id',
  points: [LatLng(lat, 100.5), LatLng(lat + 0.0005, 100.5)],
);

Future<void> _pump(
  WidgetTester tester, {
  required SensorService sensors,
  RoadFloodDemo? roads,
  String lang = 'en',
  double scale = 1.0,
  Size size = const Size(390, 844),
  Future<String> Function({required bool thai})? loadMap,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final storage = await StorageService.create();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      locale: Locale(lang),
      supportedLocales: const [Locale('th'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: MapScreen(
            storage: storage,
            sensors: sensors,
            roadFlood: roads,
            loadMap: loadMap ?? ({required bool thai}) => neverLoadMap(),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

// The legend starts as its title row only (it must not hide the map); open it to read the rows.
Future<void> _openLegend(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('road-legend-toggle')));
  await tester.pump();
}

// Removes the screen so its timers stop before the test ends.
Future<void> _teardown(WidgetTester tester, SensorService sensors) async {
  await tester.pumpWidget(const SizedBox());
  sensors.dispose();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  testWidgets('demo mode: banner and a 4-row legend with icon and word', (
    tester,
  ) async {
    final sensors = SensorService();
    expect(sensors.isDemo, isTrue);
    await _pump(tester, sensors: sensors);
    expect(find.text('DEMO: sample road data, not real'), findsOneWidget);
    await _openLegend(tester);
    for (final c in RoadFloodClass.values) {
      final row = find.byKey(ValueKey('road-legend-${c.name}'));
      expect(row, findsOneWidget);
      expect(
        find.descendant(
          of: row,
          matching: find.byIcon(roadStyleOf(AppTokens.light, c).icon),
        ),
        findsOneWidget,
        reason: 'icon for ${c.name}',
      );
    }
    expect(find.text('No data'), findsOneWidget);
    expect(find.text('Clear'), findsOneWidget);
    expect(find.text('Mild flooding'), findsOneWidget);
    expect(find.text('Severe flooding'), findsOneWidget);
    await _teardown(tester, sensors);
  });

  testWidgets('Thai first: banner and words are Thai, no overflow at 1.5x', (
    tester,
  ) async {
    final sensors = SensorService();
    await _pump(tester, sensors: sensors, lang: 'th', scale: 1.5);
    expect(
      find.text('ตัวอย่าง: ข้อมูลถนนจำลอง ไม่ใช่ข้อมูลจริง'),
      findsOneWidget,
    );
    await _openLegend(tester);
    expect(find.text('ไม่มีข้อมูล'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _teardown(tester, sensors);
  });

  testWidgets('a non-demo SensorService yields no road layer at all', (
    tester,
  ) async {
    final sensors = SensorService(
      snapshotUrl: 'https://example.invalid/snapshot',
      fetcher: (_) async => '{"stations":[]}',
      clock: () => DateTime.utc(2026, 11, 23),
    );
    expect(sensors.isLive, isTrue);
    expect(sensors.isDemo, isFalse);
    // Even an injected generator is ignored when the sensors are not in demo mode.
    final injected = RoadFloodDemo(segments: [_road('x', 13.75)]);
    await _pump(tester, sensors: sensors, roads: injected);
    expect(find.byKey(const ValueKey('road-demo-banner')), findsNothing);
    expect(find.byKey(const ValueKey('road-legend')), findsNothing);
    expect(find.byType(RoadLegend), findsNothing);
    expect(find.text('DEMO: sample road data, not real'), findsNothing);
    // The generator was never started.
    expect(injected.classes, isEmpty);
    await _teardown(tester, sensors);
    injected.dispose();
  });

  testWidgets('the screen starts one generator in demo mode and stops it', (
    tester,
  ) async {
    final sensors = SensorService();
    final roads = RoadFloodDemo(
      segments: [_road('a', 13.75)],
      random: _Fixed([1]),
    );
    await _pump(tester, sensors: sensors, roads: roads);
    expect(roads.classes, {'a': RoadFloodClass.clear});
    await _teardown(tester, sensors);
    roads.dispose();
  });

  testWidgets(
    'markers: 48 dp tap area, word on tap, DRAFT notice only near flood',
    (tester) async {
      // Desktop path draws the markers without tiles; the style file does not exist, which only
      // leaves the base map empty.
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final sensors = SensorService();
      // clear, severe, clear (far from the others), noData.
      final roads = RoadFloodDemo(
        segments: [
          _road('a', 13.7500),
          _road('b', 13.7520),
          _road('c', 13.7580),
          _road('d', 13.7640),
        ],
        random: _Fixed([1, 3, 1, 0]),
      );
      await _pump(
        tester,
        sensors: sensors,
        roads: roads,
        size: const Size(1000, 700),
        loadMap: ({required bool thai}) async => '/nonexistent/style.json',
      );
      // No style file, so the map never reports it has drawn: the loading cover lifts by its
      // guard timer (8 s), and only then can the pins be tapped.
      await tester.pump(const Duration(seconds: 9));

      final pinA = find.byKey(const ValueKey('road-pin-a'));
      expect(pinA, findsOneWidget);
      final box = tester.getSize(
        find.ancestor(of: pinA, matching: find.byType(Semantics)).first,
      );
      expect(box.shortestSide, greaterThanOrEqualTo(AppSize.tapTarget - 0.01));

      await tester.tap(pinA);
      await tester.pump();
      expect(find.textContaining('Road a: Clear'), findsOneWidget);
      // The always-on notice plus the pin's own tap text.
      expect(
        find.textContaining(
          'Flooding nearby: stock up on food and avoid the area.',
        ),
        findsNWidgets(2),
      );

      // Clear but 600 m from the flood: no notice. No data never counts as flood.
      ScaffoldMessenger.of(tester.element(pinA)).clearSnackBars();
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('road-pin-c')));
      await tester.pump();
      expect(find.textContaining('Road c: Clear'), findsOneWidget);
      // Only the always-on notice remains (road a is still near flood), not the pin text.
      expect(find.textContaining('Flooding nearby'), findsOneWidget);

      // A flooded road says its own word and carries no notice.
      ScaffoldMessenger.of(tester.element(pinA)).clearSnackBars();
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('road-pin-b')));
      await tester.pump();
      expect(find.textContaining('Road b: Severe flooding'), findsOneWidget);
      expect(find.textContaining('Flooding nearby'), findsOneWidget);

      await _teardown(tester, sensors);
      debugDefaultTargetPlatformOverride = null;
      roads.dispose();
    },
  );

  const noticeEn = 'Flooding nearby: stock up on food and avoid the area.';
  const noticeTh = 'มีน้ำท่วมใกล้เคียง: ควรเตรียมอาหารไว้และเลี่ยงพื้นที่นั้น';

  testWidgets('near-flood notice shows under the DEMO banner, small, without a tap', (
    tester,
  ) async {
    final sensors = SensorService();
    // clear next to severe: near flood. Another clear road far away.
    final roads = RoadFloodDemo(
      segments: [_road('a', 13.7500), _road('b', 13.7520), _road('c', 13.7900)],
      random: _Fixed([1, 3, 1]),
    );
    await _pump(tester, sensors: sensors, roads: roads);
    final notice = find.byKey(const ValueKey('road-near-notice'));
    expect(notice, findsOneWidget);
    expect(find.text(noticeEn), findsOneWidget);
    expect(
      find.descendant(of: notice, matching: find.byType(Icon)),
      findsOneWidget,
    );
    final banner = tester.getRect(find.byType(RoadDemoBanner));
    expect(tester.getTopLeft(notice).dy, greaterThanOrEqualTo(banner.bottom));
    final style = tester.widget<Text>(find.text(noticeEn)).style;
    final size =
        style?.fontSize ??
        Theme.of(tester.element(notice)).textTheme.labelMedium!.fontSize!;
    // Owner exception 2026-12-06: small notice under the map (12 sp), below the 16 sp rule.
    expect(size, 12);
    expect(find.bySemanticsLabel(RegExp('Flooding nearby')), findsWidgets);
    await _teardown(tester, sensors);
    roads.dispose();
  });

  testWidgets('near-flood notice is hidden when no clear road is near flood', (
    tester,
  ) async {
    final sensors = SensorService();
    // Only a clear road far from the flood, and a no-data road beside the flood.
    final roads = RoadFloodDemo(
      segments: [_road('a', 13.7500), _road('b', 13.7900), _road('c', 13.7520)],
      random: _Fixed([3, 1, 0]),
    );
    await _pump(tester, sensors: sensors, roads: roads);
    expect(RoadFloodRules.nearFloodIds(roads.segments, roads.classes), isEmpty);
    expect(find.byKey(const ValueKey('road-near-notice')), findsNothing);
    expect(find.text(noticeEn), findsNothing);
    await _teardown(tester, sensors);
    roads.dispose();
  });

  testWidgets('near-flood notice is absent for a non-demo SensorService', (
    tester,
  ) async {
    final sensors = SensorService(
      snapshotUrl: 'https://example.invalid/snapshot',
      fetcher: (_) async => '{"stations":[]}',
      clock: () => DateTime.utc(2026, 11, 23),
    );
    final injected = RoadFloodDemo(
      segments: [_road('a', 13.7500), _road('b', 13.7520)],
      random: _Fixed([1, 3]),
    );
    await _pump(tester, sensors: sensors, roads: injected);
    expect(find.byKey(const ValueKey('road-near-notice')), findsNothing);
    expect(find.text(noticeEn), findsNothing);
    await _teardown(tester, sensors);
    injected.dispose();
  });

  testWidgets('Thai at 1.5x: notice and legend fit with no overflow', (
    tester,
  ) async {
    final sensors = SensorService();
    final roads = RoadFloodDemo(
      segments: [_road('a', 13.7500), _road('b', 13.7520)],
      random: _Fixed([1, 3]),
    );
    await _pump(tester, sensors: sensors, roads: roads, lang: 'th', scale: 1.5);
    await _openLegend(tester);
    expect(find.text(noticeTh), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _teardown(tester, sensors);
    roads.dispose();
  });

  testWidgets('legend: each row draws a line swatch and the title reads once', (
    tester,
  ) async {
    final sensors = SensorService();
    await _pump(tester, sensors: sensors);
    await _openLegend(tester);
    for (final c in RoadFloodClass.values) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey('road-legend-${c.name}')),
          matching: find.byKey(ValueKey('road-legend-swatch-${c.name}')),
        ),
        findsOneWidget,
        reason: 'swatch for ${c.name}',
      );
    }
    // The title text is excluded from semantics; the container label carries it once.
    final handle = tester.ensureSemantics();
    expect(find.bySemanticsLabel(RegExp('Road status')), findsOneWidget);
    handle.dispose();
    await _teardown(tester, sensors);
  });

  testWidgets('legend: icon, swatch and word columns line up (2x2 grid)', (
    tester,
  ) async {
    final sensors = SensorService();
    await _pump(tester, sensors: sensors);
    await _openLegend(tester);
    double wordX(RoadFloodClass c, String word) => tester
        .getTopLeft(
          find.descendant(
            of: find.byKey(ValueKey('road-legend-${c.name}')),
            matching: find.text(word),
          ),
        )
        .dx;
    final swatch = {
      for (final c in RoadFloodClass.values)
        c: tester.getSize(find.byKey(ValueKey('road-legend-swatch-${c.name}'))),
    };
    // Every swatch has the same fixed width.
    expect({for (final v in swatch.values) v.width}.length, 1);
    expect(swatch.values.first.width, AppSize.legendSwatch);
    // Same column in both rows of the grid: same word x.
    final x0 = wordX(RoadFloodClass.noData, 'No data');
    final x1 = wordX(RoadFloodClass.clear, 'Clear');
    final x2 = wordX(RoadFloodClass.mild, 'Mild flooding');
    final x3 = wordX(RoadFloodClass.severe, 'Severe flooding');
    expect(x2, x0);
    expect(x3, x1);
    expect(x1, greaterThan(x0));
    await _teardown(tester, sensors);
  });

  testWidgets('legend: collapsed on any map, 48 dp toggle opens all rows', (
    tester,
  ) async {
    final sensors = SensorService();
    await _pump(tester, sensors: sensors);
    final toggle = find.byKey(const ValueKey('road-legend-toggle'));
    expect(toggle, findsOneWidget);
    expect(
      tester.getSize(toggle).height,
      greaterThanOrEqualTo(AppSize.tapTarget),
    );
    expect(find.text('Road status (demo)'), findsOneWidget);
    for (final c in RoadFloodClass.values) {
      expect(find.byKey(ValueKey('road-legend-${c.name}')), findsNothing);
    }
    await tester.tap(toggle);
    await tester.pump();
    for (final c in RoadFloodClass.values) {
      final row = find.byKey(ValueKey('road-legend-${c.name}'));
      expect(row, findsOneWidget);
      expect(
        find.descendant(
          of: row,
          matching: find.byIcon(roadStyleOf(AppTokens.light, c).icon),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey('road-legend-swatch-${c.name}')),
        findsOneWidget,
      );
    }
    await tester.tap(toggle);
    await tester.pump();
    expect(find.byKey(const ValueKey('road-legend-clear')), findsNothing);
    await _teardown(tester, sensors);
  });

  testWidgets('Thai at 1.5x: banner and notice take at most 25% of the map', (
    tester,
  ) async {
    final sensors = SensorService();
    final roads = RoadFloodDemo(
      segments: [_road('a', 13.7500), _road('b', 13.7520)],
      random: _Fixed([1, 3]),
    );
    await _pump(tester, sensors: sensors, roads: roads, lang: 'th', scale: 1.5);
    final notice = tester.getRect(
      find.byKey(const ValueKey('road-near-notice')),
    );
    final banner = tester.getRect(find.byType(RoadDemoBanner));
    final used = notice.bottom - banner.top;
    // The whole Map tab (map area plus the shelter sheet), so the share of the visible map is higher.
    final mapHeight = tester.getSize(find.byType(MapScreen)).height;
    expect(used, lessThanOrEqualTo(mapHeight * 0.25));
    expect(tester.takeException(), isNull);
    await _teardown(tester, sensors);
    roads.dispose();
  });

  test('styles: no data is neutral grey, never the safe green', () {
    for (final t in [AppTokens.light, AppTokens.dark]) {
      final noData = roadStyleOf(t, RoadFloodClass.noData);
      expect(noData.color, t.mark);
      expect(noData.color, isNot(t.tier(AlertTier.safe).rule));
      expect(noData.icon, Icons.help_outline);
    }
  });

  test(
    'styles: every class differs in icon and in line style, not only colour',
    () {
      final t = AppTokens.light;
      final styles = [for (final c in RoadFloodClass.values) roadStyleOf(t, c)];
      expect({for (final s in styles) s.icon}.length, 4);
      expect({for (final s in styles) s.color}.length, 4);
      // Line style signature: width + dash + dot must be unique per class.
      expect({for (final s in styles) (s.width, s.dashed, s.dotted)}.length, 4);
      final severe = roadStyleOf(t, RoadFloodClass.severe);
      expect(
        styles.every((s) => s.width <= severe.width),
        isTrue,
        reason: 'severe is the thickest',
      );
      expect(roadStyleOf(t, RoadFloodClass.mild).dashed, isTrue);
    },
  );
}
