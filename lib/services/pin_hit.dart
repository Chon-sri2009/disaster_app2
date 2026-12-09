import 'dart:ui';

// Which map pin a tap landed on, or null. On phones the map package keeps touches away from
// marker widgets (so a drag that starts on a pin still moves the map), so the map's own tap
// has to be matched to a pin here. Pins are squares centred on their point.
int? pinAt(Offset tap, List<Offset> centers, List<double> sizes) {
  int? best;
  var bestDistance = double.infinity;
  for (var i = 0; i < centers.length; i++) {
    final d = tap - centers[i];
    final half = sizes[i] / 2;
    if (d.dx.abs() > half || d.dy.abs() > half) continue;
    // <= so that on a tie the later pin, drawn on top, wins.
    if (d.distanceSquared <= bestDistance) {
      best = i;
      bestDistance = d.distanceSquared;
    }
  }
  return best;
}
