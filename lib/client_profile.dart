import 'package:shared_preferences/shared_preferences.dart';

/// Nom et telephone du client, memorises pour ne pas les retaper.
class ClientProfile {
  static const _nameKey = 'client_nom';
  static const _phoneKey = 'client_tel';

  static Future<(String, String)> load() async {
    final p = await SharedPreferences.getInstance();
    return (p.getString(_nameKey) ?? '', p.getString(_phoneKey) ?? '');
  }

  static Future<void> save(String name, String phone) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_nameKey, name);
    await p.setString(_phoneKey, phone);
  }
}
