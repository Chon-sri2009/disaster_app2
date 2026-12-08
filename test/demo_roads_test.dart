import 'package:disaster_app2/models/demo_road_station.dart';
import 'package:disaster_app2/models/road_flood.dart';
import 'package:disaster_app2/screens/map_screen.dart';
import 'package:disaster_app2/services/demo_roads_service.dart';
import 'package:disaster_app2/services/sensor_service.dart';
import 'package:disaster_app2/services/storage_service.dart';
import 'package:disaster_app2/theme/app_theme.dart';
import 'package:disaster_app2/theme/app_tokens.dart';
import 'package:disaster_app2/widgets/road_flood_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

// DEMO road list (owner's simulated BMA stations, by name). It must exist only in demo mode,
// refuse any feed that is not marked demo, and show icon + word + name per row.

const _feed =
    '{"demo":true,"roads":['
    '{"road":"ถนนอ่อนนุช","station":"ถ.อ่อนนุช (ซ.59)","level":"mild"},'
    '{"road":"Road B","station":"B (x)","level":"severe"},'
    '{"road":"Road C","station":"C","level":"clear"},'
    '{"road":"Road D","station":"D","level":"weird"}]}';

DemoRoadsService _service(Future<String> Function(Uri) fetch) =>
    DemoRoadsService(url: 'https://example.invalid/demo-roads', fetcher: fetch);

