import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n.dart';
import '../orders.dart';
import '../theme.dart';

typedef Doc = QueryDocumentSnapshot<Map<String, dynamic>>;

Color statusColor(String s) => switch (s) {
      'nouvelle' => AppColors.orange,
      'confirmee' => AppColors.navy,
      'en_route' => const Color(0xFF2E7BCF),
      'terminee' => const Color(0xFF2E8B57),
      _ => AppColors.muted,
    };

String formatDate(BuildContext context, Object? v) {
  if (v is! Timestamp) return '—';
  final d = v.toDate();
  final l = MaterialLocalizations.of(context);
  return '${l.formatShortDate(d)} · ${l.formatTimeOfDay(TimeOfDay.fromDateTime(d))}';
}

/// Espace administration : commandes et devis en temps reel.
class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr(context, 'admin')),
          actions: [
            IconButton(
              tooltip: tr(context, 'signOut'),
              icon: const Icon(Icons.logout),
              onPressed: () async {
                await FirebaseAuth.instance.signOut();
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          ],
          bottom: TabBar(
            labelColor: AppColors.white,
            unselectedLabelColor: const Color(0xFFC9D4E3),
            indicatorColor: AppColors.orange,
            tabs: [
              Tab(text: tr(context, 'orders')),
              Tab(text: tr(context, 'quotes')),
            ],
          ),
        ),
        body: const TabBarView(children: [
          _OrderList(collection: 'commandes'),
          _OrderList(collection: 'devis'),
        ]),
      ),
    );
  }
}

class _OrderList extends StatelessWidget {
  final String collection;
  const _OrderList({required this.collection});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: OrderService.watch(collection),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
              child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('${snap.error}', textAlign: TextAlign.center)));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return Center(child: Text(tr(context, 'noOrders')));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: docs.length,
          itemBuilder: (context, i) => _OrderCard(doc: docs[i]),
        );
      },
    );
  }
}

class _OrderCard extends StatelessWidget {
  final Doc doc;
  const _OrderCard({required this.doc});

  @override
  Widget build(BuildContext context) {
    final d = doc.data();
    final statut = (d['statut'] ?? 'nouvelle') as String;
    final title = (d['service'] ?? d['type'] ?? '') as String;
    final total = d['total'];
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => OrderDetailScreen(ref: doc.reference))),
        title: Text(title,
            style: const TextStyle(
                fontWeight: FontWeight.w700, color: AppColors.navy)),
        subtitle: Text(
            '${d['nom'] ?? '—'} · ${d['telephone'] ?? ''}\n${formatDate(context, d['creeLe'])}'),
        isThreeLine: true,
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (total is int)
              Text(formatPrice(total),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            _StatusChip(statut: statut),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String statut;
  const _StatusChip({required this.statut});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
            color: statusColor(statut),
            borderRadius: BorderRadius.circular(8)),
        child: Text(tr(context, 'st_$statut'),
            style: const TextStyle(
                color: AppColors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700)),
      );
}

/// Detail d'une commande ou d'un devis, avec appel, itineraire et statut.
class OrderDetailScreen extends StatelessWidget {
  final DocumentReference<Map<String, dynamic>> ref;
  const OrderDetailScreen({super.key, required this.ref});

  Future<void> _open(BuildContext context, Uri uri) async {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(uri.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: ref.snapshots(),
      builder: (context, snap) {
        final d = snap.data?.data();
        if (d == null) {
          return Scaffold(
              appBar: AppBar(),
              body: const Center(child: CircularProgressIndicator()));
        }
        final statut = (d['statut'] ?? 'nouvelle') as String;
        final pos = d['position'] as Map<String, dynamic>?;
        final phone = (d['telephone'] ?? '') as String;
        final lines = (d['lignes'] as List?) ?? const [];
        Widget row(String label, String value) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                    width: 120,
                    child: Text(label,
                        style: const TextStyle(color: AppColors.muted))),
                Expanded(
                    child: Text(value,
                        style: const TextStyle(fontWeight: FontWeight.w600))),
              ]),
            );
        return Scaffold(
          appBar: AppBar(title: Text((d['service'] ?? d['type'] ?? '') as String)),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(children: [
                    row(tr(context, 'client'), '${d['nom'] ?? '—'}'),
                    row(tr(context, 'phone'), phone.isEmpty ? '—' : phone),
                    row(tr(context, 'createdAt'), formatDate(context, d['creeLe'])),
                    if (d['dateIntervention'] != null)
                      row(tr(context, 'date'),
                          formatDate(context, d['dateIntervention'])),
                    if (d['paiement'] != null)
                      row(tr(context, 'payment'), '${d['paiement']}'),
                    if ((d['repere'] ?? '').toString().isNotEmpty)
                      row(pick(context, 'Repère', 'علامة'), '${d['repere']}'),
                    if ((d['description'] ?? '').toString().isNotEmpty)
                      row(tr(context, 'description'), '${d['description']}'),
                    if (pos != null)
                      row(pick(context, 'Position', 'الموقع'),
                          '${pos['lat']}, ${pos['lng']}'),
                  ]),
                ),
              ),
              if (lines.isNotEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(children: [
                      for (final l in lines.cast<Map<String, dynamic>>())
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(children: [
                            Expanded(
                                child: Text((l['quantite'] ?? 1) > 1
                                    ? '${l['quantite']} × ${l['libelle']}'
                                    : '${l['libelle']}')),
                            Text(formatPrice(
                                ((l['quantite'] ?? 1) as int) *
                                    ((l['prixUnitaire'] ?? 0) as int))),
                          ]),
                        ),
                      const Divider(),
                      Row(children: [
                        Expanded(
                            child: Text(tr(context, 'total'),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700))),
                        Text(formatPrice((d['total'] ?? 0) as int),
                            style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy)),
                      ]),
                    ]),
                  ),
                ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.navy),
                    onPressed: phone.isEmpty
                        ? null
                        : () => _open(context, Uri(scheme: 'tel', path: phone)),
                    icon: const Icon(Icons.phone),
                    label: Text(tr(context, 'call')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: pos == null
                        ? null
                        : () => _open(context,
                            Uri.parse('${pos['itineraire']}')),
                    icon: const Icon(Icons.directions),
                    label: Text(tr(context, 'route')),
                  ),
                ),
              ]),
              const SizedBox(height: 20),
              Text(tr(context, 'status'),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in orderStatuses)
                    ChoiceChip(
                      label: Text(tr(context, 'st_$s')),
                      selected: statut == s,
                      selectedColor: statusColor(s),
                      labelStyle: TextStyle(
                          color: statut == s ? AppColors.white : AppColors.navy,
                          fontWeight: FontWeight.w700),
                      onSelected: (_) => OrderService.setStatus(ref, s),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
