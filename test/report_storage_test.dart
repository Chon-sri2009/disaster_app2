import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:disaster_app2/models/damage_report.dart';
import 'package:disaster_app2/services/report_share.dart';
import 'package:disaster_app2/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// A 16x8 JPEG (left half red, right half blue) with EXIF orientation 6 (shown turned a quarter
// clockwise, so 8x16 with red on top), a camera make of SECRETCAMERAMAKE and a GPS block whose
// datum is SECRETGPSDATUM. Made with Pillow.
const _exifJpeg =
    '/9j/4AAQSkZJRgABAQAAAQABAAD/4QDORXhpZgAATU0AKgAAAAgAAwEPAAIAAAARAAAAMgESAAMAAAABAAYAAIglAAQAAAABAAAARAAAAABTRUNSRVRDQU1FUkFNQUtFAAAABQABAAIAAAACTgAAAAACAAUAAAADAAAAhgADAAIAAAACRQAAAAAEAAUAAAADAAAAngASAAIAAAAPAAAAtgAAAAAAAAANAAAAAQAAAC0AAAABAAACaQAAADIAAABkAAAAAQAAAB4AAAABAAALFwAAADJTRUNSRVRHUFNEQVRVTQAA/9sAQwACAQEBAQECAQEBAgICAgIEAwICAgIFBAQDBAYFBgYGBQYGBgcJCAYHCQcGBggLCAkKCgoKCgYICwwLCgwJCgoK/9sAQwECAgICAgIFAwMFCgcGBwoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoK/8AAEQgACAAQAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//EALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJDNicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1tfY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYHCAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQkjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdoaWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/aAAwDAQACEQMRAD8A+Q6+f6KK/cPoYf8AM9/7lf8A3YP6O+ln/wAyb/uY/wDcB//Z';

DamageReport _report(
  String id, {
  List<String> photos = const [],
  DateTime? at,
  String note = 'water in the house',
  String? address,
}) => DamageReport(
  id: id,
  category: 'flooded_road',
  note: note,
  createdAt: at ?? DateTime.utc(2026, 12, 1, 3),
  lat: 13.756331,
  lng: 100.501762,
  address: address,
  photoPaths: photos,
);

