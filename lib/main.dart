import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'firebase_options.dart';
import 'screens/home_screen.dart';
import 'screens/language_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform);
  final state = AppState();
  await state.load();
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
          title: 'ETS TAP-PAUL AMANA',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          locale: state.locale,
          supportedLocales: const [Locale('fr'), Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: state.hasChosenLanguage
              ? const HomeScreen()
              : const LanguageScreen(),
        ),
      ),
    );
  }
}
