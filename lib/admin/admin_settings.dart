import '../safe_field.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../company.dart';
import '../finance.dart';
import '../location.dart';
import '../models.dart';
import '../quartiers.dart';
import '../staff/common.dart';
import '../theme.dart';
import '../ui.dart';
import 'admin_data.dart';
import 'admin_orders.dart';

final _db = FirebaseFirestore.instance;

Future<String?> askText(
  BuildContext context,
  String title, {
  String initial = '',
  String? label,
}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        decoration: InputDecoration(labelText: label),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Annuler'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(ctx, c.text.trim()),
          child: const Text('Enregistrer'),
        ),
      ],
    ),
  );
}

// ----------------------------------------------------------------- Clients

class ClientsView extends StatefulWidget {
  final AdminData data;
  const ClientsView({super.key, required this.data});

  @override
  State<ClientsView> createState() => _ClientsViewState();
}

class _ClientsViewState extends State<ClientsView> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Nom, téléphone, quartier',
            ),
            onChanged: (v) => setState(() => _q = v.toLowerCase()),
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _db.collection('clients').snapshots(),
            builder: (context, snap) {
              if (snap.hasError) return Center(child: Text('${snap.error}'));
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final list = [
                for (final d in snap.data!.docs)
                  if (_q.isEmpty ||
                      [
                        d.f('nom'),
                        d.f('telephone'),
                        d.f('quartier'),
                      ].any((v) => '${v ?? ''}'.toLowerCase().contains(_q)))
                    d,
              ]..sort((a, b) => '${a.f('nom')}'.compareTo('${b.f('nom')}'));
              return ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  Text(
                    '${list.length} client(s)',
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  for (final c in list)
                    Card(
                      child: ListTile(
                        title: Text('${c.f('nom')}'),
                        subtitle: Text(
                          '${c.f('telephone')} · ${c.f('quartier') ?? ''}',
                        ),
                        trailing: Text(
                          '${widget.data.orders.where((o) => o.f('clientId') == c.id).length} cmd',
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                ClientFileScreen(client: c, data: widget.data),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class ClientFileScreen extends StatelessWidget {
  final QueryDocumentSnapshot<Map<String, dynamic>> client;
  final AdminData data;
  const ClientFileScreen({super.key, required this.client, required this.data});

  @override
  Widget build(BuildContext context) {
    final c = client.data();
    final orders = [
      for (final o in data.orders)
        if (o.f('clientId') == client.id) o,
    ];
    var billed = 0, paid = 0;
    for (final o in orders) {
      if (o.f('statut') == 'annulee') continue;
      billed += billable(o.data());
      paid += (o.f('montantPaye') as num?)?.toInt() ?? 0;
    }
    return Scaffold(
      appBar: AppBar(title: Text('${c['nom']}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          infoRow('Téléphone', '${c['telephone']}'),
          infoRow('Quartier', '${c['quartier'] ?? ''}'),
          infoRow('Ville', '${c['ville'] ?? defaultCity}'),
          infoRow('Inscrit le', formatDateTime(context, c['creeLe'])),
          infoRow('Facturé', money(billed)),
          infoRow('Payé', money(paid)),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => callPhone(context, '${c['telephone']}'),
                icon: const Icon(Icons.phone),
                label: const Text('Appeler'),
              ),
              OutlinedButton.icon(
                onPressed: () => openWhatsApp(context, '${c['telephone']}'),
                icon: const Icon(Icons.chat),
                label: const Text('WhatsApp'),
              ),
            ],
          ),
          sectionTitle('Commandes (${orders.length})'),
          for (final o in orders) OrderTile(doc: o, data: data, showTeam: true),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ Equipes

/// Membres des equipes et rattachement des comptes equipe.
/// Les comptes (e-mail + mot de passe) se creent dans la console Firebase,
/// Authentication ; on colle ici leur UID pour les rattacher a une equipe.
class TeamsView extends StatelessWidget {
  const TeamsView({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        for (final t in teams)
          StreamBuilder<List<String>>(
            stream: teamMembers(t),
            builder: (context, snap) {
              final members = snap.data ?? const <String>[];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Équipe $t',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                        ),
                      ),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final m in members)
                            InputChip(
                              label: Text(m),
                              onDeleted: () => _db.doc('equipes/$t').set({
                                'membres': FieldValue.arrayRemove([m]),
                              }, SetOptions(merge: true)),
                            ),
                          ActionChip(
                            avatar: const Icon(Icons.add, size: 18),
                            label: const Text('Agent'),
                            onPressed: () async {
                              final n = await askText(
                                context,
                                'Nouvel agent – équipe $t',
                                label: 'Nom complet',
                              );
                              if (n == null || n.isEmpty) return;
                              await _db.doc('equipes/$t').set({
                                'membres': FieldValue.arrayUnion([n]),
                              }, SetOptions(merge: true));
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        sectionTitle('Comptes équipe (connexion)'),
        const Text(
          '1. Console Firebase > Authentication > Ajouter un utilisateur (e-mail + mot de passe). '
          "2. Ici, rattacher cet e-mail à une équipe. 3. L'équipe se connecte : le compte est reconnu automatiquement. "
          "Les mots de passe ne sont jamais saisis dans l'appli.",
          style: TextStyle(color: AppColors.muted),
        ),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _db.collection('invitationsEquipe').snapshots(),
          builder: (context, snap) => Column(
            children: [
              for (final d in snap.data?.docs ?? const [])
                ListTile(
                  leading: const Icon(Icons.mail_outline),
                  title: Text('${d.id} → équipe ${d.f('equipe')}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => d.reference.delete(),
                  ),
                ),
            ],
          ),
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.link),
          label: const Text('Rattacher un e-mail à une équipe'),
          onPressed: () async {
            final email = await askText(
              context,
              "E-mail du compte de l'équipe",
              label: 'E-mail',
            );
            if (email == null || !email.contains('@') || !context.mounted) {
              return;
            }
            final team = await showDialog<String>(
              context: context,
              builder: (ctx) => SimpleDialog(
                title: const Text('Équipe'),
                children: [
                  for (final t in teams)
                    SimpleDialogOption(
                      onPressed: () => Navigator.pop(ctx, t),
                      child: Text('Équipe $t'),
                    ),
                ],
              ),
            );
            if (team == null) return;
            await _db
                .doc('invitationsEquipe/${email.trim().toLowerCase()}')
                .set({'equipe': team});
          },
        ),
        sectionTitle('Comptes reconnus'),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _db.collection('comptesEquipe').snapshots(),
          builder: (context, snap) => Column(
            children: [
              for (final d in snap.data?.docs ?? const [])
                ListTile(
                  title: Text(
                    'Équipe ${d.f('equipe')}'
                    '${d.f('enAttente') == true ? ' · EN ATTENTE' : ''}',
                    style: d.f('enAttente') == true
                        ? const TextStyle(
                            color: AppColors.orange,
                            fontWeight: FontWeight.bold,
                          )
                        : null,
                  ),
                  subtitle: Text('${d.f('email') ?? ''}\nUID ${d.id}'),
                  isThreeLine: true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (d.f('enAttente') == true)
                        TextButton(
                          onPressed: () =>
                              d.reference.update({'enAttente': false}),
                          child: const Text('Valider'),
                        ),
                      IconButton(
                        tooltip: 'Retirer ce compte',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => d.reference.delete(),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Quartiers

class QuartiersView extends StatelessWidget {
  const QuartiersView({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Ajouter un quartier'),
              onPressed: () async {
                final n = await askText(
                  context,
                  'Nouveau quartier',
                  label: 'Nom',
                );
                if (n != null && n.isNotEmpty) {
                  await QuartierService.save(nom: n);
                }
              },
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('Importer la liste de départ'),
              onPressed: () async {
                final n = await QuartierService.importDefaults();
                if (context.mounted) snack(context, '$n quartier(s) ajouté(s)');
              },
            ),
          ],
        ),
        const Padding(
          padding: EdgeInsets.only(top: 10),
          child: Text(
            "Pour que l'appli reconnaisse le vrai quartier du client, donnez à chaque quartier un point GPS : "
            "sur place, menu ⋮ > « ma position actuelle », ou copiez les coordonnées depuis Google Maps.",
            style: TextStyle(color: AppColors.muted),
          ),
        ),
        sectionTitle('Quartiers signalés par les clients'),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _db
              .collection('quartiersSignales')
              .where('traite', isEqualTo: false)
              .snapshots(),
          builder: (context, snap) {
            final docs = snap.data?.docs ?? const [];
            if (docs.isEmpty) {
              return const Text(
                'Aucun signalement.',
                style: TextStyle(color: AppColors.muted),
              );
            }
            return Column(
              children: [
                for (final d in docs)
                  ListTile(
                    title: Text('${d.f('nom')}'),
                    subtitle: Text(formatDateTime(context, d.f('creeLe'))),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: () => d.reference.update({'traite': true}),
                          child: const Text('Ignorer'),
                        ),
                        ElevatedButton(
                          onPressed: () async {
                            await QuartierService.save(nom: '${d.f('nom')}');
                            await d.reference.update({'traite': true});
                          },
                          child: const Text('Ajouter'),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        sectionTitle('Liste des quartiers'),
        StreamBuilder<List<Map<String, dynamic>>>(
          stream: QuartierService.all(),
          builder: (context, snap) => Column(
            children: [
              for (final q in snap.data ?? const <Map<String, dynamic>>[])
                ListTile(
                  dense: true,
                  title: Text(
                    '${q['nom']}',
                    style: TextStyle(
                      color: q['actif'] == false ? AppColors.muted : null,
                    ),
                  ),
                  subtitle: Text(
                    '${q['ville'] ?? defaultCity} · '
                    '${q['position'] == null ? 'sans point GPS' : 'point GPS enregistré'}',
                    style: TextStyle(
                      color: q['position'] == null
                          ? AppColors.orange
                          : const Color(0xFF2E7D4F),
                    ),
                  ),
                  leading: PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert),
                    onSelected: (v) async {
                      final id = '${q['id']}';
                      if (v == 'nom') {
                        final n = await askText(
                          context,
                          'Modifier le quartier',
                          initial: '${q['nom']}',
                        );
                        if (n != null && n.isNotEmpty) {
                          await QuartierService.save(id: id, nom: n);
                        }
                      } else if (v == 'ici') {
                        final loc = await detectLocation();
                        if (loc == null) {
                          if (context.mounted) {
                            snack(
                              context,
                              'Position GPS indisponible',
                              error: true,
                            );
                          }
                          return;
                        }
                        await QuartierService.setPosition(
                          id,
                          loc.latitude,
                          loc.longitude,
                        );
                        if (context.mounted) {
                          snack(context, 'Point GPS de ${q['nom']} enregistré');
                        }
                      } else if (v == 'coord') {
                        final t = await askText(
                          context,
                          'Coordonnées GPS',
                          label:
                              'ex. 12.1135, 15.0510 (copiées de Google Maps)',
                        );
                        final m = RegExp(
                          r'(-?\d+(?:\.\d+)?)\s*[,; ]\s*(-?\d+(?:\.\d+)?)',
                        ).firstMatch(t ?? '');
                        if (m == null) return;
                        await QuartierService.setPosition(
                          id,
                          double.parse(m.group(1)!),
                          double.parse(m.group(2)!),
                        );
                      } else if (v == 'effacer') {
                        await QuartierService.setPosition(id, null, null);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'nom', child: Text('Renommer')),
                      PopupMenuItem(
                        value: 'ici',
                        child: Text('Point GPS = ma position actuelle'),
                      ),
                      PopupMenuItem(
                        value: 'coord',
                        child: Text('Saisir des coordonnées GPS'),
                      ),
                      PopupMenuItem(
                        value: 'effacer',
                        child: Text('Effacer le point GPS'),
                      ),
                    ],
                  ),
                  trailing: Switch(
                    value: q['actif'] != false,
                    onChanged: (v) =>
                        QuartierService.setActive('${q['id']}', v),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------- Autres services

class ServicesAdminView extends StatelessWidget {
  const ServicesAdminView({super.key});

  Future<void> _edit(
    BuildContext context, [
    QueryDocumentSnapshot<Map<String, dynamic>>? doc,
  ]) async {
    final d = doc?.data() ?? const <String, dynamic>{};
    final nom = TextEditingController(text: '${d['nom'] ?? ''}');
    final desc = TextEditingController(text: '${d['description'] ?? ''}');
    final cond = TextEditingController(text: '${d['conditions'] ?? ''}');
    final prix = TextEditingController(
      text: d['prix'] == null ? '' : '${d['prix']}',
    );
    var quote = d['surDevis'] == true;
    var dispo = d['disponible'] != false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(doc == null ? 'Nouveau service' : 'Modifier le service'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nom,
                  decoration: const InputDecoration(labelText: 'Nom'),
                ),
                TextField(
                  controller: desc,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sur devis'),
                  value: quote,
                  onChanged: (v) => setS(() => quote = v),
                ),
                if (!quote)
                  TextField(
                    controller: prix,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Prix',
                      suffixText: 'FCFA',
                    ),
                  ),
                TextField(
                  controller: cond,
                  decoration: const InputDecoration(labelText: 'Conditions'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Disponible'),
                  value: dispo,
                  onChanged: (v) => setS(() => dispo = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || nom.text.trim().isEmpty) return;
    final price = quote ? null : parseAmount(prix.text);
    final data = {
      'nom': nom.text.trim(),
      'description': desc.text.trim(),
      'conditions': cond.text.trim(),
      'surDevis': quote || price == null,
      'prix': price,
      'disponible': dispo,
      'majLe': FieldValue.serverTimestamp(),
    };
    if (doc == null) {
      await _db.collection('services').add(data);
    } else {
      await doc.reference.set(data, SetOptions(merge: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context),
        icon: const Icon(Icons.add),
        label: const Text('Service'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _db.collection('services').snapshots(),
        builder: (context, snap) {
          final docs = snap.data?.docs ?? const [];
          if (docs.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Aucun service. Les services ajoutés ici apparaissent dans « AUTRES SERVICES » côté client.',
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              for (final d in docs)
                Card(
                  child: ListTile(
                    title: Text('${d.f('nom')}'),
                    subtitle: Text(
                      '${d.f('surDevis') == true || d.f('prix') == null ? 'Sur devis' : money((d.f('prix') as num).toInt())}'
                      '${d.f('disponible') == false ? ' · indisponible' : ''}',
                    ),
                    trailing: const Icon(Icons.edit),
                    onTap: () => _edit(context, d),
                  ),
                ),
              const SizedBox(height: 80),
            ],
          );
        },
      ),
    );
  }
}

// ------------------------------------------- Coordonnees de l'entreprise

/// Adresse, lien Google Maps (« Nous trouver »), numeros et TikTok :
/// la direction les change a tout moment, sans nouvelle version
/// (remarque 72, 18/12).
class CompanySettingsView extends StatefulWidget {
  const CompanySettingsView({super.key});

  @override
  State<CompanySettingsView> createState() => _CompanySettingsViewState();
}

class _CompanySettingsViewState extends State<CompanySettingsView> {
  final _address = TextEditingController();
  final _maps = TextEditingController();
  final _tiktok = TextEditingController();
  final _phones = [for (var i = 0; i < 4; i++) TextEditingController()];
  bool _loaded = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    CompanyInfo.doc
        .get()
        .then((s) => _fill(CompanyInfo.fromMap(s.data())))
        .catchError((Object _) => _fill(CompanyInfo.defaults));
  }

  void _fill(CompanyInfo c) {
    if (!mounted) return;
    setState(() {
      _address.text = c.address;
      _maps.text = c.mapsUrl;
      _tiktok.text = c.tiktok;
      for (var i = 0; i < _phones.length; i++) {
        _phones[i].text = i < c.phones.length ? localPhone(c.phones[i]) : '';
      }
      _loaded = true;
    });
  }

  @override
  void dispose() {
    for (final c in [_address, _maps, _tiktok, ..._phones]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final phones = <String>[];
    for (final c in _phones) {
      if (c.text.trim().isEmpty) continue;
      final p = normalizePhone(c.text);
      if (p == null) {
        snack(context, 'Numéro invalide : ${c.text} (8 chiffres)', error: true);
        return;
      }
      phones.add(p);
    }
    bool link(String s) => s.startsWith('https://');
    if (phones.isEmpty) {
      snack(context, 'Gardez au moins un numéro.', error: true);
      return;
    }
    if (!link(_maps.text.trim()) || !link(_tiktok.text.trim())) {
      snack(context, 'Les liens doivent commencer par https://', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await CompanyInfo.doc.set(
        CompanyInfo(
          address: _address.text.trim(),
          mapsUrl: _maps.text.trim(),
          phones: phones,
          tiktok: _tiktok.text.trim(),
        ).toMap(),
      );
      if (mounted) snack(context, 'Enregistré : les clients le voient déjà.');
    } catch (e) {
      if (mounted) snack(context, '$e', error: true);
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Ces informations s\'affichent chez les clients (« Nous contacter », '
          '« Nous trouver », TikTok). Après un déménagement, collez ici le '
          'nouveau lien Google Maps : dans Google Maps, touchez votre '
          'adresse, puis « Partager », puis « Copier le lien ».',
          style: TextStyle(color: AppColors.muted),
        ),
        sectionTitle('Adresse'),
        TextField(
          controller: _address,
          maxLength: 200,
          decoration: const InputDecoration(
            labelText: 'Adresse écrite (quartier, avenue)',
          ),
        ),
        TextField(
          controller: _maps,
          decoration: InputDecoration(
            labelText: 'Lien Google Maps (« Nous trouver »)',
            suffixIcon: IconButton(
              tooltip: 'Essayer le lien',
              icon: const Icon(Icons.open_in_new),
              onPressed: () => openUri(context, Uri.parse(_maps.text.trim())),
            ),
          ),
        ),
        sectionTitle('Numéros (Appeler et WhatsApp)'),
        for (final c in _phones)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TextField(
              controller: c,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                prefixText: '+235 ',
                hintText: '60 05 79 78 (laisser vide si inutile)',
              ),
            ),
          ),
        sectionTitle('TikTok'),
        TextField(
          controller: _tiktok,
          decoration: InputDecoration(
            labelText: 'Lien de la page TikTok',
            suffixIcon: IconButton(
              tooltip: 'Essayer le lien',
              icon: const Icon(Icons.open_in_new),
              onPressed: () => openUri(context, Uri.parse(_tiktok.text.trim())),
            ),
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton.icon(
          onPressed: _saving ? null : _save,
          icon: const Icon(Icons.save),
          label: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
