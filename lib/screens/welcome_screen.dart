import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import '../staff/staff_login.dart';
import '../theme.dart';
import '../ui.dart';
import 'register_screen.dart';

/// Premier ecran : client (inscription) ou equipe / direction (connexion).
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Image.asset('assets/logo.png', height: 64),
              const SizedBox(height: 10),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset('assets/visuel.png', fit: BoxFit.contain),
                ),
              ),
              const SizedBox(height: 10),
              const ProCleaningBanner(),
              const SizedBox(height: 6),
              Text(
                pick(
                  context,
                  'AMANA NADIF · N\'Djamena',
                  'أمانة نظيف · انجمينا',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.navy,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const RegisterScreen()),
                ),
                child: Text(pick(context, 'Je suis client', 'أنا عميل')),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  foregroundColor: AppColors.navy,
                  side: const BorderSide(color: AppColors.navy, width: 2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const StaffLoginScreen()),
                ),
                child: Text(
                  pick(
                    context,
                    'Espace équipes et direction',
                    'مساحة الفرق والإدارة',
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                tr(context, 'slogan'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.orange,
                  fontWeight: FontWeight.w700,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
