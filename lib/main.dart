import 'package:firebase_core/firebase_core.dart';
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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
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
    return switch (state.role) {
      Role.loading => const SplashScreen(),
      Role.guest => const WelcomeScreen(),
      Role.client => const HomeScreen(),
      Role.team => const TeamHomeScreen(),
      Role.direction => const AdminHomeScreen(),
    };
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.white,
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Image.asset('assets/icone.png', width: 140),
            const SizedBox(height: 16),
            const Text('AMANA NADIF',
                style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy)),
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
          ]),
        ),
      );
}
