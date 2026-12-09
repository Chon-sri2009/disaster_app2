import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_lang.dart';
import '../models/damage_report.dart';
import '../models/shelter.dart';
import 'report_share.dart';

// Saves shelters, damage reports and the last GPS position on the phone so they work offline.
class StorageService extends ChangeNotifier {
  StorageService._(
    this._prefs,
    this._supportDir,
    this._tempDir,
    this._pickerDirs,
    this._write,
  ) {
    _reports = _loadReports();
  }

  static const _sheltersKey = 'shelters';
  static const _reportsKey = 'reports';
  static const _lastPositionKey = 'last_position';
  static const _snapshotKey = 'alert_snapshot';
  static const _trackedKey = 'alert_tracked';
  static const _historyKey = 'alert_history';
  static const _languageKey = 'language';
  static const _themeKey = 'theme';
  static const _firstRunKey = 'first_run_done';

  final SharedPreferences _prefs;
  final Future<Directory> Function() _supportDir;
  final Future<Directory> Function() _tempDir;
  // Where the photo picker leaves copies that are safe to delete; empty means delete nothing.
  final List<Future<Directory> Function()> _pickerDirs;
  final Future<bool> Function(String key, String value) _write;
  late List<DamageReport> _reports;

  // Stored entries this version cannot read; written back untouched so they are never lost.
  final List<Object?> _unreadable = [];

  // The whole stored text when it is not a list at all; copied aside before it is overwritten.
  String? _unreadableText;

  Directory? _photos;

  // Set while a report change is being saved; the next one waits for it.
  Future<void>? _changing;

  // Opens the phone storage; call once at app start. The folders and the writer are swappable
  // for tests.
  static Future<StorageService> create({
    Future<Directory> Function()? supportDir,
    Future<Directory> Function()? tempDir,
    Future<Directory> Function()? pickerCacheDir,
    Future<bool> Function(String key, String value)? write,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService._(
      prefs,
      supportDir ?? getApplicationSupportDirectory,
      tempDir ?? getTemporaryDirectory,
      pickerCacheDir != null
          ? [pickerCacheDir]
          // Phones only: a desktop picker returns the person's own file, and the desktop
          // temporary folder is shared with other programs.
          : [
              if (Platform.isAndroid || Platform.isIOS)
                tempDir ?? getTemporaryDirectory,
              // iOS pickers write to tmp/, not the folder path_provider calls temporary.
              if (Platform.isIOS) () async => Directory.systemTemp,
            ],
      write ?? prefs.setString,
    );
    // Screens resolve photos while building, so the folder must be known before then.
    if (storage._reports.any((r) => r.photoPaths.any(_isOwned))) {
      try {
        await storage._photoDir();
      } catch (_) {
        // The text of the reports is still worth showing.
      }
    }
    return storage;
  }

  // The UI language; Thai until the user picks English.
  AppLang get language => AppLang.fromCode(_prefs.getString(_languageKey));

  Future<void> setLanguage(AppLang lang) async {
    await _prefs.setString(_languageKey, lang.code);
    notifyListeners();
  }

  // Whether the first-run flow was finished or skipped (false until then, for everyone).
  bool get firstRunDone => _prefs.getBool(_firstRunKey) ?? false;

  Future<void> setFirstRunDone(bool done) async {
    await _prefs.setBool(_firstRunKey, done);
    notifyListeners();
  }

  // Day board, night board, or follow the phone (the default).
  ThemeMode get themeMode => switch (_prefs.getString(_themeKey)) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs.setString(_themeKey, mode.name);
    notifyListeners();
  }

  // Newest report first.
  List<DamageReport> get reports => List.unmodifiable(_reports);

