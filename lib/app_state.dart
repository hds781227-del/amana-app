import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Etat global : langue choisie (fr / ar), memorisee sur le telephone.
class AppState extends ChangeNotifier {
  static const _langKey = 'langue';
  String? _lang;

  String? get lang => _lang;
  bool get hasChosenLanguage => _lang != null;
  Locale get locale => Locale(_lang ?? 'fr');

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _lang = prefs.getString(_langKey);
  }

  Future<void> setLanguage(String code) async {
    _lang = code;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_langKey, code);
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
