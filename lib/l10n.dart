import 'package:material_ui/material_ui.dart';

/// Textes de l'appli en francais et en arabe.
/// Les traductions arabes sont a faire relire par un locuteur natif.
const Map<String, Map<String, String>> _texts = {
  'fr': {
    'welcome': 'Bienvenue',
    'chooseLanguage':
        "Choisissez la langue de l'application. Vous pourrez la changer à tout moment dans les paramètres.",
    'continue': 'Continuer',
    'slogan': 'Le contrôle entre vos mains !',
    'homeTitle': 'Que souhaitez-vous faire nettoyer ?',
    'yourPosition': 'Votre position détectée',
    'locating': 'Recherche de votre position…',
    'locationOff': 'Localisation désactivée : touchez pour réessayer',
    'retry': 'Réessayer',
    'ourServices': 'Nos services',
    'settings': 'Paramètres',
    'language': 'Langue',
    'vehicle': '1. Votre véhicule',
    'services': '2. Prestations',
    'servicesCount': 'prestation(s)',
    'next': 'Choisir date et paiement',
    'quantity': 'Quantité',
    'rugs': 'Tapis et moquettes',
    'length': 'Longueur (m)',
    'width': 'Largeur (m)',
    'perM2': 'par m²',
    'onQuote': 'Sur devis',
    'quoteIntro':
        "Le prix est fixé après la visite d'un technicien. Décrivez le chantier, nous vous rappelons.",
    'name': 'Nom',
    'phone': 'Téléphone',
    'description': 'Description du chantier',
    'requestQuote': 'Demander un devis',
    'gpsNote':
        "Le prix couvre l'installation. L'abonnement data de la puce GPS (environ 2 000 FCFA par mois pour 1 Go) reste à la charge du client.",
    'checkout': 'Finaliser la commande',
    'date': 'Date et heure',
    'pickDate': 'Choisir une date',
    'landmark': 'Repère (ex. portail bleu après la pharmacie)',
    'payment': 'Paiement',
    'cash': 'Espèces',
    'airtel': 'Airtel Money',
    'moov': 'Moov Money',
    'total': 'Total',
    'confirm': 'Confirmer la commande',
    'orderSent': 'Commande envoyée',
    'orderSentBody':
        'Nous avons reçu votre commande avec votre position. Une équipe vous contactera très vite.',
    'quoteSent': 'Demande envoyée',
    'quoteSentBody':
        'Un technicien vous appellera pour fixer la visite du chantier.',
    'backHome': "Retour à l'accueil",
    'required': 'Champ obligatoire',
    'nothingSelected': 'Choisissez au moins une prestation',
    'sendError':
        "L'envoi a échoué. Vérifiez votre connexion internet et réessayez.",
    'orderQueued': 'Commande enregistrée',
    'orderQueuedBody':
        "Votre connexion est lente : la commande est gardée sur le téléphone et partira automatiquement dès que le réseau revient. Gardez l'appli ouverte quelques instants.",
    'admin': 'Espace administration',
    'email': 'E-mail',
    'password': 'Mot de passe',
    'signIn': 'Se connecter',
    'signOut': 'Se déconnecter',
    'notAdmin': "Ce compte n'a pas accès à l'administration.",
    'badLogin': 'E-mail ou mot de passe incorrect.',
    'orders': 'Commandes',
    'quotes': 'Devis',
    'noOrders': 'Aucune commande pour le moment.',
    'call': 'Appeler',
    'route': 'Itinéraire',
    'status': 'Statut',
    'createdAt': 'Reçue le',
    'client': 'Client',
    'st_nouvelle': 'Nouvelle',
    'st_confirmee': 'Confirmée',
    'st_en_route': 'Équipe en route',
    'st_terminee': 'Terminée',
    'st_annulee': 'Annulée',
  },
  'ar': {
    'welcome': 'مرحبًا',
    'chooseLanguage':
        'اختر لغة التطبيق. يمكنك تغييرها في أي وقت من الإعدادات.',
    'continue': 'متابعة',
    'slogan': 'التحكم بين يديك!',
    'homeTitle': 'ماذا تريد أن تنظف؟',
    'yourPosition': 'موقعك الحالي',
    'locating': 'جارٍ تحديد موقعك…',
    'locationOff': 'تحديد الموقع غير مفعّل: اضغط لإعادة المحاولة',
    'retry': 'إعادة المحاولة',
    'ourServices': 'خدماتنا',
    'settings': 'الإعدادات',
    'language': 'اللغة',
    'vehicle': '1. سيارتك',
    'services': '2. الخدمات',
    'servicesCount': 'خدمة',
    'next': 'اختيار الموعد والدفع',
    'quantity': 'الكمية',
    'rugs': 'السجاد والموكيت',
    'length': 'الطول (م)',
    'width': 'العرض (م)',
    'perM2': 'للمتر المربع',
    'onQuote': 'حسب عرض السعر',
    'quoteIntro':
        'يُحدَّد السعر بعد زيارة الفني. صف لنا الورشة وسنتصل بك.',
    'name': 'الاسم',
    'phone': 'الهاتف',
    'description': 'وصف الورشة',
    'requestQuote': 'طلب عرض سعر',
    'gpsNote':
        'السعر يشمل التركيب فقط. اشتراك الإنترنت لشريحة GPS (حوالي 2000 فرنك شهريًا لـ 1 جيغا) على حساب العميل.',
    'checkout': 'إتمام الطلب',
    'date': 'التاريخ والوقت',
    'pickDate': 'اختر تاريخًا',
    'landmark': 'علامة مميزة (مثال: البوابة الزرقاء بعد الصيدلية)',
    'payment': 'الدفع',
    'cash': 'نقدًا',
    'airtel': 'Airtel Money',
    'moov': 'Moov Money',
    'total': 'المجموع',
    'confirm': 'تأكيد الطلب',
    'orderSent': 'تم إرسال الطلب',
    'orderSentBody':
        'استلمنا طلبك مع موقعك. سيتصل بك فريقنا قريبًا.',
    'quoteSent': 'تم إرسال الطلب',
    'quoteSentBody': 'سيتصل بك فني لتحديد موعد زيارة الورشة.',
    'backHome': 'العودة إلى الرئيسية',
    'required': 'حقل إلزامي',
    'nothingSelected': 'اختر خدمة واحدة على الأقل',
    'sendError': 'تعذّر الإرسال. تحقق من اتصالك بالإنترنت وحاول مرة أخرى.',
    'orderQueued': 'تم حفظ الطلب',
    'orderQueuedBody':
        'الاتصال بطيء: الطلب محفوظ في الهاتف وسيُرسل تلقائيًا عند عودة الشبكة. أبقِ التطبيق مفتوحًا لحظات.',
    'admin': 'مساحة الإدارة',
    'email': 'البريد الإلكتروني',
    'password': 'كلمة المرور',
    'signIn': 'تسجيل الدخول',
    'signOut': 'تسجيل الخروج',
    'notAdmin': 'هذا الحساب لا يملك صلاحية الإدارة.',
    'badLogin': 'البريد أو كلمة المرور غير صحيحة.',
    'orders': 'الطلبات',
    'quotes': 'عروض الأسعار',
    'noOrders': 'لا توجد طلبات حاليًا.',
    'call': 'اتصال',
    'route': 'الطريق',
    'status': 'الحالة',
    'createdAt': 'استُلم في',
    'client': 'العميل',
    'st_nouvelle': 'جديد',
    'st_confirmee': 'مؤكد',
    'st_en_route': 'الفريق في الطريق',
    'st_terminee': 'منتهٍ',
    'st_annulee': 'ملغى',
  },
};

String tr(BuildContext context, String key) {
  final lang = Localizations.localeOf(context).languageCode;
  return _texts[lang]?[key] ?? _texts['fr']![key] ?? key;
}

/// Choisit le texte fr ou ar d'un element du catalogue.
String pick(BuildContext context, String fr, String ar) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : fr;

/// 30000 -> "30 000 FCFA"
String formatPrice(int amount) {
  final s = amount.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(' ');
    buf.write(s[i]);
  }
  return '${buf.toString()} FCFA';
}