Future<void> _pump(
  WidgetTester tester, {
  required SensorService sensors,
  DemoRoadsService? demoRoads,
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
        data: MediaQueryData(size: size)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: MapScreen(
            storage: storage,
            sensors: sensors,
            demoRoads: demoRoads,
            loadMap: loadMap ?? ({required bool thai}) => neverLoadMap(),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

// Pins near the map's start centre (flutter_map only builds markers in view). "No Point" has none.
const _pinFeed =
    '{"demo":true,"roads":['
    '{"road":"Road S","station":"S1","level":"severe","point":[100.5018,13.7563]},'
    '{"road":"Road C","station":"C1","level":"clear","point":[100.5060,13.7563]},'
    '{"road":"Road M","station":"M1","level":"mild","point":[100.4980,13.7563]},'
    '{"road":"No Point","station":"N1","level":"severe"}]}';

Finder _pin(String road, String station) =>
    find.byKey(ValueKey('demo-station-pin-$road-$station'));

RoadFloodClass _drawn(WidgetTester tester, String road, String station) => tester
    .widget<RoadDisc>(
      find.descendant(
        of: _pin(road, station),
        matching: find.byType(RoadDisc),
      ),
    )
    .style
    .cls;

// The desktop map path draws the markers without tiles (see road_flood_map_test).
Future<void> _pumpPins(
  WidgetTester tester,
  SensorService sensors,
  DemoRoadsService svc, {
  String lang = 'en',
  double scale = 1.0,
  Size size = const Size(1000, 700),
}) async {
  await _pump(
    tester,
    sensors: sensors,
    demoRoads: svc,
    lang: lang,
    scale: scale,
    size: size,
    loadMap: ({required bool thai}) async => '/nonexistent/style.json',
  );
  // The loading cover lifts by its 8 s guard timer; only then can pins be tapped.
  await tester.pump(const Duration(seconds: 9));
}

Future<void> _end(
  WidgetTester tester,
  SensorService sensors,
  DemoRoadsService svc,
) async {
  await tester.pumpWidget(const SizedBox());
  svc.dispose();
  sensors.dispose();
}

void _pinTests() {
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);

  test('point is [lon, lat]; anything odd means no position', () {
    DemoRoadStation parse(Object? point) => DemoRoadStation.tryParse({
      'road': 'r',
      'station': 's',
      'level': 'mild',
      'point': ?point,
    })!;
    final ok = parse([100.5, 13.75]).point!;
    expect((ok.latitude, ok.longitude), (13.75, 100.5));
    for (final bad in <Object?>[
      null,
      'x',
      <Object>[],
      [100.5],
      [100.5, 13.75, 1],
      ['100.5', '13.75'],
      [13.75, 100.5], // swapped
      [0, 0],
      [98.9, 18.8], // Chiang Mai: outside the Bangkok box
      [double.nan, 13.75],
      [100.5, double.infinity],
    ]) {
      expect(parse(bad).point, isNull, reason: '$bad');
    }
  });

  testWidgets('a pin per positioned station: 48 dp, word, road, DEMO text', (
    tester,
  ) async {
    final sensors = SensorService();
    final svc = _service((_) async => _pinFeed);
    await svc.refresh();
    await _pumpPins(tester, sensors, svc);
    expect(_pin('Road S', 'S1'), findsOneWidget);
    expect(_pin('Road C', 'C1'), findsOneWidget);
    expect(_pin('No Point', 'N1'), findsNothing);
    expect(_drawn(tester, 'Road S', 'S1'), RoadFloodClass.severe);
    expect(_drawn(tester, 'Road C', 'C1'), RoadFloodClass.clear);
    expect(
      tester.getSize(_pin('Road S', 'S1')).shortestSide,
      greaterThanOrEqualTo(AppSize.tapTarget - 0.01),
    );
    expect(
      find.bySemanticsLabel(RegExp('Severe flooding, Road S, S1')),
      findsOneWidget,
    );
    expect(find.byType(RoadDemoBanner), findsOneWidget);
    expect(find.byKey(const ValueKey('map-demo-replay')), findsNothing);
    expect(find.byKey(const ValueKey('map-demo-failed')), findsNothing);
    await tester.tap(_pin('Road S', 'S1'));
    await tester.pump();
    final tapped = find.descendant(
      of: find.byType(SnackBar),
      matching: find.textContaining('Severe flooding, Road S, S1'),
    );
    expect(tapped, findsOneWidget);
    expect(
      tester.widget<Text>(tapped).data,
      contains('DEMO: sample road data, not real'),
    );
    await _end(tester, sensors, svc);
  }, variant: windows);

  testWidgets('severe is drawn last, so it is on top', (tester) async {
    final sensors = SensorService();
    final svc = _service((_) async => _pinFeed);
    await svc.refresh();
    await _pumpPins(tester, sensors, svc);
    final order = [
      for (final e in find.byType(GestureDetector).evaluate())
        if (e.widget.key case ValueKey<String>(:final value)
            when value.startsWith('demo-station-pin-'))
          value,
    ];
    expect(order, [
      'demo-station-pin-Road C-C1',
      'demo-station-pin-Road M-M1',
      'demo-station-pin-Road S-S1',
    ]);
    await _end(tester, sensors, svc);
  }, variant: windows);

  testWidgets('two stations with the same names get different keys', (
    tester,
  ) async {
    final sensors = SensorService();
    final svc = _service(
      (_) async =>
          '{"demo":true,"roads":['
          '{"road":"R","station":"S","level":"mild","point":[100.5018,13.7563]},'
          '{"road":"R","station":"S","level":"mild","point":[100.5060,13.7563]}]}',
    );
    await svc.refresh();
    await _pumpPins(tester, sensors, svc);
    expect(_pin('R', 'S'), findsOneWidget);
    expect(find.byKey(const ValueKey('demo-station-pin-R-S-2')), findsOneWidget);
    await _end(tester, sensors, svc);
  }, variant: windows);

  testWidgets('pins follow the service when it refreshes', (tester) async {
    final sensors = SensorService();
    var body = '{"demo":true,"roads":[]}';
    final svc = _service((_) async => body);
    await svc.refresh();
    await _pumpPins(tester, sensors, svc);
    expect(_pin('Road S', 'S1'), findsNothing);
    body = _pinFeed;
    await svc.refresh();
    await tester.pump();
    expect(_pin('Road S', 'S1'), findsOneWidget);
    await _end(tester, sensors, svc);
  }, variant: windows);

  testWidgets('unreachable server: last clear is drawn as no data, and says so', (
    tester,
  ) async {
    final sensors = SensorService();
    var ok = true;
    final svc = _service((_) async => ok ? _pinFeed : throw Exception('down'));
    await svc.refresh();
    await _pumpPins(tester, sensors, svc);
    ok = false;
    await svc.refresh();
    await tester.pump();
    expect(_drawn(tester, 'Road C', 'C1'), RoadFloodClass.noData);
    expect(_drawn(tester, 'Road M', 'M1'), RoadFloodClass.mild);
    expect(_drawn(tester, 'Road S', 'S1'), RoadFloodClass.severe);
    expect(find.bySemanticsLabel(RegExp('Clear, Road C')), findsNothing);
    const line = 'Cannot reach the demo server. This list may be old.';
    expect(find.byKey(const ValueKey('map-demo-failed')), findsOneWidget);
    expect(find.text(line), findsOneWidget);
    await tester.tap(_pin('Road C', 'C1'));
    await tester.pump();
    final tapped = find.descendant(
      of: find.byType(SnackBar),
      matching: find.textContaining('No data, Road C, C1'),
    );
    expect(tester.widget<Text>(tapped).data, contains(line));
    await _end(tester, sensors, svc);
  }, variant: windows);

  testWidgets('a replay is labelled on the map itself and in the tap text', (
    tester,
  ) async {
    final sensors = SensorService();
    final svc = _service(
      (_) async => _pinFeed.replaceFirst(
        '"demo":true,',
        '"demo":true,"replayAt":"2025-05-10T12:00:00+00:00",',
      ),
    );
    await svc.refresh();
    await _pumpPins(tester, sensors, svc);
    // On the map, without a tap and without opening the list tab.
    final note = find.descendant(
      of: find.byKey(const ValueKey('map-demo-replay')),
      matching: find.textContaining('Past readings, not now: '),
    );
    expect(tester.widget<Text>(note).data, contains('2025'));
    expect(find.byType(RoadDemoBanner), findsOneWidget);
    await tester.tap(_pin('Road S', 'S1'));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.textContaining('Past readings, not now: '),
      ),
      findsOneWidget,
    );
    await _end(tester, sensors, svc);
  }, variant: windows);

  testWidgets('Thai at 1.5x: both map notes fit on a phone', (tester) async {
    final sensors = SensorService();
    var ok = true;
    final svc = _service(
      (_) async => ok
          ? _pinFeed.replaceFirst(
              '"demo":true,',
              '"demo":true,"replayAt":"2025-05-10T12:00:00+00:00",',
            )
          : throw Exception('down'),
    );
    await svc.refresh();
    ok = false;
    await svc.refresh();
    await _pumpPins(
      tester,
      sensors,
      svc,
      lang: 'th',
      scale: 1.5,
      size: const Size(390, 844),
    );
    expect(find.byKey(const ValueKey('map-demo-replay')), findsOneWidget);
    expect(find.byKey(const ValueKey('map-demo-failed')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _end(tester, sensors, svc);
  }, variant: windows);

  fm.MapController camera(WidgetTester tester) =>
      tester.widget<fm.FlutterMap>(find.byType(fm.FlutterMap)).mapController!;

  testWidgets('the first fit keeps every marker above the map notes', (
    tester,
  ) async {
    final sensors = SensorService();
    var ok = true;
    final svc = _service((_) async => ok ? _pinFeed : throw Exception('down'));
    await svc.refresh();
    ok = false;
    await svc.refresh(); // the notes are tall from the start
    await _pumpPins(tester, sensors, svc);
    final overlay = tester.getTopLeft(find.byKey(const ValueKey('road-legend')));
    for (final e
        in find.bySemanticsLabel(RegExp('^Sensor station:')).evaluate()) {
      final box = e.renderObject! as RenderBox;
      expect(
        box.localToGlobal(box.size.center(Offset.zero)).dy,
        lessThan(overlay.dy),
      );
    }
    await _end(tester, sensors, svc);
  }, variant: windows);

  testWidgets('a failed then recovered poll leaves the camera where it was', (
    tester,
  ) async {
    final sensors = SensorService();
    var ok = true;
    final svc = _service((_) async => ok ? _pinFeed : throw Exception('down'));
    await svc.refresh();
    await _pumpPins(tester, sensors, svc);
    camera(tester).move(const LatLng(13.80, 100.60), 13);
    await tester.pump();

    Future<void> poll(bool works) async {
      ok = works;
      await svc.refresh();
      // The note appears, is measured, and anything that follows from that has run.
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final c = camera(tester).camera;
      expect(c.center, const LatLng(13.80, 100.60), reason: 'works: $works');
      expect(c.zoom, 13);
    }

    await poll(false);
    expect(find.byKey(const ValueKey('map-demo-failed')), findsOneWidget);
    await poll(true);
    expect(find.byKey(const ValueKey('map-demo-failed')), findsNothing);
    await _end(tester, sensors, svc);
  }, variant: windows);

  testWidgets('no station pins or notes outside demo mode', (tester) async {
    final sensors = SensorService(
      snapshotUrl: 'https://example.invalid/snapshot',
      fetcher: (_) async => '{"stations":[]}',
      clock: () => DateTime.utc(2026, 11, 23),
    );
    final svc = _service(
      (_) async => _pinFeed.replaceFirst(
        '"demo":true,',
        '"demo":true,"replayAt":"2025-05-10T12:00:00+00:00",',
      ),
    );
    await svc.refresh();
    await _pumpPins(tester, sensors, svc);
    // The map did draw its markers, so this is not passing on an empty map.
    expect(find.bySemanticsLabel(RegExp('^Sensor station:')), findsWidgets);
    expect(_pin('Road S', 'S1'), findsNothing);
    expect(find.byKey(const ValueKey('map-demo-replay')), findsNothing);
    await _end(tester, sensors, svc);
  }, variant: windows);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  group('station pins', _pinTests);

  group('DemoRoadsService', () {
    test('parses known levels, skips unknown ones', () async {
      final s = _service((_) async => _feed);
      await s.refresh();
      expect(s.failed, isFalse);
      expect(s.roads.map((r) => r.road), ['ถนนอ่อนนุช', 'Road B', 'Road C']);
      expect(s.roads[0].level, RoadFloodClass.mild);
      s.dispose();
    });

    test('a feed not marked demo is refused', () async {
      final s = _service((_) async => '{"roads":[]}');
      await s.refresh();
      expect(s.failed, isTrue);
      expect(s.loaded, isFalse);
      s.dispose();
    });

    test('failure keeps the last list and says so', () async {
      var ok = true;
      final s = _service((_) async => ok ? _feed : throw Exception('down'));
      await s.refresh();
      ok = false;
      await s.refresh();
      expect(s.failed, isTrue);
      expect(s.roads, hasLength(3));
      s.dispose();
    });

    test('http (not https) is never fetched', () async {
      var calls = 0;
      final s = DemoRoadsService(
        url: 'http://example.invalid/demo-roads',
        fetcher: (_) async {
          calls++;
          return _feed;
        },
      );
      s.start();
      await s.refresh();
      expect(calls, 0);
      expect(s.isLive, isFalse);
      s.dispose();
    });
  });

  testWidgets('a replay of past readings says so, with its date', (
    tester,
  ) async {
    final sensors = SensorService();
    var body = _feed.replaceFirst(
      '"demo":true,',
      '"demo":true,"replayAt":"2025-05-10T12:00:00+00:00",',
    );
    final svc = _service((_) async => body);
    await svc.refresh();
    expect(svc.replayAt, DateTime.utc(2025, 5, 10, 12));
    await _pump(tester, sensors: sensors, demoRoads: svc);
    await tester.tap(find.byKey(const ValueKey('map-tab-demo-roads')));
    await tester.pump();
    final line = tester.widget<Text>(
      find.byKey(const ValueKey('demo-roads-replay')),
    );
    expect(line.data, startsWith('Past readings, not now: '));
    expect(line.data, contains('2025'));
    body = _feed;
    await svc.refresh();
    await tester.pump();
    expect(find.byKey(const ValueKey('demo-roads-replay')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    svc.dispose();
    sensors.dispose();
  });

  testWidgets('demo mode: third tab lists roads with icon, word and name', (
    tester,
  ) async {
    final sensors = SensorService();
    final svc = _service((_) async => _feed);
    await svc.refresh();
    await _pump(tester, sensors: sensors, demoRoads: svc);
    await tester.tap(find.byKey(const ValueKey('map-tab-demo-roads')));
    await tester.pump();
    expect(find.text('Simulated flooded roads (3)'), findsOneWidget);
    expect(find.text('DEMO: sample road data, not real'), findsWidgets);
    expect(find.text('Severe flooding'), findsOneWidget);
    expect(find.text('Mild flooding'), findsOneWidget);
    expect(find.text('Clear'), findsOneWidget);
    expect(find.text('Road B'), findsOneWidget);
    // Worst first.
    expect(
      tester.getTopLeft(find.text('Road B')).dy,
      lessThan(tester.getTopLeft(find.text('ถนนอ่อนนุช')).dy),
    );
    await tester.pumpWidget(const SizedBox());
    svc.dispose();
    sensors.dispose();
  });

  testWidgets('unreachable server: the list never says Clear', (tester) async {
    final sensors = SensorService();
    var ok = true;
    final svc = _service((_) async => ok ? _feed : throw Exception('down'));
    await svc.refresh();
    await _pump(tester, sensors: sensors, demoRoads: svc);
    await tester.tap(find.byKey(const ValueKey('map-tab-demo-roads')));
    await tester.pump();
    expect(find.text('Clear'), findsOneWidget);
    ok = false;
    await svc.refresh();
    await tester.pump();
    expect(find.text('Clear'), findsNothing);
    expect(find.text('No data'), findsOneWidget);
    expect(find.bySemanticsLabel('No data, Road C, C'), findsOneWidget);
    // Flooding last seen stays.
    expect(find.text('Severe flooding'), findsOneWidget);
    expect(find.text('Mild flooding'), findsOneWidget);
    ok = true;
    await svc.refresh();
    await tester.pump();
    expect(find.text('Clear'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    svc.dispose();
    sensors.dispose();
  });

  testWidgets('empty list and unreachable server are plain words', (
    tester,
  ) async {
    final sensors = SensorService();
    final svc = _service((_) async => '{"demo":true,"roads":[]}');
    await svc.refresh();
    await _pump(tester, sensors: sensors, demoRoads: svc);
    await tester.tap(find.byKey(const ValueKey('map-tab-demo-roads')));
    await tester.pump();
    expect(find.byKey(const ValueKey('demo-roads-empty')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    svc.dispose();
    sensors.dispose();
  });

  testWidgets('Thai at 1.5x does not overflow', (tester) async {
    final sensors = SensorService();
    final svc = _service((_) async => _feed);
    await svc.refresh();
    await _pump(
      tester,
      sensors: sensors,
      demoRoads: svc,
      lang: 'th',
      scale: 1.5,
    );
    await tester.tap(find.byKey(const ValueKey('map-tab-demo-roads')));
    await tester.pump();
    expect(find.text('ถนนที่จำลองน้ำท่วม (3)'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    svc.dispose();
    sensors.dispose();
  });

  testWidgets('a live (non-demo) build never shows the tab', (tester) async {
    final sensors = SensorService(
      snapshotUrl: 'https://example.invalid/snapshot',
      fetcher: (_) async => '{"stations":[]}',
      clock: () => DateTime.utc(2026, 11, 23),
    );
    final svc = _service((_) async => _feed);
    await _pump(tester, sensors: sensors, demoRoads: svc);
    expect(find.byKey(const ValueKey('map-tab-demo-roads')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    svc.dispose();
    sensors.dispose();
  });
}
