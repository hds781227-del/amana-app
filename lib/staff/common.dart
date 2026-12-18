import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import '../models.dart';
import '../orders.dart';
import '../price_check.dart';
import '../theme.dart';
import '../ui.dart';

/// Elements partages par l'espace equipe et l'espace direction.

typedef Ref = DocumentReference<Map<String, dynamic>>;

/// Membres d'une equipe (equipes/{X}.membres), geres par la direction.
Stream<List<String>> teamMembers(String team) => FirebaseFirestore.instance
    .doc('equipes/$team')
    .snapshots()
    .map(
      (s) => [
        for (final m in (s.data()?['membres'] as List? ?? const []))
          m.toString(),
      ],
    );

int? parseAmount(String s) => int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), ''));

void snack(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(text),
      backgroundColor: error ? Colors.red.shade700 : null,
    ),
  );
}

/// Coordonnees du client et boutons appel / WhatsApp / itineraire.
class ClientCard extends StatelessWidget {
  final Map<String, dynamic> o;
  const ClientCard(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    final pos = o['position'] as Map<String, dynamic>?;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            infoRow(tr(context, 'client'), '${o['nom'] ?? ''}'),
            infoRow(tr(context, 'phone'), '${o['telephone'] ?? ''}'),
            infoRow(
              pick(context, 'Quartier', 'الحي'),
              '${o['quartier'] ?? ''}',
            ),
            if ('${o['adresse'] ?? ''}'.isNotEmpty)
              infoRow(pick(context, 'Adresse', 'العنوان'), '${o['adresse']}'),
            if ('${o['repere'] ?? ''}'.isNotEmpty)
              infoRow(pick(context, 'Repère', 'علامة مميزة'), '${o['repere']}'),
            infoRow(
              'GPS',
              pos == null
                  ? '—'
                  : '${pos['lat']}, ${pos['lng']}${pos['precision'] == null ? '' : ' (± ${pos['precision']} m)'}',
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => callPhone(context, '${o['telephone']}'),
                  icon: const Icon(Icons.phone),
                  label: Text(tr(context, 'call')),
                ),
                OutlinedButton.icon(
                  onPressed: () => openWhatsApp(
                    context,
                    '${o['telephone']}',
                    'AMANA NADIF – ${o['numero']}',
                  ),
                  icon: const Icon(Icons.chat),
                  label: const Text('WhatsApp'),
                ),
                if (pos != null)
                  OutlinedButton.icon(
                    onPressed: () => openRoute(context, pos),
                    icon: const Icon(Icons.directions),
                    label: Text(tr(context, 'route')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Details saisis par le client (chantier, camion, autre service...).
Widget detailsCard(BuildContext context, Map<String, dynamic> o) {
  final details = (o['details'] as Map?)?.cast<String, dynamic>() ?? const {};
  final shown = {
    for (final e in details.entries)
      if (e.value != null && '${e.value}'.isNotEmpty && e.value is! bool)
        e.key: e.value,
  };
  if (shown.isEmpty) return const SizedBox.shrink();
  return Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [for (final e in shown.entries) infoRow(e.key, '${e.value}')],
      ),
    ),
  );
}

/// Photos avant / apres (facultatives). Stockees compressees dans Firestore.
class PhotosSection extends StatelessWidget {
  final Ref ref;
  final String? by;
  final bool canAdd;
  const PhotosSection({
    super.key,
    required this.ref,
    this.by,
    this.canAdd = false,
  });

