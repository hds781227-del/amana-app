import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';

import 'admin/admin_home.dart';
import 'app_state.dart';
import 'firebase_options.dart';
import 'notifications.dart';
import 'screens/home_screen.dart';
import 'screens/language_screen.dart';
import 'screens/welcome_screen.dart';
import 'team/team_home.dart';
import 'theme.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Si un element ne peut pas s'afficher, on montre un message clair au
  // lieu d'une zone grise (bug du 14/12), et le reste de l'ecran marche.
  ErrorWidget.builder = (details) => Material(
    color: const Color(0xFFFFF3E0),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Text(
          'Un élément n\'a pas pu s\'afficher. Touchez Actualiser ; '
          'si cela continue, faites une capture d\'écran pour la direction.\n\n'
          '${details.exceptionAsString().split('\n').first}',
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          style: const TextStyle(color: Color(0xFF12345A), fontSize: 15),
        ),
      ),
    ),
  );
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FlutterForegroundTask.initCommunicationPort();
  await Notifier.init();
  final state = AppState();
  await state.load();
  state.addListener(() => Notifier.start(state));
  runApp(AmanaApp(state: state));
}

class AmanaApp extends StatelessWidget {
  final AppState state;
  const AmanaApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
          title: 'AMANA NADIF',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          locale: state.locale,
          supportedLocales: const [Locale('fr'), Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: _root(),
        ),
      ),
    );
  }

  Widget _root() {
    if (!state.hasChosenLanguage) return const LanguageScreen();
    return DoubleBackToExit(
      child: switch (state.role) {
        Role.loading => const SplashScreen(),
        Role.guest => const WelcomeScreen(),
        Role.client => const HomeScreen(),
        Role.team => const TeamHomeScreen(),
        Role.direction => const AdminHomeScreen(),
      },
    );
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.white,
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset('assets/icone.png', width: 140),
          const SizedBox(height: 16),
          const Text(
            'AMANA NADIF',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 24),
          const CircularProgressIndicator(),
        ],
      ),
    ),
  );
}
