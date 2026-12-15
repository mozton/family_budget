import 'package:family_budget/core/utils/nidoa_legal.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:google_fonts/google_fonts.dart';

/// Política de privacidad dentro de la app.
///
/// Apple exige (guía 5.1.1) que la política sea accesible desde la app; además
/// los revisores la leen sin conexión, así que el texto va compilado y no se
/// descarga de la web. El documento publicado en [NidoaLegal.privacyPolicyUrl]
/// es el mismo texto.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const _sections = <_PolicySection>[
    _PolicySection(
      '1. Quién trata tus datos',
      paragraphs: [
        'El responsable del tratamiento es el desarrollador de nidoa. Para '
            'cualquier duda o solicitud sobre privacidad escríbenos a '
            '${NidoaLegal.supportEmail}.',
      ],
    ),
    _PolicySection(
      '2. Qué datos se guardan',
      bullets: [
        'Cuenta: correo electrónico, nombre visible y un identificador de '
            'usuario. La contraseña la gestiona Firebase Authentication; la '
            'app nunca la almacena ni puede leerla.',
        'Bóveda familiar: nombre, código de invitación y la lista de miembros '
            'con su correo y nombre visible.',
        'Datos financieros: cuentas, categorías, movimientos (importe, fecha, '
            'nota, cuenta y categoría) y presupuestos. Los movimientos marcados '
            'como privados solo los ve quien los creó.',
        'Datos técnicos mínimos: si una fila está pendiente de sincronizar, '
            'para reintentarlo sin conexión. No se recogen identificadores de '
            'publicidad, ubicación ni contactos.',
      ],
    ),
    _PolicySection(
      '3. Dónde se guardan',
      paragraphs: [
        'Los datos se guardan en Firebase (Google Cloud), con reglas de acceso '
            'que aíslan cada bóveda: solo sus miembros pueden leerlos o '
            'escribirlos. La app mantiene además una copia local en el '
            'dispositivo para funcionar sin conexión; esa copia se borra con '
            '«Limpiar caché local» y al eliminar la cuenta.',
      ],
    ),
    _PolicySection(
      '4. Con quién se comparten',
      bullets: [
        'Con los miembros de tu bóveda: es el objetivo de la app. Los '
            'movimientos privados quedan fuera.',
        'Con Google Firebase, como encargado del tratamiento: aloja la base de '
            'datos y la autenticación.',
        'Con nadie más: no se venden datos, no hay publicidad, ni rastreadores '
            'de terceros, ni analítica de comportamiento.',
      ],
    ),
    _PolicySection(
      '5. Para qué y con qué base legal',
      paragraphs: [
        'Los datos se tratan solo para prestar el servicio que solicitas: '
            'autenticarte, sincronizar el presupuesto de tu familia entre '
            'dispositivos y mostrarte tus cifras. La base legal es la ejecución '
            'del servicio que aceptas al crear la cuenta.',
      ],
    ),
    _PolicySection(
      '6. Cuánto tiempo se conservan',
      paragraphs: [
        'Mientras tu cuenta exista. Al eliminarla se borran tu perfil, tu '
            'código de invitación y los movimientos privados que solo tú podías '
            'ver. Los movimientos y cuentas compartidos del hogar se conservan '
            'para el resto de miembros, porque son datos de la familia. Si eras '
            'el único miembro, se elimina la bóveda completa con su contenido.',
      ],
      highlight:
          'Cómo eliminar tu cuenta: Perfil → Eliminar mi cuenta, confirmando '
          'con tu contraseña. El borrado es inmediato y definitivo. Si no puedes '
          'acceder a la app, escribe desde el correo de la cuenta y la '
          'eliminamos manualmente.',
    ),
    _PolicySection(
      '7. Tus derechos',
      paragraphs: [
        'Puedes acceder a tus datos desde la propia app, corregirlos editando '
            'cuentas, categorías y movimientos, y eliminarlos borrando tu '
            'cuenta. Para cualquier otra solicitud escríbenos y respondemos en '
            'un plazo máximo de 30 días.',
      ],
    ),
    _PolicySection(
      '8. Seguridad',
      paragraphs: [
        'El tráfico viaja cifrado con TLS. El acceso a los datos está '
            'restringido por reglas del servidor que comprueban la bóveda de '
            'cada usuario en cada lectura y escritura. Si detectas un problema '
            'de seguridad, escríbenos antes de hacerlo público.',
      ],
    ),
    _PolicySection(
      '9. Menores de edad',
      paragraphs: [
        'nidoa no está dirigida a menores de 13 años y no recoge datos de '
            'menores de forma consciente.',
      ],
    ),
    _PolicySection(
      '10. Cambios en esta política',
      paragraphs: [
        'Si la política cambia, se actualizará esta pantalla y el documento '
            'publicado, junto con la fecha del encabezado. Los cambios '
            'importantes se avisarán dentro de la app antes de aplicarse.',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFDFBFF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFDFBFF),
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: const Color(0xFF1F2937),
        title: Text(
          'Política de privacidad',
          style: GoogleFonts.quicksand(
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 48),
          children: [
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color(0xFF7C3AED), Color(0xFFA18CD1)],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'nidoa',
                  style: GoogleFonts.quicksand(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF4C1D95),
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Última actualización: ${NidoaLegal.lastUpdated}',
              style: GoogleFonts.quicksand(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey[400],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'nidoa es una aplicación de presupuesto familiar compartido. Esta '
              'política explica qué datos guarda la app, para qué, con quién se '
              'comparten y cómo puedes eliminarlos.',
              style: GoogleFonts.quicksand(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF4B5563),
                height: 1.5,
              ),
            ),
            for (final section in _sections) ...[
              const SizedBox(height: 24),
              Text(
                section.title,
                style: GoogleFonts.quicksand(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1F2937),
                ),
              ),
              const SizedBox(height: 8),
              for (final paragraph in section.paragraphs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    paragraph,
                    style: GoogleFonts.quicksand(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF4B5563),
                      height: 1.55,
                    ),
                  ),
                ),
              for (final bullet in section.bullets)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 7),
                        child: Icon(
                          Icons.circle,
                          size: 5,
                          color: Color(0xFF9CA3AF),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          bullet,
                          style: GoogleFonts.quicksand(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF4B5563),
                            height: 1.55,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (section.highlight != null)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F3FF),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE9D5FF)),
                  ),
                  child: Text(
                    section.highlight!,
                    style: GoogleFonts.quicksand(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF4C1D95),
                      height: 1.5,
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFF3F4F6)),
              ),
              child: Row(
                children: [
                  const Icon(
                    TablerIcons.mail,
                    size: 18,
                    color: Color(0xFF7C3AED),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Soporte y privacidad',
                          style: GoogleFonts.quicksand(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey[400],
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 2),
                        SelectableText(
                          NidoaLegal.supportEmail,
                          style: GoogleFonts.quicksand(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF1F2937),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PolicySection {
  final String title;
  final List<String> paragraphs;
  final List<String> bullets;
  final String? highlight;

  const _PolicySection(
    this.title, {
    this.paragraphs = const [],
    this.bullets = const [],
    this.highlight,
  });
}