  // Shelters from the offline cache (empty if nothing was cached yet).
  List<Shelter> get shelters {
    final text = _prefs.getString(_sheltersKey);
    if (text == null) return [];
    try {
      final list = jsonDecode(text) as List<dynamic>;
      return list
          .map((e) => Shelter.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  // Stores the shelter list so the map screen can show it without internet.
  Future<void> saveShelters(List<Shelter> shelters) async {
    await _prefs.setString(
      _sheltersKey,
      jsonEncode(shelters.map((s) => s.toJson()).toList()),
    );
    notifyListeners();
  }

  // Adds a new report at the top of the list. Its photos (picker files, which the OS may delete
  // at any time) are copied into the app's own folder first. Throws, leaving nothing behind, if
  // any part cannot be saved.
  Future<void> addReport(DamageReport report) async {
    await _inTurn(() => _add(report));
    await _dropPickerCopies(report.photoPaths);
  }

  Future<void> _add(DamageReport report) async {
    final copied = <File>[];
    try {
      final names = <String>[];
      if (report.photoPaths.isNotEmpty) {
        final dir = await _photoDir();
        await dir.create(recursive: true);
        for (final (i, source) in report.photoPaths.indexed) {
          final name = '${report.id}_$i${_extension(source)}';
          // Listed before copying, so a half-written file is cleaned up too.
          copied.add(File('${dir.path}/$name'));
          await File(source).copy(copied.last.path);
          names.add(name);
        }
      }
      await _writeReports([report.copyWith(photoPaths: names), ..._reports]);
    } catch (_) {
      for (final file in copied) {
        await _tryDelete(file);
      }
      rethrow;
    }
  }

  // Removes a report and the photos the app stored for it. Throws if the list cannot be written,
  // and then nothing is deleted.
  Future<void> deleteReport(String id) => _inTurn(() => _delete(id));

  Future<void> _delete(String id) async {
    final gone = _reports.where((r) => r.id == id).toList();
    if (gone.isEmpty) return;
    await _writeReports(_reports.where((r) => r.id != id).toList());
    // Only our own copies: a full path from an older version may be the person's own picture.
    final owned = gone.expand((r) => r.photoPaths).where(_isOwned);
    if (owned.isNotEmpty) {
      try {
        await _photoDir();
        for (final name in owned) {
          await _tryDelete(photoFile(name)!);
        }
      } catch (_) {
        // The record is gone; a file left behind is not shown anywhere.
      }
    }
    // Copies made for sharing would otherwise outlive the report.
    if (gone.any((r) => r.photoPaths.isNotEmpty)) {
      try {
        await _tryDelete(await _shareDir());
      } catch (_) {
        // The system clears its temporary folder anyway.
      }
    }
  }

  // One change at a time: each starts from the list the last one left, and a rollback cannot
  // undo another's save.
  Future<void> _inTurn(Future<void> Function() change) async {
    while (_changing != null) {
      await _changing;
    }
    final done = Completer<void>();
    _changing = done.future;
    try {
      await change();
    } finally {
      _changing = null;
      done.complete();
    }
  }

  // The picker leaves its own copies behind, GPS and all. Once ours are saved they are removed.
  // Anything outside the picker's folder is the person's own file and is never touched.
  Future<void> _dropPickerCopies(List<String> sources) async {
    if (sources.isEmpty || _pickerDirs.isEmpty) return;
    try {
      // Real paths, so ".." or a link cannot make an outside file look inside.
      final inside = [
        for (final dir in _pickerDirs)
          '${await (await dir()).resolveSymbolicLinks()}'
              '${Platform.pathSeparator}',
      ];
      for (final source in sources) {
        final real = await File(source).resolveSymbolicLinks();
        if (inside.any(real.startsWith)) await _tryDelete(File(real));
      }
    } catch (_) {
      // The report is saved; the system clears its temporary folder in time.
    }
  }

  // The file behind a stored photo path, or null if the photo folder could not be found.
  File? photoFile(String path) {
    if (!_isOwned(path)) return File(path);
    final dir = _photos;
    return dir == null ? null : File('${dir.path}/$path');
  }

  // Copies of a report's photos with all metadata (including GPS) removed, for sharing. A photo
  // that cannot be cleaned is counted in `skipped` and never shared as it is.
  Future<({List<File> files, int skipped})> shareCopies(
    DamageReport report,
  ) async {
    final files = <File>[];
    var skipped = 0;
    if (report.photoPaths.isEmpty) return (files: files, skipped: skipped);
    // Earlier copies are cleared now, not after sharing: the receiving app may read them late.
    final dir = await _shareDir();
    await _tryDelete(dir);
    await dir.create(recursive: true);
    for (final (i, path) in report.photoPaths.indexed) {
      try {
        if (_isOwned(path)) await _photoDir();
        final clean = await stripMetadata(await photoFile(path)!.readAsBytes());
        final file = File('${dir.path}/photo_${i + 1}.png');
        await file.writeAsBytes(clean);
        files.add(file);
      } catch (_) {
        skipped++;
      }
    }
    return (files: files, skipped: skipped);
  }

  // The app stores bare file names; anything with a folder in it came from an older version.
  static bool _isOwned(String path) =>
      !path.contains('/') && !path.contains('\\');

  static String _extension(String path) =>
      RegExp(r'\.[A-Za-z0-9]{1,5}$').stringMatch(path) ?? '.jpg';

  // Looked up only when a photo is involved. The app's own path is not stored, because iOS
  // moves it on every update.
  Future<Directory> _photoDir() async =>
      _photos ??= Directory('${(await _supportDir()).path}/reports');

  Future<Directory> _shareDir() async =>
      Directory('${(await _tempDir()).path}/report_share');

  static Future<void> _tryDelete(FileSystemEntity entity) async {
    try {
      await entity.delete(recursive: true);
    } catch (_) {
      // Already gone.
    }
  }

  // Saves the list; the in-memory reports change only once the phone has accepted it.
  Future<void> _writeReports(List<DamageReport> next) async {
    final broken = _unreadableText;
    if (broken != null) {
      final key =
          '${_reportsKey}_unreadable_'
          '${DateTime.now().microsecondsSinceEpoch}';
      if (!await _write(key, broken)) {
        throw const FileSystemException('could not keep the old reports');
      }
      _unreadableText = null;
    }
    final previous = _prefs.getString(_reportsKey);
    var saved = false;
    try {
      saved = await _write(
        _reportsKey,
        jsonEncode([...next.map((r) => r.toJson()), ..._unreadable]),
      );
    } finally {
      // shared_preferences keeps the new value in memory even when the write fails.
      if (!saved) {
        previous == null
            ? await _prefs.remove(_reportsKey)
            : await _prefs.setString(_reportsKey, previous);
      }
    }
    if (!saved) throw const FileSystemException('could not save the reports');
    _reports = next;
    notifyListeners();
  }

  // The last GPS position that was read successfully, or null.
  LatLng? get lastPosition {
    final text = _prefs.getString(_lastPositionKey);
    if (text == null) return null;
    try {
      final map = jsonDecode(text) as Map<String, dynamic>;
      return LatLng(
        (map['lat'] as num).toDouble(),
        (map['lng'] as num).toDouble(),
      );
    } catch (_) {
      return null;
    }
  }

  // Remembers the latest GPS position for when GPS fails later.
  Future<void> saveLastPosition(LatLng point) async {
    await _prefs.setString(
      _lastPositionKey,
      jsonEncode({'lat': point.latitude, 'lng': point.longitude}),
    );
  }

  // Last downloaded alert snapshot (raw JSON) and when it was fetched, or null.
  ({String json, DateTime fetchedAt})? get snapshot {
    final text = _prefs.getString(_snapshotKey);
    if (text == null) return null;
    try {
      final map = jsonDecode(text) as Map<String, dynamic>;
      return (
        json: map['json'] as String,
        fetchedAt: DateTime.parse(map['fetchedAt'] as String),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSnapshot(String json, DateTime fetchedAt) =>
      _prefs.setString(
        _snapshotKey,
        jsonEncode({
          'json': json,
          'fetchedAt': fetchedAt.toUtc().toIso8601String(),
        }),
      );

  // Notices seen as visible and not yet ended (compact JSON records); [] when missing or broken.
  List<Map<String, dynamic>> get trackedAlerts => _jsonList(_trackedKey);

  Future<void> saveTrackedAlerts(List<Map<String, dynamic>> records) =>
      _prefs.setString(_trackedKey, jsonEncode(records));

  // Ended notices, newest first (compact JSON); [] when missing or broken.
  List<Map<String, dynamic>> get alertHistory => _jsonList(_historyKey);

  Future<void> saveAlertHistory(List<Map<String, dynamic>> entries) =>
      _prefs.setString(_historyKey, jsonEncode(entries));

  List<Map<String, dynamic>> _jsonList(String key) {
    final text = _prefs.getString(key);
    if (text == null) return [];
    try {
      return [
        for (final e in jsonDecode(text) as List<dynamic>)
          e as Map<String, dynamic>,
      ];
    } catch (_) {
      return [];
    }
  }

  // Reads saved reports one by one: a bad entry is set aside, not allowed to hide the others.
  List<DamageReport> _loadReports() {
    final text = _prefs.getString(_reportsKey);
    if (text == null) return [];
    final List<dynamic> list;
    try {
      list = jsonDecode(text) as List<dynamic>;
    } catch (_) {
      _unreadableText = text;
      return [];
    }
    final reports = <DamageReport>[];
    for (final e in list) {
      try {
        reports.add(DamageReport.fromJson(e as Map<String, dynamic>));
      } catch (_) {
        _unreadable.add(e);
      }
    }
    return reports;
  }
}
