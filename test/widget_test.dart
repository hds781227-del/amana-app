import 'package:amana_app/catalog.dart';
import 'package:amana_app/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formatPrice groupe les milliers', () {
    expect(formatPrice(5000), '5 000 FCFA');
    expect(formatPrice(150000), '150 000 FCFA');
  });

  test('tapis : 3 m x 4 m = 12 000 FCFA', () {
    expect(rugPrice(3, 4), 12000);
  });

  test('chaque prestation auto a un prix par categorie', () {
    for (final s in autoServices) {
      expect(s.prices.length, vehicleCategories.length);
    }
  });

  test('installation GPS : voiture 100 000, moto 50 000', () {
    expect(gpsServices.map((s) => s.price), [100000, 50000]);
  });
}