  Future<void> _add(BuildContext context, String kind) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: Text(pick(context, 'Appareil photo', 'الكاميرا')),
              onTap: () => Navigator.pop(c, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: Text(pick(context, 'Galerie', 'المعرض')),
              onTap: () => Navigator.pop(c, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final img = await ImagePicker().pickImage(
      source: source,
      maxWidth: 960,
      imageQuality: 55,
    );
    if (img == null) return;
    final bytes = await img.readAsBytes();
    if (bytes.length > 700000) {
      if (context.mounted) {
        snack(
          context,
          pick(context, 'Photo trop lourde.', 'الصورة كبيرة جدًا.'),
          error: true,
        );
      }
      return;
    }
    await OrderService.addPhoto(
      ref,
      kind: kind,
      base64Jpeg: base64Encode(bytes),
      by: by ?? '',
    );
    if (context.mounted) {
      snack(context, pick(context, 'Photo ajoutée', 'تمت إضافة الصورة'));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        sectionTitle(
          pick(context, 'Photos (facultatives)', 'الصور (اختيارية)'),
        ),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: OrderService.photos(ref),
          builder: (context, snap) {
            final docs = snap.data?.docs ?? const [];
            if (docs.isEmpty) {
              return Text(
                pick(context, 'Aucune photo.', 'لا توجد صور.'),
                style: const TextStyle(color: AppColors.muted),
              );
            }
            return SizedBox(
              height: 120,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final d in docs)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: Column(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: GestureDetector(
                              onTap: () => showDialog(
                                context: context,
                                builder: (_) => Dialog(
                                  child: Image.memory(
                                    base64Decode('${d.f('data')}'),
                                  ),
                                ),
                              ),
                              child: Image.memory(
                                base64Decode('${d.f('data')}'),
                                width: 100,
                                height: 96,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Text(
                            d.f('type') == 'avant'
                                ? pick(context, 'Avant', 'قبل')
                                : pick(context, 'Après', 'بعد'),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        if (canAdd)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _add(context, 'avant'),
                    icon: const Icon(Icons.add_a_photo),
                    label: Text(pick(context, 'Photo avant', 'صورة قبل')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _add(context, 'apres'),
                    icon: const Icon(Icons.add_a_photo),
                    label: Text(pick(context, 'Photo après', 'صورة بعد')),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Historique des actions sur une commande.
class JournalSection extends StatelessWidget {
  final Ref ref;
  const JournalSection(this.ref, {super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        sectionTitle(pick(context, 'Historique', 'السجل')),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: OrderService.journal(ref),
          builder: (context, snap) => Column(
            children: [
              for (final d in snap.data?.docs ?? const [])
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('${d.f('action')}'),
                  subtitle: Text(
                    '${formatDateTime(context, d.f('le'))} · ${d.f('par') ?? ''}',
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Saisie d'un paiement recu (declare par l'agent, valide par la direction).
Future<(int, String)?> askPayment(
  BuildContext context,
  int suggested, {
  int pending = 0,
}) {
  final amount = TextEditingController(text: suggested > 0 ? '$suggested' : '');
  var mode = 'especes';
  String? error;
  return showDialog<(int, String)>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) => AlertDialog(
        title: Text(pick(context, 'Paiement reçu', 'دفعة مستلمة')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (pending > 0)
              Container(
                padding: const EdgeInsets.all(8),
                margin: const EdgeInsets.only(bottom: 8),
                color: const Color(0xFFFFF3E0),
                child: Text(
                  pick(
                    context,
                    'Déjà déclaré et en attente de validation : ${formatPrice(pending)}. Ne déclarez que l\'argent reçu en plus.',
                    'مصرح به بانتظار التأكيد: ${formatPrice(pending)}. صرّح فقط بالمبلغ الإضافي.',
                  ),
                ),
              ),
            TextField(
              controller: amount,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                errorText: error,
                labelText: pick(
                  context,
                  'Montant reçu (FCFA)',
                  'المبلغ المستلم (فرنك)',
                ),
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: mode,
              items: [
                for (final e in paymentModes.entries)
                  DropdownMenuItem(
                    value: e.key,
                    child: Text(L(context, e.value)),
                  ),
              ],
              onChanged: (v) => setS(() => mode = v ?? mode),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(pick(context, 'Annuler', 'إلغاء')),
          ),
          ElevatedButton(
            onPressed: () {
              final v = parseAmount(amount.text);
              if (v == null || v <= 0) {
                setS(
                  () => error = pick(
                    context,
                    'Saisissez le montant reçu',
                    'أدخل المبلغ المستلم',
                  ),
                );
                return;
              }
              Navigator.pop(c, (v, mode));
            },
            child: Text(pick(context, 'Déclarer', 'تصريح')),
          ),
        ],
      ),
    ),
  );
}

/// Saisie d'une depense directe.
class ExpenseInput {
  final DateTime date;
  final String kind;
  final int amount;
  final String? orderId;
  final String note;
  const ExpenseInput(
    this.date,
    this.kind,
    this.amount,
    this.orderId,
    this.note,
  );
}

Future<ExpenseInput?> askExpense(BuildContext context, {String? orderId}) {
  final amount = TextEditingController();
  final note = TextEditingController();
  final order = TextEditingController(text: orderId ?? '');
  var kind = 'omo';
  var date = DateTime.now();
  String? error;
  return showDialog<ExpenseInput>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) => AlertDialog(
        title: Text(pick(context, 'Nouvelle dépense', 'مصروف جديد')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event),
                title: Text(formatDay(context, date)),
                onTap: () async {
                  final d = await showDatePicker(
                    context: c,
                    initialDate: date,
                    firstDate: DateTime(2025),
                    lastDate: DateTime.now(),
                  );
                  if (d != null) setS(() => date = d);
                },
              ),
              DropdownButtonFormField<String>(
                initialValue: kind,
                items: [
                  for (final e in expenseKinds.entries)
                    DropdownMenuItem(
                      value: e.key,
                      child: Text(L(context, e.value)),
                    ),
                ],
                onChanged: (v) => setS(() => kind = v ?? kind),
              ),
              TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  errorText: error,
                  labelText: pick(context, 'Montant (FCFA)', 'المبلغ (فرنك)'),
                ),
              ),
              TextField(
                controller: order,
                decoration: InputDecoration(
                  labelText: pick(
                    context,
                    'N° de commande (facultatif)',
                    'رقم الطلب (اختياري)',
                  ),
                ),
              ),
              TextField(
                controller: note,
                decoration: InputDecoration(
                  labelText: pick(context, 'Observation', 'ملاحظة'),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(pick(context, 'Annuler', 'إلغاء')),
          ),
          ElevatedButton(
            onPressed: () {
              final v = parseAmount(amount.text);
              if (v == null || v <= 0) {
                setS(
                  () => error = pick(
                    context,
                    'Saisissez le montant',
                    'أدخل المبلغ',
                  ),
                );
                return;
              }
              Navigator.pop(
                c,
                ExpenseInput(
                  date,
                  kind,
                  v,
                  order.text.trim().isEmpty ? null : order.text.trim(),
                  note.text.trim(),
                ),
              );
            },
            child: Text(pick(context, 'Enregistrer', 'حفظ')),
          ),
        ],
      ),
    ),
  );
}

/// Choix d'un ou plusieurs noms parmi les membres, avec saisie libre.
Future<List<String>?> pickNames(
  BuildContext context, {
  required List<String> members,
  required String title,
  List<String> initial = const [],
  bool multiple = false,
}) {
  final selected = {...initial};
  final extra = TextEditingController();
  return showDialog<List<String>>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final m in {...members, ...selected})
                multiple
                    ? CheckboxListTile(
                        value: selected.contains(m),
                        title: Text(m),
                        onChanged: (v) => setS(
                          () =>
                              v == true ? selected.add(m) : selected.remove(m),
                        ),
                      )
                    : ListTile(
                        title: Text(m),
                        leading: Icon(
                          selected.contains(m)
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                        ),
                        onTap: () => setS(
                          () => selected
                            ..clear()
                            ..add(m),
                        ),
                      ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: extra,
                      decoration: InputDecoration(
                        labelText: pick(context, 'Autre nom', 'اسم آخر'),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add),
                    onPressed: () {
                      final n = extra.text.trim();
                      if (n.isEmpty) return;
                      setS(() {
                        if (!multiple) selected.clear();
                        selected.add(n);
                        extra.clear();
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(pick(context, 'Annuler', 'إلغاء')),
          ),
          ElevatedButton(
            onPressed: selected.isEmpty
                ? null
                : () => Navigator.pop(c, selected.toList()),
            child: Text(pick(context, 'Valider', 'تأكيد')),
          ),
        ],
      ),
    ),
  );
}

/// Alerte « Prix à vérifier » (1.6.0) : la commande ne correspond pas au
/// catalogue officiel. Rien n'est change automatiquement : la direction
/// verifie avec le client.
class PriceAlert extends StatelessWidget {
  final Map<String, dynamic> order;
  final bool forTeam;
  const PriceAlert(this.order, {super.key, this.forTeam = false});

  @override
  Widget build(BuildContext context) {
    final issues = priceIssues(order);
    if (issues.isEmpty) return const SizedBox.shrink();
    return Card(
      color: const Color(0xFFFDECEA),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: Color(0xFFC62828)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Prix à vérifier',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                      color: Color(0xFFC62828),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              forTeam
                  ? 'Le montant de cette commande ne correspond pas aux tarifs officiels. '
                        'Appelez la direction avant d\'encaisser.'
                  : 'Le montant ne correspond pas aux tarifs officiels. Vérifiez avec le client.',
            ),
            const SizedBox(height: 4),
            for (final i in issues) Text('• $i'),
          ],
        ),
      ),
    );
  }
}

/// Offre fidelite (1.7.2) : achat de l'offre ou lavage deja paye.
class LoyaltyNote extends StatelessWidget {
  final Map<String, dynamic> order;
  const LoyaltyNote(this.order, {super.key});

