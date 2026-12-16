import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'safe_field.dart';
import 'theme.dart';

/// Notes des clients (remarque 56) : 1 a 5 etoiles apres la prestation.
/// avis/{commande} : note, commentaire, "a reprendre" (direction et client).
/// notes/{commande} : les etoiles seules (l'equipe les voit, pas les
/// commentaires). Une seule note par commande (regles Firestore).
CollectionReference<Map<String, dynamic>> get reviews =>
    FirebaseFirestore.instance.collection('avis');
CollectionReference<Map<String, dynamic>> get stars =>
    FirebaseFirestore.instance.collection('notes');

Future<void> sendReview({
  required String orderId,
  required String team,
  required int note,
  required String comment,
  required bool redo,
}) {
  final b = FirebaseFirestore.instance.batch();
  b.set(reviews.doc(orderId), {
    'note': note,
    'commentaire': comment,
    'revenir': redo,
    'equipe': team,
    'clientId': FirebaseAuth.instance.currentUser?.uid,
    'le': FieldValue.serverTimestamp(),
  });
  b.set(stars.doc(orderId), {
    'note': note,
    'equipe': team,
    'le': FieldValue.serverTimestamp(),
  });
  return b.commit();
}

/// Moyenne et nombre de notes, par equipe.
Map<String, ({double average, int count})> teamAverages(
  Iterable<Map<String, dynamic>> notes,
) {
  final sum = <String, int>{};
  final n = <String, int>{};
  for (final r in notes) {
    final t = '${r['equipe'] ?? ''}';
    final v = (r['note'] as num?)?.toInt();
    if (t.isEmpty || v == null) continue;
    sum[t] = (sum[t] ?? 0) + v;
    n[t] = (n[t] ?? 0) + 1;
  }
  return {
    for (final t in n.keys) t: (average: sum[t]! / n[t]!, count: n[t]!),
  };
}

/// Avis qui demande l'attention de la direction.
bool reviewAlert(Map<String, dynamic> r) =>
    r['revenir'] == true || ((r['note'] as num?) ?? 5) <= 2;

String averageText(double a) => a.toStringAsFixed(1).replaceAll('.', ',');

class StarRow extends StatelessWidget {
  final int value;
  final double size;
  final ValueChanged<int>? onTap;
  const StarRow({super.key, required this.value, this.size = 26, this.onTap});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i <= 5; i++)
        GestureDetector(
          onTap: onTap == null ? null : () => onTap!(i),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Icon(
              i <= value ? Icons.star : Icons.star_border,
              color: AppColors.orange,
              size: size,
            ),
          ),
        ),
    ],
  );
}

/// Carte "Notez l'equipe" sur la commande terminee du client.
class RateTeamCard extends StatefulWidget {
  final String orderId;
  final Map<String, dynamic> order;
  const RateTeamCard({super.key, required this.orderId, required this.order});

  @override
  State<RateTeamCard> createState() => _RateTeamCardState();
}

