/// Datos legales y de soporte de nidoa en un solo sitio.
///
/// La copia publicada (la que se pega en App Store Connect) vive en
/// `docs/legal/politica-de-privacidad.html`; el texto de la pantalla in-app
/// (`privacy_policy_screen.dart`) es el mismo documento para que la política
/// sea accesible sin conexión.
class NidoaLegal {
  NidoaLegal._();

  /// Buzón de soporte y de privacidad. Cámbialo aquí (y en el HTML publicado)
  /// si algún día hay un buzón dedicado.
  static const String supportEmail = 'zamirfx3@gmail.com';

  /// URL pública de la política: la que exige App Store Connect.
  static const String privacyPolicyUrl =
      'https://mozton.github.io/family_budget/legal/politica-de-privacidad.html';

  /// Fecha de la última revisión del documento.
  static const String lastUpdated = '7 de diciembre de 2026';
}
