import 'package:flutter_test/flutter_test.dart';

import 'package:disaster_app2/main.dart' show isTileCancellation;

// Stand-in with the same class name as executor_lib's exception (not a direct dependency).
class CancellationException implements Exception {
  @override
  String toString() => 'Cancelled';
}

void main() {
  test('the map loader stop signal is swallowed', () {
    expect(isTileCancellation(CancellationException()), isTrue);
  });

  test('every other error is still reported', () {
    expect(isTileCancellation(StateError('boom')), isFalse);
    expect(isTileCancellation(Exception('Cancelled')), isFalse);
    expect(isTileCancellation(ArgumentError('x')), isFalse);
  });
}