class _RateTeamCardState extends State<RateTeamCard> {
  int _note = 0;
  bool _redo = false;
  bool _busy = false;
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      await sendReview(
        orderId: widget.orderId,
        team: '${widget.order['equipe'] ?? ''}',
        note: _note,
        comment: _comment.text.trim(),
        redo: _redo,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              pick(
                context,
                'Note non envoyée. Vérifiez la connexion.',
                'لم يتم إرسال التقييم. تحقق من الاتصال.',
              ),
            ),
          ),
        );
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.order['statut'] != 'terminee' ||
        '${widget.order['equipe'] ?? ''}'.isEmpty) {
      return const SizedBox.shrink();
    }
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: reviews.doc(widget.orderId).snapshots(),
      builder: (context, snap) {
        final done = snap.data?.data();
        return Card(
          color: const Color(0xFFFFF8E1),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: done != null
                ? Column(
                    children: [
                      Text(
                        pick(
                          context,
                          'Merci pour votre note !',
                          'شكرًا على تقييمك!',
                        ),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                      StarRow(value: (done['note'] as num?)?.toInt() ?? 0),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        pick(
                          context,
                          'Notez l\'équipe',
                          'قيّم الفريق',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                      Center(
                        child: StarRow(
                          value: _note,
                          size: 44,
                          onTap: (v) => setState(() => _note = v),
                        ),
                      ),
                      TextField(
                        controller: _comment,
                        maxLength: 500,
                        maxLines: 3,
                        minLines: 1,
                        decoration: InputDecoration(
                          labelText: pick(
                            context,
                            'Un commentaire ? (facultatif)',
                            'تعليق؟ (اختياري)',
                          ),
                        ),
                      ),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _redo,
                        activeColor: AppColors.orange,
                        onChanged: (v) => setState(() => _redo = v ?? false),
                        title: Text(
                          pick(
                            context,
                            'Un point est à reprendre : je souhaite que l\'équipe revienne',
                            'هناك نقطة يجب إعادتها: أريد أن يعود الفريق',
                          ),
                        ),
                      ),
                      ElevatedButton(
                        onPressed: _note == 0 || _busy ? null : _send,
                        child: Text(pick(context, 'Envoyer ma note', 'إرسال التقييم')),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

/// Etoiles de l'equipe (sans les commentaires) : accueil de l'equipe.
class TeamStars extends StatelessWidget {
  final String team;
  const TeamStars({super.key, required this.team});

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: stars.where('equipe', isEqualTo: team).snapshots(),
        builder: (context, snap) {
          final a = teamAverages([
            for (final d in snap.data?.docs ?? const []) d.data(),
          ])[team];
          return Card(
            child: ListTile(
              leading: const Icon(Icons.star, color: AppColors.orange, size: 36),
              title: Text(
                pick(context, 'Notes des clients', 'تقييمات العملاء'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                a == null
                    ? pick(context, 'Pas encore de note.', 'لا توجد تقييمات بعد.')
                    : pick(
                        context,
                        '${averageText(a.average)} / 5 sur ${a.count} note(s)',
                        '${averageText(a.average)} / 5 من ${a.count} تقييم',
                      ),
                style: const TextStyle(fontSize: 17),
              ),
              trailing: a == null
                  ? null
                  : StarRow(value: a.average.round(), size: 20),
            ),
          );
        },
      );
}

/// Direction : classement des equipes et avis a surveiller.
class ReviewsAdminView extends StatelessWidget {
  const ReviewsAdminView({super.key});

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: reviews.orderBy('le', descending: true).limit(300).snapshots(),
        builder: (context, snap) {
          final docs = snap.data?.docs ?? const [];
          final avg = teamAverages([for (final d in docs) d.data()]).entries
              .toList()
            ..sort((a, b) => b.value.average.compareTo(a.value.average));
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              const Text(
                'Classement des équipes',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
              if (avg.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: Text('Aucune note pour le moment.'),
                ),
              for (final (i, e) in avg.indexed)
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: i == 0 ? AppColors.orange : AppColors.navy,
                    foregroundColor: AppColors.white,
                    child: Text('${i + 1}'),
                  ),
                  title: Text('Équipe ${e.key}'),
                  subtitle: Text(
                    '${averageText(e.value.average)} / 5 · ${e.value.count} note(s)',
                  ),
                  trailing: StarRow(value: e.value.average.round(), size: 18),
                ),
              const Divider(),
              const Text(
                'Derniers avis',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
              for (final d in docs)
                Card(
                  color: reviewAlert(d.data()) ? const Color(0xFFFFEBEE) : null,
                  child: ListTile(
                    title: Row(
                      children: [
                        StarRow(
                          value: (d.f('note') as num?)?.toInt() ?? 0,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text('Équipe ${d.f('equipe') ?? ''}'),
                      ],
                    ),
                    subtitle: Text(
                      'Commande ${d.id}'
                      '${'${d.f('commentaire') ?? ''}'.isEmpty ? '' : '\n« ${d.f('commentaire')} »'}'
                      '${d.f('revenir') == true ? '\n⚠ Le client demande que l\'équipe revienne.' : ''}',
                    ),
                    isThreeLine: true,
                  ),
                ),
            ],
          );
        },
      );
}
