import 'package:amana_app/admin/admin_tools.dart';
import 'package:amana_app/catalog.dart';
import 'package:amana_app/client_watch.dart';
import 'package:amana_app/price_check.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> order(
  String cat,
  List<OrderLine> lines, {
  Map<String, dynamic> extra = const {},
}) {
  final p = Pricing.of(
    {
          'nadif': Category.nadif,
          'auto': Category.auto,
          'gps': Category.gps,
        }[cat] ??
        Category.autres,
    lines,
  );
  return {
    'categorie': cat,
    'surDevis': false,
    'lignes': [for (final l in lines) l.toMap()],
    'sousTotal': p.subtotal,
    'reductionPct': p.discountPercent,
    'reduction': p.discount,
    'total': p.total,
    ...extra,
  };
}

void main() {
  group('Controle des prix', () {
    test('commande NADIF correcte : pas d alerte', () {
      final o = order('nadif', [
        OrderLine('${sofaSizes[0].name.fr} – canapé bleu', 1, 20000),
        OrderLine(mattressSizes[3].name.fr, 2, 20000),
        OrderLine('${rugServices[0].name.fr} (3 m × 2 m = 6.0 m²)', 1, 6000),
      ]);
      expect(priceIssues(o), isEmpty);
    });
    test('prix unitaire trafique detecte', () {
      final o = order('nadif', [OrderLine(sofaSizes[0].name.fr, 1, 2000)]);
      expect(priceIssues(o).single, contains('au lieu de 20000'));
    });
    test('tapis : surface x tarif', () {
      final o = order('nadif', [
        OrderLine('${rugServices[1].name.fr} (2 m × 2 m = 4.0 m²)', 1, 4000),
      ]);
      expect(priceIssues(o).single, contains('au lieu de 6000'));
    });
    test('locaux 2 500/m²', () {
      expect(
        expectedUnitPrice(
          'nadif',
          'Nettoyage bureau simple (4 m × 5 m = 20.0 m²)',
        ),
        50000,
      );
    });
    test('auto avec reduction correcte', () {
      final lines = [
        for (final s in autoServices.take(3))
          OrderLine(
            '${s.name.fr} (${vehicleCategories[1].fr})',
            1,
            s.prices[1],
          ),
      ];
      expect(priceIssues(order('auto', lines)), isEmpty);
    });
    test('total modifie detecte', () {
      final o = order(
        'gps',
        [OrderLine(gpsServices[0].name.fr, 1, 100000)],
        extra: {'total': 1000},
      );
      expect(priceIssues(o), isNotEmpty);
    });
    test('fausse reduction detectee', () {
      final o = order(
        'nadif',
        [OrderLine(diningService.name.fr, 1, 15000)],
        extra: {'reductionPct': 15, 'reduction': 2250, 'total': 12750},
      );
      expect(priceIssues(o).join(), contains('Réduction'));
    });
    test('service inconnu (autres services) : totaux seulement', () {
      expect(
        priceIssues(order('autres', [const OrderLine('Ménage', 1, 9999)])),
        isEmpty,
      );
    });
    test('sur devis : pas de controle', () {
      expect(priceIssues({'surDevis': true, 'total': 1}), isEmpty);
    });
  });

  group('Notifications client', () {
    test('acceptee avec heure', () {
      final m = clientMessage('nouvelle', null, {
        'statut': 'acceptee',
        'equipe': 'B',
        'heurePassage': '10:30',
      }, false);
      expect(m!.title, contains('acceptée'));
      expect(m.body, contains('10:30'));
    });
    test('rien ne change : pas de message', () {
      expect(
        clientMessage('en_route', null, {'statut': 'en_route'}, false),
        isNull,
      );
    });
    test('suivi actif tant qu une commande est en cours', () {
      expect(
        clientHasActive([
          {'statut': 'terminee'},
          {'statut': 'en_route'},
        ]),
        isTrue,
      );
      expect(
        clientHasActive([
          {'statut': 'terminee'},
          {'statut': 'annulee'},
        ]),
        isFalse,
      );
    });
  });

  test('Vu il y a ...', () {
    final now = DateTime(2026, 12, 16, 10);
    expect(
      sinceText(now.subtract(const Duration(seconds: 20)), now),
      'à l\'instant',
    );
    expect(
      sinceText(now.subtract(const Duration(minutes: 4)), now),
      'il y a 4 min',
    );
    expect(
      sinceText(now.subtract(const Duration(hours: 3)), now),
      'il y a 3 h',
    );
    expect(
      sinceText(now.subtract(const Duration(days: 2)), now),
      'il y a 2 jours',
    );
    expect(sinceText(null, now), 'jamais');
  });
}
