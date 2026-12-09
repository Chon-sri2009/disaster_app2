import 'package:disaster_app2/services/pin_hit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const centers = [Offset(100, 100), Offset(130, 100), Offset(300, 300)];
  const sizes = [48.0, 48.0, 48.0];

  test('a tap inside a pin box picks that pin', () {
    expect(pinAt(const Offset(320, 280), centers, sizes), 2);
  });

  test('a tap away from every pin picks nothing', () {
    expect(pinAt(const Offset(200, 200), centers, sizes), isNull);
    expect(pinAt(const Offset(300, 325), centers, sizes), isNull);
  });

  test('where pins overlap, the nearest one wins', () {
    expect(pinAt(const Offset(110, 100), centers, sizes), 0);
    expect(pinAt(const Offset(121, 100), centers, sizes), 1);
  });

  test('at equal distance the pin drawn last, on top, wins', () {
    expect(pinAt(const Offset(115, 100), centers, sizes), 1);
  });
}
