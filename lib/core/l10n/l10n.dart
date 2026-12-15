import 'package:family_budget/core/settings/app_settings.dart';

/// Traducciones de la interfaz.
///
/// La clave es el texto en español (así el español sigue siendo la fuente de
/// verdad y las pruebas que buscan textos en español no cambian); en inglés se
/// busca su traducción. Lo que no tenga traducción se muestra en español.
class L10n {
  static String t(String es) {
    if (!AppSettings.instance.isEnglish) return es;
    return _en[es] ?? es;
  }
}

const Map<String, String> _en = {
  // Navegación principal
  'Inicio': 'Home',
  'Movimientos': 'Transactions',
  'Metas': 'Goals',
  'Perfil': 'Profile',

  // Perfil
  'Configuraciones de cuenta': 'Account settings',
  'Idioma': 'Language',
  'Español': 'Spanish',
  'English': 'English',
  'Moneda principal': 'Primary currency',
  'Peso dominicano (DOP)': 'Dominican peso (DOP)',
  'Dólar estadounidense (USD)': 'US dollar (USD)',
  'Cerrar sesión': 'Log out',
  'Editar perfil': 'Edit profile',
  'Miembro': 'Member',
  'Miembros': 'Members',
  'Invitar a la pareja': 'Invite your partner',
  'Copiar código de invitación': 'Copy invite code',
  'Código de invitación': 'Invite code',
  'Código copiado': 'Code copied',
  'Guardar por voz sin confirmar': 'Save by voice without confirming',
  'Si la frase es clara, se guarda directo. Siempre puedes deshacer.':
      'If the phrase is clear it saves right away. You can always undo.',
  'Tasa del dólar': 'Dollar rate',
  'Política de privacidad': 'Privacy policy',
  'Limpiar caché': 'Clear cache',
  'Eliminar cuenta': 'Delete account',
  'Cancelar': 'Cancel',
  'Guardar': 'Save',
  'Aceptar': 'OK',
  'Limpiar': 'Clear',
  'Caché local limpiada. Recargando desde Firestore...':
      'Local cache cleared. Reloading from Firestore...',
};
