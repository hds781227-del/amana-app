import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'motion.dart';
import 'theme.dart';

/// Icones de couleur pour chaque service : elles guident aussi les
/// personnes qui ne lisent pas. Legeres (pas de photos).
class Palette {
  static const blue = Color(0xFF1E6FD9);
  static const red = Color(0xFFD32F2F);
  static const green = Color(0xFF2E7D32);
  static const purple = Color(0xFF6A1B9A);
  static const teal = Color(0xFF00897B);
  static const brown = Color(0xFF795548);
  static const navy = AppColors.navy;
  static const orange = AppColors.orange;
}

typedef IconSpec = (IconData, Color);

const categoryIcons = <Category, IconSpec>{
  Category.nadif: (Icons.cleaning_services, Palette.orange),
  Category.auto: (Icons.local_car_wash, Palette.blue),
  Category.gps: (Icons.gps_fixed, Palette.red),
  Category.autres: (Icons.handyman, Palette.teal),
};

/// Icone par identifiant de prestation (catalog.dart).
const serviceIcons = <String, IconSpec>{
  // NADIF
  'canape': (Icons.weekend, Palette.blue),
  'matelas': (Icons.bed, Palette.purple),
  'salle': (Icons.table_restaurant, Palette.green),
  'tapisLeger': (Icons.texture, Palette.brown),
  'moquetteLourde': (Icons.grid_on, Palette.red),
  'chantier': (Icons.construction, Palette.orange),
  'locaux': (Icons.business, Palette.teal),
  // Locaux
  'bureau': (Icons.work_outline, Palette.navy),
  'bureauDouche': (Icons.shower, Palette.blue),
  'grandBureau': (Icons.apartment, Palette.teal),
  'restaurant': (Icons.restaurant, Palette.red),
  'conference': (Icons.groups, Palette.purple),
  'chambre': (Icons.bed, Palette.purple),
  'salon': (Icons.chair, Palette.green),
  'boutique': (Icons.storefront, Palette.orange),
  'appartement': (Icons.home, Palette.brown),
  // AUTO
  'simple': (Icons.local_car_wash, Palette.blue),
  'interieur': (Icons.event_seat, Palette.purple),
  'complet': (Icons.cleaning_services, Palette.green),
  'moteur': (Icons.settings, Palette.navy),
  'plastComplete': (Icons.shield, Palette.teal),
  'plastTapis': (Icons.layers, Palette.brown),
  'plastSieges': (Icons.airline_seat_recline_normal, Palette.purple),
  'polissage': (Icons.auto_awesome, Palette.orange),
  'polissageCeramique': (Icons.diamond, Palette.blue),
  'vitres': (Icons.window, Palette.teal),
  'phares': (Icons.highlight, Palette.orange),
  // SECURITE et autres
  'gpsAuto': (Icons.directions_car, Palette.blue),
  'gpsMoto': (Icons.two_wheeler, Palette.green),
  'gpsCamion': (Icons.local_shipping, Palette.red),
  'camera': (Icons.videocam, Palette.purple),
  'diagnostic': (Icons.build, Palette.navy),
  'demandeLibre': (Icons.edit_note, Palette.orange),
};

/// Types de vehicule, dans l'ordre de [vehicleCategories].
const vehicleIcons = <IconSpec>[
  (Icons.directions_car, Palette.blue),
  (Icons.local_shipping, Palette.brown),
  (Icons.directions_car_filled, Palette.green),
  (Icons.airport_shuttle, Palette.red),
];

/// Pastille ronde de couleur avec l'icone en blanc.
class ServiceIcon extends StatelessWidget {
  final IconSpec spec;
  final double size;

  /// Dessin sur mesure (matelas, salle a manger : remarque 52).
  final CustomPainter? painter;
  const ServiceIcon(this.spec, {super.key, this.size = 44, this.painter});

  factory ServiceIcon.of(String id, {double size = 44, Color? color}) {
    final spec = serviceIcons[id] ?? (Icons.check_circle, AppColors.navy);
    return ServiceIcon(
      (spec.$1, color ?? spec.$2),
      size: size,
      painter: switch (id) {
        'matelas' => const MattressPainter(),
        'salle' => const DiningPainter(),
        _ => null,
      },
    );
  }

  /// Matelas dessine a sa taille : [scale] de 0,5 (1 place) a 1 (3 places).
  factory ServiceIcon.mattress(
    double scale, {
    double size = 44,
    Color? color,
  }) => ServiceIcon(
    (Icons.bed, color ?? Palette.purple),
    size: size,
    painter: MattressPainter(scale),
  );

  @override
  Widget build(BuildContext context) => IconPop(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: spec.$2,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: painter != null
          ? CustomPaint(painter: painter)
          : Icon(spec.$1, color: Colors.white, size: size * 0.58),
    ),
  );
}

