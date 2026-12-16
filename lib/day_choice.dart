/// Jour souhaite par le client (facultatif, 14/12) : aujourd'hui, demain,
/// les jours de la semaine qui suivent, ou "autre" (texte libre).
class DayChoice {
  final String id;
  final DateTime? date;
  final String fr;
  final String ar;
  const DayChoice(this.id, this.date, this.fr, this.ar);
}

const _frDays = [
  'Lundi',
  'Mardi',
  'Mercredi',
  'Jeudi',
  'Vendredi',
  'Samedi',
  'Dimanche',
];
const _arDays = [
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

String _dm(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

List<DayChoice> dayChoices(DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final out = <DayChoice>[
    DayChoice(
      'j0',
      today,
      "Aujourd'hui (${_dm(today)})",
      'اليوم (${_dm(today)})',
    ),
  ];
  final tomorrow = DateTime(today.year, today.month, today.day + 1);
  out.add(
    DayChoice(
      'j1',
      tomorrow,
      'Demain (${_dm(tomorrow)})',
      'غدًا (${_dm(tomorrow)})',
    ),
  );
  for (var i = 2; i <= 7; i++) {
    final d = DateTime(today.year, today.month, today.day + i);
    out.add(
      DayChoice(
        'j$i',
        d,
        '${_frDays[d.weekday - 1]} ${_dm(d)}',
        '${_arDays[d.weekday - 1]} ${_dm(d)}',
      ),
    );
  }
  out.add(const DayChoice('autre', null, 'Autre (précisez)', 'آخر (حدّد)'));
  return out;
}
