import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:disaster_app2/l10n/app_lang.dart';
import 'package:disaster_app2/models/damage_report.dart';
import 'package:disaster_app2/screens/report_detail_screen.dart';
import 'package:disaster_app2/screens/report_screen.dart';
import 'package:disaster_app2/services/location_service.dart';
import 'package:disaster_app2/services/storage_service.dart';
import 'package:disaster_app2/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

// A GPS that answers only when the test says so.
class _SlowLocation extends LocationService {
  _SlowLocation(super.storage) : super(lookup: _noAddress);

  static Future<String?> _noAddress(LatLng _, AppLang _) async => null;

  final answer = Completer<LocationResult>();

  @override
  Future<LocationResult> getCurrent() => answer.future;
}

void main() {
  // The audit (F4): a person must read "not sent" before saving, not only in the toast after.
  Future<void> pump(WidgetTester tester, Locale locale) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.create();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        locale: locale,
        supportedLocales: const [Locale('th'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(1.5),
          ),
          child: Scaffold(
            body: ReportScreen(
              storage: storage,
              location: LocationService(storage, lookup: (_, _) async => null),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('the note field is spoken with its label (text-field node)', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(tester, const Locale('en'));
    final field = find.byType(TextFormField).first;
    await tester.ensureVisible(field);
    await tester.pump();
    final node = tester.getSemantics(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );
    expect(node.flagsCollection.isTextField, isTrue);
    expect(node.label, contains('Note (optional)'));
    handle.dispose();
  });

  final cases = {
    'th': 'บันทึกในเครื่องนี้เท่านั้น ไม่มีใครได้รับแจ้ง',
    'en': 'Saved on this phone only. No one is told.',
  };
  for (final c in cases.entries) {
    testWidgets(
      'Report says "not sent" above Save before any save (${c.key})',
      (tester) async {
        await pump(tester, Locale(c.key));
        final save = find.byIcon(Icons.save);
        await tester.ensureVisible(save);
        await tester.pump();
        final line = find.text(c.value);
        expect(line, findsOneWidget);
        // Directly above the Save button, in the same form card.
        expect(
          tester.getBottomLeft(line).dy,
          lessThanOrEqualTo(tester.getTopLeft(save).dy),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  // --- Photos, saving, the detail page, sharing and deleting (MH-56) ---

  Future<void> show(
    WidgetTester tester,
    Widget home, {
    String lang = 'th',
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        locale: Locale(lang),
        supportedLocales: const [Locale('th'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        // Above the Navigator, so pushed pages and dialogs get the large text too.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: home,
      ),
    );
    await tester.pumpAndSettle();
  }

  Widget form(
    StorageService storage, {
    Future<String?> Function(ImageSource)? pick,
  }) => Scaffold(
    body: ReportScreen(
      storage: storage,
      location: LocationService(storage, lookup: (_, _) async => null),
      pickPhoto: pick,
    ),
  );

  Future<void> tapOn(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pump();
  }

  DamageReport saved({List<String> photos = const []}) => DamageReport(
    id: '1',
    category: 'damaged_building',
    note: 'ผนังร้าว',
    createdAt: DateTime.utc(2026, 12, 31, 18, 30),
    lat: 13.756331,
    lng: 100.501762,
    address: 'ถนนสุขุมวิท',
    photoPaths: photos,
  );

  Future<StorageService> withSaved({
    Future<bool> Function(String, String)? write,
  }) async {
    SharedPreferences.setMockInitialValues({
      'reports': jsonEncode([saved().toJson()]),
    });
    return StorageService.create(write: write);
  }

  const photoWords = {
    'th': (
      camera: 'ถ่ายรูป',
      gallery: 'คลังภาพ',
      remove: 'เอารูปออก',
      full: 'ครบ 5 รูปแล้ว',
    ),
    'en': (
      camera: 'Camera',
      gallery: 'Gallery',
      remove: 'Remove photo',
      full: '5 photos added, the most allowed',
    ),
  };
  for (final c in photoWords.entries) {
    final words = c.value;
    testWidgets('up to five photos, each removable before saving (${c.key})', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final sources = <ImageSource>[];
      final storage = await StorageService.create();
      await show(
        tester,
        form(
          storage,
          pick: (source) async {
            sources.add(source);
            return 'photo${sources.length}.jpg';
          },
        ),
        lang: c.key,
      );
      for (var i = 0; i < 5; i++) {
        await tapOn(tester, find.text(i.isEven ? words.camera : words.gallery));
      }
      expect(find.byTooltip(words.remove), findsNWidgets(5));
      expect(find.text(words.full), findsNWidgets(2));
      await tapOn(tester, find.text(words.camera));
      await tapOn(tester, find.text(words.gallery));
      expect(sources, hasLength(5), reason: 'a sixth is not asked for');
      expect(sources.toSet(), ImageSource.values.toSet());

      await tapOn(tester, find.byTooltip(words.remove).first);
      expect(find.byTooltip(words.remove), findsNWidgets(4));
      await tapOn(tester, find.text(words.camera));
      expect(sources, hasLength(6));
      expect(tester.takeException(), isNull);
    });
  }

  const failed = {
    'th': 'บันทึกไม่สำเร็จ สิ่งที่กรอกไว้ยังอยู่ ลองอีกครั้ง หรือเอารูปออก',
    'en':
        'Could not save. What you entered is still here. '
        'Try again, or remove a photo.',
  };
  for (final c in failed.entries) {
    testWidgets('a photo that cannot be copied keeps the form (${c.key})', (
      tester,
    ) async {
      final root = Directory.systemTemp.createTempSync('report_copy_ui');
      addTearDown(() => root.deleteSync(recursive: true));
      final good = File('${root.path}/good.jpg')..writeAsStringSync('x');
      final picks = [good.path, '${root.path}/gone.jpg'];
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.create(
        supportDir: () async => root,
        tempDir: () async => root,
      );
      await show(
        tester,
        form(storage, pick: (_) async => picks.removeAt(0)),
        lang: c.key,
      );
      final thai = c.key == 'th';
      await tapOn(tester, find.text(thai ? 'ไฟฟ้าดับ' : 'No power'));
      await tapOn(tester, find.text(thai ? 'ถ่ายรูป' : 'Camera'));
      await tapOn(tester, find.text(thai ? 'คลังภาพ' : 'Gallery'));
      final save = find.byIcon(Icons.save);
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      // Real file work, continued in the test's fake clock.
      for (var i = 0; i < 200 && find.text(c.value).evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }

      expect(find.text(c.value), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(
        find.byTooltip(thai ? 'เอารูปออก' : 'Remove photo'),
        findsNWidgets(2),
      );
      expect(storage.reports, isEmpty);
      expect(Directory('${root.path}/reports').listSync(), isEmpty);
      expect(good.existsSync(), isTrue);
    });

    for (final how in ['write refused']) {
      testWidgets('a failed save keeps the form: $how (${c.key})', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({});
        final storage = await StorageService.create(
          write: (_, _) async => false,
        );
        await show(tester, form(storage), lang: c.key);
        final thai = c.key == 'th';
        await tapOn(tester, find.text(thai ? 'ไฟฟ้าดับ' : 'No power'));
        await tester.enterText(find.byType(TextFormField).first, 'my note');
        // A focused field scrolls itself back into view and would move the next target away.
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tapOn(tester, find.byIcon(Icons.save));
        await tester.pumpAndSettle();

        expect(find.text(c.value), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing, reason: 'never "saved"');
        expect(find.text('my note'), findsOneWidget);
        expect(find.byIcon(Icons.check), findsOneWidget);
        expect(storage.reports, isEmpty);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a double tap on Save saves once', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final gate = Completer<bool>();
    var writes = 0;
    final storage = await StorageService.create(
      write: (_, _) {
        writes++;
        return gate.future;
      },
    );
    await show(tester, form(storage));
    await tapOn(tester, find.text('ไฟฟ้าดับ'));
    final save = find.byIcon(Icons.save);
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.tap(save, warnIfMissed: false);
    await tester.pump();
    await tester.tap(save, warnIfMissed: false);
    gate.complete(true);
    await tester.pumpAndSettle();
    expect(writes, 1);
    expect(storage.reports, hasLength(1));
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('Save waits for the location, which then goes on this report', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.create();
    final location = _SlowLocation(storage);
    await show(
      tester,
      Scaffold(
        body: ReportScreen(storage: storage, location: location),
      ),
      lang: 'en',
    );
    await tapOn(tester, find.text('No power'));
    await tapOn(tester, find.text('Add location'));
    final save = find.byIcon(Icons.save);
    await tester.ensureVisible(save);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(save, warnIfMissed: false);
    await tester.pump(const Duration(seconds: 1));
    expect(storage.reports, isEmpty);

    location.answer.complete(const LocationResult(point: LatLng(13.75, 100.5)));
    await tester.pumpAndSettle();
    await tapOn(tester, save);
    await tester.pumpAndSettle();
    expect(storage.reports.single.lat, 13.75);
  });

  for (final c in ['never answers', 'throws']) {
    testWidgets('Save is not stuck when the location $c', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.create();
      final location = _SlowLocation(storage);
      await show(
        tester,
        Scaffold(
          body: ReportScreen(storage: storage, location: location),
        ),
        lang: 'en',
      );
      await tapOn(tester, find.text('No power'));
      await tapOn(tester, find.text('Add location'));
      if (c == 'throws') {
        location.answer.completeError(Exception('no GPS'));
      } else {
        await tester.pump(const Duration(seconds: 61));
      }
      await tester.pumpAndSettle();
      expect(find.text('Add location'), findsOneWidget);
      await tapOn(tester, find.byIcon(Icons.save));
      await tester.pumpAndSettle();
      expect(storage.reports, hasLength(1));

      // An answer that arrives after all that must not fill the next report.
      if (c == 'never answers') {
        location.answer.complete(
          const LocationResult(point: LatLng(13.75, 100.5)),
        );
        await tester.pumpAndSettle();
        expect(find.text('Add location'), findsOneWidget);
        expect(find.text('Location added'), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a quick double tap opens one detail page', (tester) async {
    final storage = await withSaved();
    await show(tester, form(storage), lang: 'en');
    final row = find.textContaining('ถนนสุขุมวิท');
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    // Called directly: a screen reader or keyboard is not stopped by the route's own pointer
    // blocking, as a second finger tap is.
    final ink = tester.widget<InkWell>(
      find.ancestor(of: row, matching: find.byType(InkWell)),
    );
    ink.onTap!();
    ink.onTap!();
    await tester.pumpAndSettle();
    expect(
      find.byType(ReportDetailScreen, skipOffstage: false),
      findsOneWidget,
    );

    // And it can be opened again after going back.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapOn(tester, row);
    await tester.pumpAndSettle();
    expect(find.byType(ReportDetailScreen), findsOneWidget);
  });

  testWidgets('photos are decoded no larger than they are shown', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'reports': jsonEncode([
        saved(photos: ['/gone/a.jpg']).toJson(),
      ]),
    });
    final storage = await StorageService.create();
    int decodeWidth() {
      final image = tester.widget<Image>(find.byType(Image).last).image;
      expect(image, isA<ResizeImage>());
      return (image as ResizeImage).width!;
    }

    await show(tester, form(storage, pick: (_) async => '/gone/b.jpg'));
    // The saved list: a 56 dp square, cropped, so up to twice that.
    expect(decodeWidth(), lessThanOrEqualTo(112));
    await tapOn(tester, find.text('ถ่ายรูป'));
    await tester.pumpAndSettle();
    final preview = tester.widget<Image>(find.byType(Image).first).image;
    expect((preview as ResizeImage).width, lessThanOrEqualTo(320));

    await show(
      tester,
      ReportDetailScreen(storage: storage, report: storage.reports.single),
    );
    expect(decodeWidth(), 360);
  });

  const detail = {
    'th': (
      category: 'อาคารเสียหาย',
      date: '1 ม.ค. 2570 01:30',
      notTold: 'บันทึกในเครื่องนี้เท่านั้น ไม่มีใครได้รับแจ้ง',
      keep: 'ถ้าลบแอปหรือโทรศัพท์หาย รายงานจะหายด้วย กดแชร์เพื่อเก็บสำเนาไว้',
      share: 'แชร์',
      delete: 'ลบรายงาน',
      ask: 'ลบรายงานนี้?',
      warn: 'รายงานและรูปจะถูกลบจากเครื่องนี้ และกู้คืนไม่ได้',
      cancel: 'ยกเลิก',
      confirm: 'ลบ',
      shareFailed: 'แชร์ไม่สำเร็จ ลองอีกครั้ง',
      deleteFailed: 'ลบไม่สำเร็จ รายงานยังอยู่',
    ),
    'en': (
      category: 'Damaged building',
      date: '1 Jan 2027 01:30',
      notTold: 'Saved on this phone only. No one is told.',
      keep:
          'Removing the app or losing the phone loses your reports. '
          'Share a copy to keep.',
      share: 'Share',
      delete: 'Delete report',
      ask: 'Delete this report?',
      warn:
          'The report and its photos will be removed from this phone. '
          'This cannot be undone.',
      cancel: 'Cancel',
      confirm: 'Delete',
      shareFailed: 'Could not share. Try again.',
      deleteFailed: 'Could not delete. The report is still here.',
    ),
  };

  for (final c in detail.entries) {
    final words = c.value;

    testWidgets('a saved report opens with everything on it (${c.key})', (
      tester,
    ) async {
      final storage = await withSaved();
      await show(tester, form(storage), lang: c.key);
      await tapOn(tester, find.textContaining('ถนนสุขุมวิท'));
      await tester.pumpAndSettle();

      expect(find.byType(ReportDetailScreen), findsOneWidget);
      for (final text in [
        words.category,
        'ผนังร้าว',
        words.date,
        'ถนนสุขุมวิท',
        words.notTold,
        words.keep,
        words.share,
        words.delete,
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.byIcon(Icons.domain_disabled), findsOneWidget);
      expect(find.textContaining('13.75'), findsNothing);
      expect(find.textContaining('100.50'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Share sends the text and claims nothing (${c.key})', (
      tester,
    ) async {
      final storage = await withSaved();
      final shared = <ShareParams>[];
      await show(
        tester,
        ReportDetailScreen(
          storage: storage,
          report: storage.reports.single,
          share: (params) async => shared.add(params),
        ),
        lang: c.key,
      );
      await tapOn(tester, find.text(words.share));
      await tester.pumpAndSettle();
      expect(shared.single.text, contains(words.date));
      expect(shared.single.text, contains('ถนนสุขุมวิท'));
      expect(shared.single.text, isNot(contains('13.75')));
      expect(shared.single.files, isNull);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.byIcon(Icons.error_outline), findsNothing);
    });

    testWidgets('a share failure says so (${c.key})', (tester) async {
      final storage = await withSaved();
      await show(
        tester,
        ReportDetailScreen(
          storage: storage,
          report: storage.reports.single,
          share: (_) async => throw Exception('no share sheet'),
        ),
        lang: c.key,
      );
      await tapOn(tester, find.text(words.share));
      await tester.pumpAndSettle();
      expect(find.text(words.shareFailed), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a failed share still says photos were left out (${c.key})', (
      tester,
    ) async {
      final root = Directory.systemTemp.createTempSync('report_both');
      addTearDown(() => root.deleteSync(recursive: true));
      SharedPreferences.setMockInitialValues({
        'reports': jsonEncode([
          saved(photos: ['${root.path}/gone.jpg']).toJson(),
        ]),
      });
      final storage = await StorageService.create(tempDir: () async => root);
      await show(
        tester,
        ReportDetailScreen(
          storage: storage,
          report: storage.reports.single,
          share: (_) async => throw Exception('no share sheet'),
        ),
        lang: c.key,
      );
      final share = find.text(words.share);
      await tester.ensureVisible(share);
      await tester.pumpAndSettle();
      await tester.tap(share);
      for (
        var i = 0;
        i < 200 && find.text(words.shareFailed).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      expect(find.text(words.shareFailed), findsOneWidget);
      expect(
        find.text(
          c.key == 'th'
              ? 'มี 1 รูปที่เตรียมไม่ได้ จึงไม่ได้แชร์'
              : '1 photo could not be prepared and was not shared.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('Delete asks first, then removes (${c.key})', (tester) async {
      final storage = await withSaved();
      await show(tester, form(storage), lang: c.key);
      await tapOn(tester, find.textContaining('ถนนสุขุมวิท'));
      await tester.pumpAndSettle();

      await tapOn(tester, find.text(words.delete));
      await tester.pumpAndSettle();
      expect(find.text(words.ask), findsOneWidget);
      expect(find.text(words.warn), findsOneWidget);
      await tapOn(tester, find.text(words.cancel));
      await tester.pumpAndSettle();
      expect(storage.reports, hasLength(1));
      expect(find.byType(ReportDetailScreen), findsOneWidget);

      await tapOn(tester, find.text(words.delete));
      await tester.pumpAndSettle();
      await tapOn(tester, find.text(words.confirm));
      await tester.pumpAndSettle();
      expect(storage.reports, isEmpty);
      expect(find.byType(ReportDetailScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a failed delete stays on the page (${c.key})', (tester) async {
      final storage = await withSaved(write: (_, _) async => false);
      await show(
        tester,
        ReportDetailScreen(storage: storage, report: storage.reports.single),
        lang: c.key,
      );
      await tapOn(tester, find.text(words.delete));
      await tester.pumpAndSettle();
      await tapOn(tester, find.text(words.confirm));
      await tester.pumpAndSettle();
      expect(find.text(words.deleteFailed), findsOneWidget);
      expect(storage.reports, hasLength(1));
    });
  }

  for (final c in const {
    'th': (share: 'แชร์', skipped: 'มี 1 รูปที่เตรียมไม่ได้ จึงไม่ได้แชร์'),
    'en': (
      share: 'Share',
      skipped: '1 photo could not be prepared and was not shared.',
    ),
  }.entries) {
    testWidgets('photos are shared as clean copies, bad ones are named '
        '(${c.key})', (tester) async {
      late Directory root;
      late StorageService storage;
      // A 1x1 PNG followed by a marker standing in for private metadata.
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGPg'
        'EpEDAABoAD1UCKP3AAAAAElFTkSuQmCC',
      );
      await tester.runAsync(() async {
        root = await Directory.systemTemp.createTemp('report_share_ui');
        await File('${root.path}/a.png')
            .writeAsBytes([...png, ...utf8.encode('SECRETPLACE')]);
        await File('${root.path}/b.jpg').writeAsString('not a picture');
        SharedPreferences.setMockInitialValues({});
        storage = await StorageService.create(
          supportDir: () async => root,
          tempDir: () async => root,
        );
        await storage.addReport(
          saved(photos: ['${root.path}/a.png', '${root.path}/b.jpg']),
        );
      });
      addTearDown(() => root.deleteSync(recursive: true));

      final shared = Completer<ShareParams>();
      await show(
        tester,
        ReportDetailScreen(
          storage: storage,
          report: storage.reports.single,
          share: (params) async => shared.complete(params),
        ),
        lang: c.key,
      );
      final share = find.text(c.value.share);
      await tester.ensureVisible(share);
      await tester.pumpAndSettle();
      await tester.tap(share);
      // The file work and decoding are real; their continuations run in the test's fake clock.
      for (var i = 0; i < 200 && !shared.isCompleted; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      expect(shared.isCompleted, isTrue);
      final params = await shared.future;
      final bytes = File(params.files!.single.path).readAsBytesSync();
      await tester.pump();
      expect(latin1.decode(bytes), isNot(contains('SECRETPLACE')));
      expect(params.files!.single.path, contains('report_share'));
      expect(find.text(c.value.skipped), findsOneWidget);
    });
  }
}
