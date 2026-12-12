import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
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
  const ServiceIcon(this.spec, {super.key, this.size = 44});

  factory ServiceIcon.of(String id, {double size = 44}) => ServiceIcon(
      serviceIcons[id] ?? (Icons.check_circle, AppColors.navy),
      size: size);

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            color: spec.$2, borderRadius: BorderRadius.circular(size * 0.28)),
        child: Icon(spec.$1, color: Colors.white, size: size * 0.58),
      );
}

/// Style des montants : bleu marine, gras, bien lisible (decision 12/12).
const priceStyle = TextStyle(
    color: AppColors.navy, fontWeight: FontWeight.w800, fontSize: 17);
const priceStyleSmall = TextStyle(
    color: AppColors.navy, fontWeight: FontWeight.w800, fontSize: 15);
