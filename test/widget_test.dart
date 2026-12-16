import 'package:amana_app/catalog.dart';
import 'package:amana_app/finance.dart';
import 'package:amana_app/l10n.dart';
import 'package:amana_app/models.dart';
import 'package:amana_app/quartier_detect.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Tarifs officiels', () {
    test('formatPrice groupe les milliers', () {
      expect(formatPrice(5000), '5 000 FCFA');
      expect(formatPrice(135000), '135 000 FCFA');
    });

    test('NADIF : salle a manger, matelas et canapes (prix du 12/12)', () {
      final p = {for (final s in nadifUnitServices) s.id: s.price};
      expect(p['salle'], 15000);
      expect(
        [p['matelas1'], p['matelas15'], p['matelas2'], p['matelas3']],
        [7500, 10000, 15000, 20000],
      );
      expect(
        [p['canape3'], p['canape4'], p['canape5'], p['canape6']],
        [20000, 25000, 30000, 35000],
      );
      // Canape 7 places : prix pas encore donne, donc sur devis.
      expect(p.containsKey('canape7'), isFalse);
      expect(sofaSizes.last.price, isNull);
    });

    test('Locaux : bureau 4 x 5 = 20 m2 x 2 500 = 50 000', () {
      expect(premisesPrice(rugArea(4, 5)), 50000);
    });

    test('Tapis longueur x largeur : 4 x 4 leger = 16 000, 3 x 2,5 moquette = 11 250', () {
      expect(rugArea(4, 4), 16);
      expect(areaPrice(rugServices[0], rugArea(4, 4)), 16000);
      expect(rugArea(3, 2.5), 7.5);
      expect(areaPrice(rugServices[1], rugArea(3, 2.5)), 11250);
    });

    test('Tapis : 12 m2 leger = 12 000, 12 m2 moquette lourde = 18 000', () {
      expect(areaPrice(rugServices[0], 12), 12000);
      expect(areaPrice(rugServices[1], 12), 18000);
    });

    test(
      'Grille auto : 11 prestations, 4 prix chacune, POLISSAGE sans Bonis',
      () {
        expect(autoServices.length, 11);
        for (final s in autoServices) {
          expect(s.prices.length, vehicleCategories.length);
          expect(s.name.fr.toLowerCase().contains('bon'), isFalse);
        }
        final pol = autoServices.firstWhere((s) => s.id == 'polissage');
        expect(pol.name.fr, 'Polissage');
        expect(pol.prices, [60000, 75000, 75000, 85000]);
        final cer = autoServices.firstWhere(
          (s) => s.id == 'polissageCeramique',
        );
        expect(cer.prices, [110000, 125000, 125000, 135000]);
      },
    );

    test('GPS : tarifs et forfait data hors montant', () {
      expect(gpsServices.map((s) => s.price), [
        100000,
        50000,
        75000,
        300000,
        25000,
      ]);
      expect(gpsMonthlyDataPlan, 2000);
    });
  });

  group('Reduction AUTO DETAILING', () {
    test(
      'bareme du 12/12 : rien a 1-2, 6 % a 3, 10 % a 4, 15 % a 5 et plus',
      () {
        expect([1, 2, 3, 4, 5, 7].map(autoDiscountPercent), [
          0,
          0,
          6,
          10,
          15,
          15,
        ]);
      },
    );

    test(
      'exemple : complet + plastification complete + polissage, berline',
      () {
        final lines = [
          for (final id in ['complet', 'plastComplete', 'polissage'])
            OrderLine(
              id,
              1,
              autoServices.firstWhere((s) => s.id == id).prices[0],
            ),
        ];
        final p = Pricing.of(Category.auto, lines);
        expect(p.subtotal, 60000 + 50000 + 60000);
        expect(p.discountPercent, 6);
        expect(p.discount, 10200);
        expect(p.total, 159800);
      },
    );

    test('aucune reduction hors AUTO DETAILING', () {
      final lines = [
        const OrderLine('a', 1, 25000),
        const OrderLine('b', 1, 15000),
        const OrderLine('c', 1, 7500),
      ];
      expect(Pricing.of(Category.nadif, lines).discount, 0);
      expect(Pricing.of(Category.gps, lines).discount, 0);
    });
  });

  group('Commissions AMANA NADIF', () {
    Map<String, dynamic> order(
      int total,
      String day, {
      String cat = 'nadif',
      String statut = 'terminee',
    }) => {
      'categorie': cat,
      'statut': statut,
      'total': total,
      'equipe': 'A',
      'termineeLe': DateTime.parse('${day}T15:00:00'),
      'agentsIntervenants': ['Moussa', 'Ali'],
    };

    test('exemple du cahier des charges : 5 x 25 000 dans la journee', () {
      final pay = nadifPay(List.generate(5, (_) => order(25000, '2026-12-11')));
      for (final a in pay.values) {
        expect(a.prestations, 5);
        expect(a.commission, 7500);
        expect(a.breaks, 500); // une seule pause par jour
        expect(a.total, 8000);
      }
      expect(pay.values.fold<int>(0, (s, a) => s + a.total), 16000);
    });

    test('une pause par jour travaille', () {
      final pay = nadifPay([
        order(25000, '2026-12-11'),
        order(25000, '2026-12-12'),
      ]);
      expect(pay['moussa']!.breaks, 1000);
    });

    test('jamais de commission hors NADIF ni non terminee', () {
      final pay = nadifPay([
        order(100000, '2026-12-11', cat: 'auto'),
        order(100000, '2026-12-11', cat: 'gps'),
        order(100000, '2026-12-11', cat: 'autres'),
        order(25000, '2026-12-11', statut: 'en_cours'),
      ]);
      expect(pay, isEmpty);
    });

    test(
      'un meme agent saisi deux fois sur une prestation compte une fois',
      () {
        final o = order(25000, '2026-12-11')
          ..['agentsIntervenants'] = ['Moussa', ' moussa '];
        expect(nadifPay([o])['moussa']!.commission, 1500);
      },
    );

    test('commission calculee sur le montant du devis', () {
      final o = order(0, '2026-12-11')
        ..['surDevis'] = true
        ..['montantDevis'] = 200000;
      expect(nadifPay([o])['ali']!.commission, 12000);
    });
  });

  group('Tableau de bord et planning', () {
    test('restant = facture - commissions - pauses - depenses', () {
      final s = summarize(
        orders: [
          {
            'categorie': 'nadif',
            'statut': 'terminee',
            'total': 25000,
            'montantPaye': 25000,
            'equipe': 'A',
            'termineeLe': DateTime(2026, 12, 11, 15),
            'agentsIntervenants': ['Moussa', 'Ali'],
          },
          {'categorie': 'auto', 'statut': 'annulee', 'total': 60000},
        ],
        payments: [
          {'statut': 'declare', 'montant': 5000},
          {'statut': 'valide', 'montant': 25000},
        ],
        expenses: [
          {'montant': 2000},
        ],
      );
      expect(s.billed, 25000);
      expect(s.collected, 25000);
      expect(s.pendingPaymentsCount, 1);
      expect(s.commissions, 3000);
      expect(s.breaks, 1000);
      expect(s.expenses, 2000);
      expect(s.remaining, 25000 - 3000 - 1000 - 2000);
      expect(s.count('annulee'), 1);
    });

    test('statut de paiement', () {
      expect(paymentStatusFor(25000, 0), 'non_paye');
      expect(paymentStatusFor(25000, 10000), 'partiel');
      expect(paymentStatusFor(25000, 25000), 'paye');
    });

    test('double reservation : meme equipe a moins de 2 h', () {
      final orders = [
        {
          'id': 'x',
          'equipe': 'A',
          'statut': 'affectee',
          'dateIntervention': DateTime(2026, 12, 12, 9),
        },
      ];
      expect(
        bookingConflicts(
          orders: orders,
          team: 'A',
          when: DateTime(2026, 12, 12, 10),
        ).length,
        1,
      );
      expect(
        bookingConflicts(
          orders: orders,
          team: 'B',
          when: DateTime(2026, 12, 12, 10),
        ),
        isEmpty,
      );
      expect(
        bookingConflicts(
          orders: orders,
          team: 'A',
          when: DateTime(2026, 12, 12, 11),
        ),
        isEmpty,
      );
    });

    test('numero de commande lisible', () {
      expect(makeOrderNumber(DateTime(2026, 12, 11), 42), 'AN-261211-0042');
    });
  });

  group('Periodes', () {
    test('mois passe et annee passee', () {
      final now = DateTime(2026, 1, 15);
      expect(periodBounds('mois_passe', now), (
        DateTime(2025, 12),
        DateTime(2026, 1),
      ));
      expect(periodBounds('annee_passee', now), (
        DateTime(2025),
        DateTime(2026),
      ));
      expect(periodBounds('semaine_a_venir', now).$2, DateTime(2026, 1, 22));
    });
  });

  group('Quartier detecte', () {
    final qs = [
      {
        'id': 'q1',
        'nom': 'Gassi',
        'position': {'lat': 12.08, 'lng': 15.07},
      },
      {
        'id': 'q2',
        'nom': 'Ardep-Djoumal',
        'position': {'lat': 12.115, 'lng': 15.045},
      },
      {'id': 'q3', 'nom': 'Moursal'},
    ];
    test('point GPS le plus proche a moins de 2,5 km', () {
      final d = matchQuartier(lat: 12.116, lng: 15.046, quartiers: qs);
      expect(d?.nom, 'Ardep-Djoumal');
    });
    test('trop loin de tout point : nom du service de localisation', () {
      final d = matchQuartier(
        lat: 12.30,
        lng: 15.30,
        quartiers: qs,
        placeNames: ['Quartier Moursal'],
      );
      expect(d?.id, 'q3');
    });
    test('accents et tirets ignores', () {
      expect(normalizeName('Ardep-Djoumal'), normalizeName('ardep djoumal'));
      expect(normalizeName('Amriguébé'), 'amriguebe');
    });
    test('pas de correspondance approximative (14/12)', () {
      // "Mour" ou un nom qui contient seulement une partie : rien.
      expect(
        matchQuartier(lat: 0, lng: 0, quartiers: qs, placeNames: ['Mour']),
        isNull,
      );
      expect(
        matchQuartier(
          lat: 0,
          lng: 0,
          quartiers: qs,
          placeNames: ['Moursalville'],
        ),
        isNull,
      );
    });
    test('rien de reconnu', () {
      expect(matchQuartier(lat: 0, lng: 0, quartiers: qs), isNull);
    });
  });
}
