import 'package:shared_preferences/shared_preferences.dart';

/// Preferencias de la entrada por voz.
class VoiceSettings {
  static const _autoSaveKey = 'voice_auto_save';

  /// Si está activo, la voz guarda sin preguntar cuando el comando es claro
  /// (tipo y monto resueltos, cuenta y categoría reconocidas, sin dudas).
  /// Apagado por defecto: primero se muestra la hoja de confirmación.
  static Future<bool> autoSaveEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_autoSaveKey) ?? false;
  }

  static Future<void> setAutoSaveEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoSaveKey, value);
  }
}