/// Couleurs variees pour les lignes d'une meme liste (remarque 52).
const rowColors = [
  Palette.blue,
  Palette.green,
  Palette.purple,
  Palette.teal,
  Palette.red,
  Palette.brown,
  Palette.orange,
];

/// Matelas vu de trois quarts : dessus capitonne et epaisseur.
class MattressPainter extends CustomPainter {
  final double scale;
  const MattressPainter([this.scale = 1]);

  @override
  void paint(Canvas canvas, Size s) {
    final k = scale.clamp(0.0, 1.0);
    final w = s.width * (0.46 + 0.36 * k);
    final left = (s.width - w) / 2;
    final depth = s.height * 0.22;
    final thick = s.height * 0.2;
    final top = (s.height - depth - thick) / 2;
    final skew = s.width * 0.1;
    final r = s.width * 0.04;
    // Dessus du matelas (vu en perspective).
    final topFace = Path()
      ..moveTo(left + skew + r, top)
      ..lineTo(left + w - r, top)
      ..quadraticBezierTo(left + w, top, left + w - r * 0.6, top + r)
      ..lineTo(left + w - skew, top + depth)
      ..lineTo(left, top + depth)
      ..lineTo(left + skew, top + r)
      ..quadraticBezierTo(left + skew, top, left + skew + r, top)
      ..close();
    canvas.drawPath(topFace, Paint()..color = Colors.white);
    // Epaisseur (face avant).
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(left, top + depth, w - skew, thick),
        bottomLeft: Radius.circular(r),
        bottomRight: Radius.circular(r),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.72),
    );
    // Bord cousu entre le dessus et la face avant.
    final seam = Paint()
      ..color = Colors.black.withValues(alpha: 0.22)
      ..strokeWidth = s.width * 0.018;
    canvas.drawLine(
      Offset(left, top + depth),
      Offset(left + w - skew, top + depth),
      seam,
    );
    // Capitons (boutons) sur le dessus : plus nombreux si plus grand.
    final cols = 2 + (2 * k).round();
    final dot = Paint()..color = Colors.black.withValues(alpha: 0.22);
    for (var row = 0; row < 2; row++) {
      final y = top + depth * (0.35 + 0.35 * row);
      final shift = skew * (1 - (y - top) / depth);
      for (var c = 0; c < cols; c++) {
        final x =
            left + shift + (w - skew) * (c + 0.5 + row * 0.25) / (cols + 0.25);
        canvas.drawCircle(Offset(x, y), s.width * 0.018, dot);
      }
    }
  }

  @override
  bool shouldRepaint(MattressPainter old) => old.scale != scale;
}

/// Salle a manger : une table et deux chaises.
class DiningPainter extends CustomPainter {
  const DiningPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = Colors.white
      ..strokeWidth = s.width * 0.06
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final w = s.width, h = s.height;
    // Plateau et pieds de la table.
    canvas.drawLine(Offset(w * 0.32, h * 0.48), Offset(w * 0.68, h * 0.48), p);
    canvas.drawLine(Offset(w * 0.38, h * 0.48), Offset(w * 0.38, h * 0.76), p);
    canvas.drawLine(Offset(w * 0.62, h * 0.48), Offset(w * 0.62, h * 0.76), p);
    // Assiette sur la table.
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.4),
      w * 0.05,
      Paint()..color = Colors.white,
    );
    // Chaise gauche : dossier, assise, pied.
    canvas.drawLine(Offset(w * 0.16, h * 0.3), Offset(w * 0.16, h * 0.76), p);
    canvas.drawLine(Offset(w * 0.16, h * 0.56), Offset(w * 0.28, h * 0.56), p);
    canvas.drawLine(Offset(w * 0.28, h * 0.56), Offset(w * 0.28, h * 0.76), p);
    // Chaise droite.
    canvas.drawLine(Offset(w * 0.84, h * 0.3), Offset(w * 0.84, h * 0.76), p);
    canvas.drawLine(Offset(w * 0.84, h * 0.56), Offset(w * 0.72, h * 0.56), p);
    canvas.drawLine(Offset(w * 0.72, h * 0.56), Offset(w * 0.72, h * 0.76), p);
  }

  @override
  bool shouldRepaint(DiningPainter old) => false;
}

/// Style des montants : bleu marine, gras, bien lisible (decision 12/12).
const priceStyle = TextStyle(
  color: AppColors.navy,
  fontWeight: FontWeight.w800,
  fontSize: 17,
);
const priceStyleSmall = TextStyle(
  color: AppColors.navy,
  fontWeight: FontWeight.w800,
  fontSize: 15,
);