bool _contains(List<int> bytes, String marker) =>
    latin1.decode(bytes).contains(marker);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late Directory support;
  late Directory temp;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    root = Directory.systemTemp.createTempSync('reports_test');
    support = Directory('${root.path}/support')..createSync();
    temp = Directory('${root.path}/tmp')..createSync();
  });
  tearDown(() => root.deleteSync(recursive: true));

  Future<StorageService> open({
    Directory? at,
    Future<bool> Function(String, String)? write,
  }) => StorageService.create(
    supportDir: () async => at ?? support,
    tempDir: () async => temp,
    pickerCacheDir: () async => temp,
    write: write,
  );

  File picked(String name, [List<int>? bytes]) =>
      File('${root.path}/$name')
        ..writeAsBytesSync(bytes ?? base64Decode(_exifJpeg));

  List<String> storedFiles() {
    final dir = Directory('${support.path}/reports');
    if (!dir.existsSync()) return [];
    return dir.listSync().map((f) => f.uri.pathSegments.last).toList()..sort();
  }

  Future<String?> raw() async =>
      (await SharedPreferences.getInstance()).getString('reports');

  group('model', () {
    test('reads the old single photoPath and the new list', () {
      final old = DamageReport.fromJson({
        'id': '1',
        'category': 'no_power',
        'note': '',
        'createdAt': '2026-11-01T10:30:00.000',
        'photoPath': '/data/cache/a.jpg',
      });
      expect(old.photoPaths, ['/data/cache/a.jpg']);
      expect(old.createdAt, DateTime(2026, 11, 1, 10, 30));
      final none = DamageReport.fromJson({
        'id': '2',
        'category': 'no_power',
        'note': '',
        'createdAt': '2026-11-01T10:30:00.000',
        'photoPath': null,
      });
      expect(none.photoPaths, isEmpty);
      expect(
        DamageReport.fromJson(_report('3', photos: ['a', 'b']).toJson())
            .photoPaths,
        ['a', 'b'],
      );
    });

    test('createdAt is written as UTC', () {
      final json = _report('1', at: DateTime(2026, 11, 1, 10, 30)).toJson();
      expect(json['createdAt'], endsWith('Z'));
      expect(
        DateTime.parse(json['createdAt'] as String),
        DateTime(2026, 11, 1, 10, 30).toUtc(),
      );
    });
  });

  group('saving photos', () {
    test('copies into app storage and stores relative names', () async {
      final storage = await open();
      final a = picked('a.jpg');
      final b = picked('b.png', [1, 2, 3]);
      await storage.addReport(_report('1', photos: [a.path, b.path]));
      a.deleteSync(); // The OS clearing its cache must not lose the photo.
      b.deleteSync();

      expect(storedFiles(), ['1_0.jpg', '1_1.png']);
      expect(storage.reports.single.photoPaths, ['1_0.jpg', '1_1.png']);
      expect(await raw(), isNot(contains('support')));
      expect(storage.photoFile('1_1.png')!.readAsBytesSync(), [1, 2, 3]);
    });

    test('names still resolve after the app folder moves (iOS)', () async {
      final storage = await open();
      await storage.addReport(_report('1', photos: [picked('a.jpg').path]));
      final moved = support.renameSync('${root.path}/moved');

      final again = await open(at: moved);
      final file = again.photoFile(again.reports.single.photoPaths.single)!;
      expect(file.existsSync(), isTrue);
    });

    test('an old absolute path resolves as it is', () async {
      final storage = await open();
      final old = picked('old.jpg');
      expect(storage.photoFile(old.path)!.path, old.path);
    });

    test('a report without photos never asks for a folder', () async {
      final storage = await StorageService.create(
        supportDir: () async => throw StateError('not needed'),
      );
      await storage.addReport(_report('1'));
      expect(storage.reports, hasLength(1));
    });

    test('a photo that cannot be copied leaves nothing behind', () async {
      final storage = await open();
      await expectLater(
        storage.addReport(
          _report('1', photos: [picked('a.jpg').path, '${root.path}/gone.jpg']),
        ),
        throwsA(anything),
      );
      expect(storage.reports, isEmpty);
      expect(await raw(), isNull);
      expect(storedFiles(), isEmpty);
    });

    test('a refused write leaves nothing behind', () async {
      final first = await open();
      await first.addReport(_report('1'));
      final before = await raw();
      // Like shared_preferences, which keeps the new value in memory even when the write fails.
      final prefs = await SharedPreferences.getInstance();
      final storage = await open(
        write: (key, value) async {
          await prefs.setString(key, value);
          return false;
        },
      );

      await expectLater(
        storage.addReport(_report('2', photos: [picked('a.jpg').path])),
        throwsA(anything),
      );
      expect(storage.reports.map((r) => r.id), ['1']);
      expect(await raw(), before);
      expect(storedFiles(), isEmpty);
    });
  });

  group('overlapping changes', () {
    // The first write waits, so a second change starts while it is still in the air.
    Future<void> overlap({required bool firstSucceeds}) async {
      await (await open()).addReport(_report('old'));
      final prefs = await SharedPreferences.getInstance();
      final gate = Completer<void>();
      var calls = 0;
      final storage = await open(
        write: (key, value) async {
          final first = ++calls == 1;
          await prefs.setString(key, value);
          if (!first) return true;
          await gate.future;
          return firstSucceeds;
        },
      );
      final add = storage.addReport(_report('new'));
      final addDone = firstSucceeds ? add : expectLater(add, throwsA(anything));
      final delete = storage.deleteReport('old');
      await pumpEventQueue();
      gate.complete();
      await addDone;
      await delete;

      final expected = firstSucceeds ? ['new'] : <String>[];
      expect(storage.reports.map((r) => r.id), expected);
      expect((await open()).reports.map((r) => r.id), expected);
    }

    test('add then delete loses and revives nothing', () async {
      await overlap(firstSucceeds: true);
    });

    test('a failed add does not roll back a delete made meanwhile', () async {
      await overlap(firstSucceeds: false);
    });
  });

  group('picker cache copies', () {
    File cached(String name) => File('${temp.path}/$name')
      ..createSync(recursive: true)
      ..writeAsBytesSync(base64Decode(_exifJpeg));

    test('are removed after a successful save', () async {
      final storage = await open();
      final a = cached('a.jpg');
      final b = cached('picker/b.jpg');
      await storage.addReport(_report('1', photos: [a.path, b.path]));
      expect(a.existsSync(), isFalse);
      expect(b.existsSync(), isFalse);
      expect(storedFiles(), ['1_0.jpg', '1_1.jpg']);
    });

    test('nothing outside the temporary folder is touched', () async {
      final storage = await open();
      final mine = picked('mine.jpg');
      // Reached through the temporary folder, but not inside it.
      final sneaky = picked('other.jpg');
      final lookalike = File('${temp.path}-photos/x.jpg')
        ..createSync(recursive: true);
      await storage.addReport(
        _report(
          '1',
          photos: [mine.path, '${temp.path}/../other.jpg', lookalike.path],
        ),
      );
      expect(mine.existsSync(), isTrue);
      expect(sneaky.existsSync(), isTrue);
      expect(lookalike.existsSync(), isTrue);
    });

    test('on desktop nothing is removed, even from the temp folder', () async {
      // There the picker hands back the person's own file, and %TEMP% is shared by all apps.
      final storage = await StorageService.create(
        supportDir: () async => support,
        tempDir: () async => temp,
      );
      final mine = cached('mine.jpg');
      await storage.addReport(_report('1', photos: [mine.path]));
      expect(mine.existsSync(), isTrue);
    }, skip: Platform.isAndroid || Platform.isIOS);

    test('are kept when the save fails', () async {
      final storage = await open(write: (_, _) async => false);
      final a = cached('a.jpg');
      await expectLater(
        storage.addReport(_report('1', photos: [a.path])),
        throwsA(anything),
      );
      expect(a.existsSync(), isTrue);
    });
  });

  group('unreadable data', () {
    final broken = {'id': 'bad', 'category': 5, 'mine': 'keep me'};

    test('one bad record does not hide or destroy the others', () async {
      SharedPreferences.setMockInitialValues({
        'reports': jsonEncode([_report('1').toJson(), broken, 'junk']),
      });
      final storage = await open();
      expect(storage.reports.map((r) => r.id), ['1']);

      await storage.addReport(_report('2'));
      var list = jsonDecode((await raw())!) as List;
      expect(list, contains(equals(broken)));
      expect(list, contains('junk'));
      expect(list, hasLength(4));

      await storage.deleteReport('1');
      await storage.deleteReport('2');
      list = jsonDecode((await raw())!) as List;
      expect(list, [broken, 'junk']);
    });

    for (final text in ['{not json', '{"a":1}']) {
      test('a wholly unreadable store is copied aside first: $text', () async {
        SharedPreferences.setMockInitialValues({'reports': text});
        final storage = await open();
        expect(storage.reports, isEmpty);
        await storage.addReport(_report('1'));

        final prefs = await SharedPreferences.getInstance();
        final backup = prefs.getKeys().singleWhere(
          (k) => k.startsWith('reports_unreadable'),
        );
        expect(prefs.getString(backup), text);
        expect(storage.reports, hasLength(1));
      });
    }

    test('no copy aside means no overwrite', () async {
      SharedPreferences.setMockInitialValues({'reports': '{not json'});
      final storage = await open(write: (_, _) async => false);
      await expectLater(storage.addReport(_report('1')), throwsA(anything));
      expect(await raw(), '{not json');
    });
  });

  group('delete', () {
    test('removes the record and its stored photos only', () async {
      final storage = await open();
      await storage.addReport(_report('1', photos: [picked('a.jpg').path]));
      await storage.addReport(_report('2', photos: [picked('b.jpg').path]));
      await storage.deleteReport('1');
      expect(storage.reports.map((r) => r.id), ['2']);
      expect(storedFiles(), ['2_0.jpg']);
    });

    test('never deletes a file the app did not store', () async {
      // On desktop an old report points at the person's own original picture.
      final mine = picked('mine.jpg');
      SharedPreferences.setMockInitialValues({
        'reports': jsonEncode([
          _report('1', photos: [mine.path]).toJson(),
        ]),
      });
      final storage = await open();
      await storage.deleteReport('1');
      expect(storage.reports, isEmpty);
      expect(mine.existsSync(), isTrue);
    });

    test('a refused write keeps the record and its photos', () async {
      final first = await open();
      await first.addReport(_report('1', photos: [picked('a.jpg').path]));
      final storage = await open(write: (_, _) async => false);
      await expectLater(storage.deleteReport('1'), throwsA(anything));
      expect(storage.reports, hasLength(1));
      expect(storedFiles(), ['1_0.jpg']);
    });
  });

  group('share copies', () {
    test('carry no metadata and keep the picture upright', () async {
      final source = picked('a.jpg');
      expect(_contains(source.readAsBytesSync(), 'SECRETGPSDATUM'), isTrue);
      final storage = await open();
      await storage.addReport(_report('1', photos: [source.path]));

      final copies = await storage.shareCopies(storage.reports.single);
      expect(copies.skipped, 0);
      final bytes = copies.files.single.readAsBytesSync();
      expect(copies.files.single.path, startsWith(temp.path));
      expect(bytes.sublist(1, 4), 'PNG'.codeUnits);
      for (final marker in ['SECRETGPSDATUM', 'SECRETCAMERAMAKE', 'Exif']) {
        expect(_contains(bytes, marker), isFalse, reason: marker);
      }
      expect(_contains(bytes, 'eXIf'), isFalse);

      // EXIF orientation 6: the stored 16x8 picture is shown as 8x16, red on top.
      final codec = await ui.instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      expect((image.width, image.height), (8, 16));
      final rgba = (await image.toByteData())!;
      int channel(int x, int y, int c) => rgba.getUint8((y * 8 + x) * 4 + c);
      expect(channel(4, 2, 0), greaterThan(150), reason: 'top is red');
      expect(channel(4, 13, 2), greaterThan(150), reason: 'bottom is blue');
      image.dispose();
      codec.dispose();
    });

    Future<(int, int, bool)> decoded(List<int> png) async {
      final codec = await ui.instantiateImageCodec(Uint8List.fromList(png));
      final image = (await codec.getNextFrame()).image;
      final rgba = (await image.toByteData())!;
      final top = rgba.getUint8((image.width ~/ 2) * 4);
      final result = (image.width, image.height, top > 150);
      image.dispose();
      codec.dispose();
      return result;
    }

    test('a large picture is shrunk, keeping shape and orientation', () async {
      // The EXIF fixture is shown 8x16 with red on top; a cap of 4 must give 2x4.
      final small = await stripMetadata(base64Decode(_exifJpeg), maxSide: 4);
      expect(await decoded(small), (2, 4, true));

      for (final (w, h, expected) in [
        (3000, 1000, (2560, 853)),
        (1000, 3000, (853, 2560)),
      ]) {
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder)
            .drawColor(const ui.Color(0xFF203040), ui.BlendMode.src);
        final image = await recorder.endRecording().toImage(w, h);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        final out = await decoded(
          await stripMetadata(png!.buffer.asUint8List()),
        );
        expect((out.$1, out.$2), expected);
      }
    });

    test('a photo that cannot be re-encoded is left out, not sent', () async {
      final storage = await open();
      await storage.addReport(
        _report(
          '1',
          photos: [
            picked('a.jpg', utf8.encode('SECRET not a picture')).path,
            picked('b.jpg').path,
          ],
        ),
      );
      final copies = await storage.shareCopies(storage.reports.single);
      expect(copies.skipped, 1);
      expect(copies.files, hasLength(1));
      expect(
        _contains(copies.files.single.readAsBytesSync(), 'SECRET'),
        isFalse,
      );
    });
  });

  group('share text', () {
    // 18:30 UTC on New Year's Eve is already next year in Thailand.
    final report = _report(
      '1',
      at: DateTime.utc(2026, 12, 31, 18, 30),
      address: 'Sukhumvit Road',
    );

    String th({required String th, required String en}) => th;
    String en({required String th, required String en}) => en;

    test('Thai: Buddhist year, Thai time, no coordinates', () {
      final text = reportShareText(report, tr: th, thai: true);
      expect(text, contains('ถนนน้ำท่วม'));
      expect(text, contains('1 ม.ค. 2570 01:30'));
      expect(text, contains('Sukhumvit Road'));
      expect(text, contains('water in the house'));
      expect(text, contains('บันทึกของผู้ใช้เอง ไม่ใช่เอกสารทางราชการ'));
      expect(text, isNot(contains('13.75')));
      expect(text, isNot(contains('100.50')));
    });

    test('English, and nothing empty when address and note are missing', () {
      final text = reportShareText(
        _report('1', at: DateTime.utc(2026, 12, 31, 18, 30), note: ''),
        tr: en,
        thai: false,
      );
      expect(
        text,
        'Flooded road\n1 Jan 2027 01:30\n'
        'My own record, not an official document.',
      );
    });
  });
}
