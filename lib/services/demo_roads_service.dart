import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/demo_road_station.dart';
import '../models/road_flood.dart';
import 'http_get.dart';

// DEMO ONLY: reads the owner's simulated road floods (backend GET /demo-roads, set from the admin
// panel). Built only in a demo build with an https DEMO_ROADS_URL. It never feeds a level, an
// alert or Home. A feed that does not say `"demo": true` is refused, so real data can never be
// shown under the DEMO label by mistake.
class DemoRoadsService extends ChangeNotifier {
  DemoRoadsService({
    required this.url,
    Future<String> Function(Uri url)? fetcher,
    this.period = const Duration(seconds: 30),
  }) : _fetch = fetcher ?? httpGetText;

  final String url;
  final Duration period;
  final Future<String> Function(Uri url) _fetch;

  Timer? _timer;
  bool _disposed = false;
  bool _busy = false;
  List<DemoRoadStation> _roads = const [];
  // True after a fetch failed and until one works: the list is then the last one we had.
  bool _failed = false;
  bool _loaded = false;
  DateTime? _replayAt;

  bool get isLive => Uri.tryParse(url)?.scheme == 'https';
  List<DemoRoadStation> get roads => _roads;
  bool get failed => _failed;
  bool get loaded => _loaded;
  // Set when the list is the recorded readings of a past moment, not a hand-made sample.
  DateTime? get replayAt => _replayAt;

  // What the map and the list show for a station. While the server cannot be reached a
  // last-seen "clear" is no data, never clear; flooding stays as last seen.
  RoadFloodClass shownLevel(DemoRoadStation s) =>
      _failed && s.level == RoadFloodClass.clear
      ? RoadFloodClass.noData
      : s.level;

  void start() {
    if (!isLive || _disposed || _timer != null) return;
    refresh();
    _timer = Timer.periodic(period, (_) => refresh());
  }

  Future<void> refresh() async {
    if (!isLive || _disposed || _busy) return;
    _busy = true;
    try {
      final json = jsonDecode(await _fetch(Uri.parse(url)));
      if (json is! Map || json['demo'] != true || json['roads'] is! List) {
        throw const FormatException('not a demo feed');
      }
      _roads = [
        for (final r in json['roads'] as List) ?DemoRoadStation.tryParse(r),
      ];
      final at = json['replayAt'];
      _replayAt = at is String ? DateTime.tryParse(at) : null;
      _failed = false;
      _loaded = true;
    } catch (_) {
      _failed = true; // keep the last list; the UI says it may be old
    } finally {
      _busy = false;
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }
}
