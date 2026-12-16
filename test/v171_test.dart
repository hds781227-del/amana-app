import 'package:amana_app/catalog.dart';
import 'package:amana_app/client_watch.dart';
import 'package:amana_app/live_trip.dart';
import 'package:amana_app/models.dart';
import 'package:amana_app/ratings.dart';
import 'package:amana_app/ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('suivi : 1 km en ligne droite a 25 km/h = 1,3 km, ~3 min', () {
    final e = tripEstimate(1000, null);
    expect(e.meters, closeTo(1300, 0.1));
    expect(e.eta.inSeconds, 187);
    // Vitesse GPS de 10 m/s : 130 s.
    expect(tripEstimate(1000, 10).eta.inSeconds, 130);
    expect(distanceText(450), '450 m');
    expect(distanceText(2340), '2,3 km');
  });

  test('notes : moyenne par equipe et alertes', () {
    final a = teamAverages([
      {'equipe': 'A', 'note': 5},
      {'equipe': 'A', 'note': 4},
      {'equipe': 'B', 'note': 2},
    ]);
    expect(a['A']!.average, 4.5);
    expect(a['A']!.count, 2);
    expect(averageText(4.5), '4,5');
    expect(reviewAlert({'note': 2}), isTrue);
    expect(reviewAlert({'note': 5, 'revenir': true}), isTrue);
    expect(reviewAlert({'note': 4}), isFalse);
  });

  test('3 numeros de la direction, affichage lisible', () {
    expect(companyPhones, ['+23560057978', '+23560058461', '+23561706035']);
    expect(localPhone('+23560057978'), '60 05 79 78');
  });

  test('suivi client arrete apres 24 h sans nouvelle', () {
    final now = DateTime(2026, 12, 16, 12);
    final fresh = {'statut': 'nouvelle', 'majLe': DateTime(2026, 12, 16, 8)};
    final stale = {'statut': 'acceptee', 'majLe': DateTime(2026, 12, 14, 8)};
    expect(clientHasActive([fresh], now), isTrue);
    expect(clientHasActive([stale], now), isFalse);
  });

  test('codes catalogue verifies par le serveur', () {
    final p = priceCodes;
    expect(p['canape7'], 40000);
    expect(p['gpsMoto'], 50000);
    expect(p['gpsAuto'], 100000);
    expect(p['gpsCamion'], 300000);
    expect(areaRates, {
      'tapisLeger': 1000,
      'moquetteLourde': 1500,
      'locaux': 2500,
    });
    expect(maxOrderLines, 12);
  });
}
