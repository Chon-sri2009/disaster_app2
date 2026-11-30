import 'package:disaster_app2/l10n/app_lang.dart';
import 'package:disaster_app2/main.dart';
import 'package:disaster_app2/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

// MH-37: the first-run flow (language, then what the app is and is not), shown once.
const _next = ValueKey('first-run-next');
const _skip = ValueKey('first-run-skip');
const _back = ValueKey('first-run-back');

Future<StorageService> _open(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  Size size = const Size(360, 640),
  double scale = 1.0,
  bool dark = false,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  tester.platformDispatcher.platformBrightnessTestValue = dark
      ? Brightness.dark
      : Brightness.light;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  SharedPreferences.setMockInitialValues(prefs);
  final storage = await StorageService.create();
  await tester.pumpWidget(
    DisasterApp(storage: storage, loadMap: failingLoadMap),
  );
  await tester.pump();
  return storage;
}

void main() {
  testWidgets('flow shows on first run, language step first', (tester) async {
    final storage = await _open(tester);
    expect(storage.firstRunDone, isFalse);
    expect(find.byKey(_next), findsOneWidget);
    expect(find.text('ภาษาไทย'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.byKey(_back), findsNothing);
    expect(find.text('หน้าแรก'), findsNothing);
  });

  testWidgets('Skip opens the app and is remembered', (tester) async {
    final storage = await _open(tester);
    await tester.tap(find.byKey(_skip));
    await tester.pumpAndSettle();
    expect(storage.firstRunDone, isTrue);
    expect(find.byKey(_next), findsNothing);
    expect(find.text('หน้าแรก'), findsWidgets);

    // A new start with the saved flag goes straight to the app.
    await tester.pumpWidget(const SizedBox());
    final again = await StorageService.create();
    await tester.pumpWidget(
      DisasterApp(storage: again, loadMap: failingLoadMap),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(_next), findsNothing);
    expect(find.text('หน้าแรก'), findsWidgets);
  });

  testWidgets('flag already true: no flow', (tester) async {
    await _open(tester, prefs: {'first_run_done': true});
    await tester.pumpAndSettle();
    expect(find.byKey(_next), findsNothing);
    expect(find.text('หน้าแรก'), findsWidgets);
  });

  testWidgets('Next goes language -> about -> app; Back returns', (
    tester,
  ) async {
    final storage = await _open(tester);
    await tester.tap(find.byKey(_next));
    await tester.pumpAndSettle();
    expect(find.byKey(_back), findsOneWidget);
    expect(find.text('ภาษาไทย'), findsNothing);
    expect(find.textContaining('ไม่ใช่ประกาศ'), findsWidgets);

    await tester.tap(find.byKey(_back));
    await tester.pumpAndSettle();
    expect(find.text('ภาษาไทย'), findsOneWidget);

    await tester.tap(find.byKey(_next));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_next));
    await tester.pumpAndSettle();
    expect(storage.firstRunDone, isTrue);
    expect(find.byKey(_next), findsNothing);
    expect(find.text('หน้าแรก'), findsWidgets);
  });

  testWidgets('choosing English switches the language at once', (tester) async {
    final storage = await _open(tester);
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(storage.language, AppLang.en);
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
  });

  testWidgets('step is announced as "1 of 2"', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester);
    expect(find.bySemanticsLabel('ขั้นที่ 1 จาก 2'), findsOneWidget);
    await tester.tap(find.byKey(_next));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('ขั้นที่ 2 จาก 2'), findsOneWidget);
    handle.dispose();
  });

  for (final lang in ['th', 'en']) {
    for (final dark in [false, true]) {
      testWidgets(
        '1.5x text at 360x640 does not overflow ($lang, dark=$dark)',
        (tester) async {
          final storage = await _open(tester, scale: 1.5, dark: dark);
          if (lang == 'en') await storage.setLanguage(AppLang.en);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          // Buttons stay on screen (pinned), even though the body can scroll.
          final size = tester.view.physicalSize;
          expect(
            tester.getBottomLeft(find.byKey(_next)).dy,
            lessThanOrEqualTo(size.height),
          );
          await tester.tap(find.byKey(_next));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            tester.getBottomLeft(find.byKey(_next)).dy,
            lessThanOrEqualTo(size.height),
          );
          expect(
            tester.getSize(find.byKey(_next)).height,
            greaterThanOrEqualTo(48),
          );
        },
      );
    }
  }
}
