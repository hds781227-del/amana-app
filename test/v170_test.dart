import 'package:amana_app/quartier_detect.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('quartier sur : « à X » pres du point, « près de X » plus loin', () {
    expect(quartierText('Moursal', 250), 'à Moursal');
    expect(quartierText('Moursal', null), 'à Moursal');
    expect(quartierText('Moursal', 1100), 'près de Moursal (1,1 km)');
    expect(quartierText(null, 100), isNull);
  });

  test('distance au quartier le plus proche', () {
    final q = matchQuartier(
      lat: 12.1000,
      lng: 15.0500,
      quartiers: [
        {
          'id': 'm',
          'nom': 'Moursal',
          'position': {'lat': 12.1010, 'lng': 15.0500},
        },
        {
          'id': 'd',
          'nom': 'Dembé',
          'position': {'lat': 12.1200, 'lng': 15.0700},
        },
      ],
    );
    expect(q!.nom, 'Moursal');
    expect(q.distance!, closeTo(111, 5));
  });
}
