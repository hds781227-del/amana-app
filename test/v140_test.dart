import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:amana_app/alarm.dart';
import 'package:amana_app/day_choice.dart';
import 'package:amana_app/finance.dart';
import 'package:amana_app/planning.dart';
import 'package:amana_app/safe_field.dart';
import 'package:amana_app/team/team_board.dart';

void main() {
  group('Bug 14/12 : ecran gris quand une mission est en cours', () {
    test('un champ absent ne fait plus planter la lecture', () async {
      final db = FakeFirebaseFirestore();
      await db.collection('commandes').doc('M1').set({
        'numero': 'M1',
        'equipe': 'D',
        'statut': 'en_route',
        'categorie': 'nadif',
        // pas de termineeLe, montantPaye, dateIntervention...
      });
      final d = (await db.collection('commandes').get()).docs.single;
      // Ancienne lecture : plante (c'etait la cause de la zone grise).
      expect(() => d['termineeLe'], throwsA(anything));
      // Nouvelle lecture : null, pas d'erreur.
      expect(d.f('termineeLe'), isNull);
      expect(d.f('statut'), 'en_route');
    });

    test('le tableau de l equipe garde la mission en cours', () {
      final board = TeamBoard.of(
        team: 'D',
        poolOrders: [
          {
            'id': 'L1',
            'equipe': null,
            'statut': 'nouvelle',
            'categorie': 'nadif',
          },
          {
            'id': 'L2',
            'equipe': null,
            'statut': 'nouvelle',
            'categorie': 'auto',
          },
        ],
        teamOrders: [
          {
            'id': 'M1',
            'equipe': 'D',
            'statut': 'en_route',
            'categorie': 'nadif',
          },
          {'id': 'M2', 'equipe': 'D', 'statut': 'acceptee'},
          {
            'id': 'M3',
            'equipe': 'D',
            'statut': 'terminee',
            'categorie': 'nadif',
          },
        ],
      );
      expect(board.pool.map((o) => o['id']), ['L1']); // D ne prend pas l'auto
      expect(board.active.map((o) => o['id']), [
        'M1',
        'M2',
      ]); // en route d'abord
      expect(board.past((_) => true).map((o) => o['id']), [
        'M3',
      ]); // sans date : pas de plantage
    });
  });

  test('Gains de l equipe jour par jour (6 % NADIF + pause 500/jour)', () {
    final day1 = DateTime(2026, 12, 14, 11);
    final day2 = DateTime(2026, 12, 15, 9);
    final orders = [
      {
        'categorie': 'nadif',
        'statut': 'terminee',
        'total': 20000,
        'termineeLe': day1,
        'agentsIntervenants': ['Ali', 'Moussa'],
        'equipe': 'D',
      },
      {
        'categorie': 'nadif',
        'statut': 'terminee',
        'total': 10000,
        'termineeLe': day1,
        'agentsIntervenants': ['Ali'],
        'equipe': 'D',
      },
      {
        'categorie': 'nadif',
        'statut': 'terminee',
        'total': 50000,
        'termineeLe': day2,
        'agentsIntervenants': ['Ali'],
        'equipe': 'D',
      },
      {
        'categorie': 'auto',
        'statut': 'terminee',
        'total': 90000,
        'termineeLe': day2,
        'agentsIntervenants': ['Ali'],
        'equipe': 'D',
      },
    ];
    final days = payByDay(orders, (_) => true);
    expect(days.map((d) => d.day), ['2026-12-15', '2026-12-14']);
    // 15/12 : Ali 6 % de 50 000 = 3 000 + 500 de pause.
    expect(days[0].total, 3500);
    // 14/12 : Ali 1 200 + 600 + 500 ; Moussa 1 200 + 500.
    expect(days[1].agents['ali']!.total, 2300);
    expect(days[1].agents['moussa']!.total, 1700);
    expect(days[1].total, 4000);
  });

  group('Sonnerie des nouvelles commandes', () {
    final now = DateTime(2026, 12, 14, 12);
    final recent = Timestamp.fromDate(now.subtract(const Duration(minutes: 5)));
    final old = Timestamp.fromDate(now.subtract(const Duration(days: 3)));
    final pool = [
      {
        'id': 'N1',
        'equipe': null,
        'statut': 'nouvelle',
        'categorie': 'nadif',
        'creeLe': recent,
      },
      {
        'id': 'N2',
        'equipe': null,
        'statut': 'nouvelle',
        'categorie': 'auto',
        'creeLe': recent,
      },
      {
        'id': 'N3',
        'equipe': null,
        'statut': 'nouvelle',
        'categorie': 'nadif',
        'creeLe': old,
      },
      {'id': 'N4', 'equipe': null, 'statut': 'nouvelle', 'categorie': 'gps'},
    ];
    test(
      'equipe A : NADIF et autres recents, pas l auto ni les vieux essais',
      () {
        final p = OrderAlarm.pending(
          role: 'team',
          team: 'A',
          pool: pool,
          now: now,
        );
        expect(p.map((o) => o['id']), ['N1', 'N4']);
      },
    );
    test('equipe AUTO : seulement l auto', () {
      final p = OrderAlarm.pending(
        role: 'team',
        team: 'AUTO',
        pool: pool,
        now: now,
      );
      expect(p.map((o) => o['id']), ['N2']);
    });
    test('direction : toutes les commandes recentes non prises', () {
      final p = OrderAlarm.pending(role: 'direction', pool: pool, now: now);
      expect(p.map((o) => o['id']), ['N1', 'N2', 'N4']);
    });
    test('mission affectee par la direction : sonne jusqu a l acceptation', () {
      final assigned = [
        {'id': 'M1', 'equipe': 'A', 'statut': 'affectee', 'creeLe': recent},
        {'id': 'M2', 'equipe': 'A', 'statut': 'acceptee', 'creeLe': recent},
      ];
      final p = OrderAlarm.pending(
        role: 'team',
        team: 'A',
        pool: const [],
        assigned: assigned,
        now: now,
      );
      expect(p.map((o) => o['id']), ['M1']);
    });
  });

  test('Jour souhaite : aujourd hui, demain, la semaine, autre', () {
    final c = dayChoices(DateTime(2026, 12, 14, 10)); // lundi
    expect(c.first.fr, "Aujourd'hui (14/12)");
    expect(c[1].fr, 'Demain (15/12)');
    expect(c[2].fr, 'Mercredi 16/12');
    expect(c[7].fr, 'Lundi 21/12');
    expect(c.last.id, 'autre');
    expect(c.last.date, isNull);
  });

  test('Pas de conflit d horaire sans heure fixee', () {
    final day = DateTime(2026, 12, 15);
    final c = bookingConflicts(
      orders: [
        {
          'id': 'X',
          'equipe': 'A',
          'statut': 'acceptee',
          'dateIntervention': day,
        },
      ],
      team: 'A',
      when: day,
    );
    expect(c, isEmpty);
  });

  group('Planning du jour (document de la direction, 14/12)', () {
    final day = DateTime(2026, 12, 15);
    Map<String, dynamic> o(
      String id,
      String? h, {
      String team = 'A',
      String st = 'acceptee',
      List? prev,
    }) => {
      'id': id,
      'nom': 'Client $id',
      'equipe': team,
      'statut': st,
      'heurePassage': h,
      'dateIntervention': day,
      'equipesPrecedentes': ?prev,
    };
    test('chaque commande dans son creneau, puis la reserve', () {
      final rows = teamDayPlan(
        [
          o('X1', '10:30'),
          o('X2', '08:15'),
          o('X3', null),
          o('X4', '15:30'),
          o('X5', '10:45'), // creneau 2 deja pris -> premier libre
          o('X6', null),
          o('X7', null), // 7e : ligne de reserve en plus
          o('B1', '08:00', team: 'B'),
        ],
        'A',
        day,
      );
      final ids = [for (final r in rows) r.order?['id']];
      expect(ids.take(4), ['X2', 'X1', 'X5', 'X4']);
      expect(rows[4].label, 'R');
      expect(ids.skip(4).whereType<String>().toSet(), {'X3', 'X6', 'X7'});
      expect(ids.contains('B1'), isFalse);
    });
    test('prochain creneau libre', () {
      final orders = [o('X1', '08:00'), o('X2', '10:30')];
      expect(nextFreeSlot(orders, 'A', DateTime(2026, 12, 15, 9)), '13:00');
      expect(nextFreeSlot(const [], 'A', DateTime(2026, 12, 15, 7)), '08:00');
    });
    test('statuts du document', () {
      expect(planStatus(o('X', null, st: 'acceptee')), 'Confirmé');
      expect(planStatus(o('X', null, st: 'en_route')), 'En cours');
      expect(planStatus(o('X', null, st: 'absent')), 'Absent');
      expect(planStatus(o('X', null, st: 'affectee')), 'En attente');
      expect(
        planStatus(
          o('X', null, team: 'C', prev: ['A']),
          forTeam: 'A',
        ),
        'Remplacé',
      );
    });
  });
}
