import 'package:disaster_app2/models/road_flood.dart';
import 'package:disaster_app2/screens/map_screen.dart';
import 'package:disaster_app2/services/demo_roads_service.dart';
import 'package:disaster_app2/services/sensor_service.dart';
import 'package:disaster_app2/services/storage_service.dart';
import 'package:disaster_app2/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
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
}) async {
  const size = Size(390, 844);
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
        data: const MediaQueryData(size: size)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: MapScreen(
            storage: storage,
            sensors: sensors,
            demoRoads: demoRoads,
            loadMap: ({required bool thai}) => neverLoadMap(),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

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
