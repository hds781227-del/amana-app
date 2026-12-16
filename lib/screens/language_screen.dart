import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../theme.dart';

/// Premier lancement : choix de la langue.
class LanguageScreen extends StatefulWidget {
  const LanguageScreen({super.key});

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  String _selected = 'fr';

  @override
  Widget build(BuildContext context) {
    final isAr = _selected == 'ar';
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 40, 28, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Image.asset('assets/logo.png', height: 110),
              const SizedBox(height: 40),
              Text(
                isAr ? 'مرحبًا' : 'Bienvenue',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isAr
                    ? 'اختر لغة التطبيق. يمكنك تغييرها في أي وقت من الإعدادات.'
                    : "Choisissez la langue de l'application. Vous pourrez la changer à tout moment dans les paramètres.",
                style: const TextStyle(fontSize: 16, color: AppColors.muted),
              ),
              const SizedBox(height: 28),
              _LanguageTile(
                label: 'Français',
                selected: _selected == 'fr',
                onTap: () => setState(() => _selected = 'fr'),
              ),
              const SizedBox(height: 14),
              _LanguageTile(
                label: 'العربية',
                selected: _selected == 'ar',
                onTap: () => setState(() => _selected = 'ar'),
              ),
              const Spacer(),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.navy,
                ),
                onPressed: () => AppScope.of(context).setLanguage(_selected),
                child: Text(isAr ? 'متابعة' : 'Continuer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageTile extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _LanguageTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFFFFF4E8) : AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? AppColors.orange : AppColors.border,
          width: 2,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          height: 64,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                ),
                Icon(
                  selected ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: selected ? AppColors.orange : AppColors.border,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
