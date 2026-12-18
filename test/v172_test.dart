import 'package:amana_app/catalog.dart';
import 'package:amana_app/company.dart';
import 'package:amana_app/screens/loyalty_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Offres fidélité (note 71)', () {
    test('prix validés par la direction : 15 000 et 25 000', () {
      final p = {for (final o in loyaltyOffers) o.type: o};
      expect(p['essentiel']!.price, 15000);
      expect(p['premium']!.price, 25000);
      expect(p['essentiel']!.washes, 4);
      expect(p['premium']!.engine, 1);
      expect(priceCodes['abo_essentiel'], 15000);
      expect(priceCodes['abo_premium'], 25000);
    });

    test('compteur 4 lavages et validité 1 mois', () {
      final created = DateTime(2026, 12, 1);
      final o = {
        'abonnement': {'type': 'premium', 'lavages': 4, 'moteur': 1},
        'lavagesUtilises': 3,
        'moteurUtilise': 0,
        'creeLe': created,
        'statut': 'terminee',
      };
      final s = loyaltyStatus(o, DateTime(2026, 12, 20));
      expect(s.washesLeft, 1);
      expect(s.engineLeft, 1);
      expect(s.canUse, true);
      expect(loyaltyStatus(o, DateTime(2027, 1, 5)).canUse, false);
      expect(
        loyaltyStatus({
          ...o,
          'lavagesUtilises': 4,
        }, DateTime(2026, 12, 20)).canUse,
        false,
      );
      expect(
        loyaltyStatus({
          ...o,
          'statut': 'annulee',
        }, DateTime(2026, 12, 2)).canUse,
        false,
      );
    });
  });

  group('Coordonnées entreprise (notes 70/72)', () {
    test('valeurs par défaut si le document est absent', () {
      final c = CompanyInfo.fromMap(null);
      expect(c.mapsUrl, 'https://maps.app.goo.gl/tXL3qBs35G2J9cr98');
      expect(c.tiktok, contains('@tappaulamana'));
      expect(c.phones, isNotEmpty);
    });

    test('lecture du document de la direction', () {
      final c = CompanyInfo.fromMap({
        'adresse': 'Nouveau local, Farcha',
        'telephones': ['+23560000000', ''],
      });
      expect(c.address, 'Nouveau local, Farcha');
      expect(c.phones, ['+23560000000']);
      expect(c.mapsUrl, CompanyInfo.defaults.mapsUrl);
    });

    test('numéros tchadiens', () {
      expect(normalizePhone('60 05 79 78'), '+23560057978');
      expect(normalizePhone('+235 61706035'), '+23561706035');
      expect(normalizePhone('1234'), null);
    });
  });
}
