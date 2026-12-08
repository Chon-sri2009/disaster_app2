import 'package:disaster_app2/data/bangkok_shelters.dart';
import 'package:disaster_app2/main.dart';
import 'package:disaster_app2/models/shelter.dart';
import 'package:disaster_app2/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// MH-55: which saved shelter list the app replaces with the bundled one at launch.

Shelter _shelter(String id) =>
    Shelter(id: id, name: id, lat: 13.75, lng: 100.5);

Future<List<String>> _idsAfterSeeding(List<String> saved) async {
  SharedPreferences.setMockInitialValues({});
  final storage = await StorageService.create();
  if (saved.isNotEmpty) {
    await storage.saveShelters([for (final id in saved) _shelter(id)]);
  }
  await seedShelters(storage);
  return [for (final s in storage.shelters) s.id];
}

void main() {
  final bundled = [for (final s in bangkokShelters) s.id];

  test('an empty cache gets the bundled list', () async {
    expect(await _idsAfterSeeding([]), bundled);
  });

  test('the retired 19-venue list is replaced', () async {
    expect(
      await _idsAfterSeeding(['lak-si-temple', 'lam-chedi-school']),
      bundled,
    );
  });

  test('a downloaded list with other ids is kept', () async {
    expect(await _idsAfterSeeding(['real-1', 'lak-si-temple']), [
      'real-1',
      'lak-si-temple',
    ]);
  });
}