  @override
  Widget build(BuildContext context) {
    final String text;
    if ((order['abonnementId'] ?? '') != '') {
      text =
          'Lavage compris dans l\'offre fidélité du client : déjà payé, '
          'ne rien encaisser.';
    } else if (order['abonnement'] is Map) {
      final a = order['abonnement'] as Map;
      text =
          'Achat de l\'offre fidélité ${'${a['type']}'.toUpperCase()} '
          '(${a['lavages']} lavages valables 1 mois). Ce passage = lavage n°1. '
          'Encaisser le prix de l\'offre.';
    } else {
      return const SizedBox.shrink();
    }
    return Card(
      color: const Color(0xFFFFF4E8),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            const Icon(Icons.card_giftcard, color: AppColors.orange, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Valider / refuser un paiement avec un message clair en cas de souci.
Future<void> decidePayment(
  BuildContext context,
  Ref payment,
  bool accept,
) async {
  try {
    await OrderService.validatePayment(payment, accept);
    if (context.mounted) {
      snack(context, accept ? 'Paiement validé.' : 'Paiement refusé.');
    }
  } on OrderGone catch (e) {
    if (context.mounted) snack(context, '$e', error: true);
  } on FirebaseException catch (e) {
    if (context.mounted) {
      snack(
        context,
        e.code == 'unavailable'
            ? 'Pas de connexion internet. Réessayez.'
            : 'Erreur : ${e.message ?? e.code}',
        error: true,
      );
    }
  }
}
