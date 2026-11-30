import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/road_flood.dart';

// DEMO ONLY: draws a random flood class for every demo road at start and then once per period.
// It exists only when SensorService.isDemo; live and release builds never build it.
class RoadFloodDemo extends ChangeNotifier {
  RoadFloodDemo({
    required this.segments,
    Random? random,
    this.period = const Duration(minutes: 1),
  }) : _random = random ?? Random();

  final List<RoadSegment> segments;
  final Duration period;
  final Random _random;

  Timer? _timer;
  bool _disposed = false;
  Map<String, RoadFloodClass> _classes = const {};

  Map<String, RoadFloodClass> get classes => _classes;

  // A road without a class is no data, never clear.
  RoadFloodClass classOf(String id) => _classes[id] ?? RoadFloodClass.noData;

  // Draws at once, then every period. A second call does nothing.
  void start() {
    if (_disposed || _timer != null) return;
    _draw();
    _timer = Timer.periodic(period, (_) => tick());
  }

  // One draw. Public so tests need no real timers.
  void tick() {
    if (_disposed) return;
    _draw();
    notifyListeners();
  }

  void _draw() {
    final all = RoadFloodClass.values;
    _classes = Map.unmodifiable({
      for (final s in segments) s.id: all[_random.nextInt(all.length)],
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }
}
