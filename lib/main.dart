import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:family_budget/features/auth/data/repositories/firebase_auth_repository.dart';
import 'package:family_budget/features/auth/presentation/auth_gate.dart';
import 'package:family_budget/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:family_budget/features/auth/presentation/bloc/auth_event.dart';
import 'package:family_budget/features/finance/currency/data/repositories/http_exchange_rate_repository.dart';
import 'package:family_budget/features/finance/currency/domain/repositories/exchange_rate_repository.dart';
import 'package:family_budget/features/profile/data/repositories/firebase_account_deletion_repository.dart';
import 'package:family_budget/features/profile/domain/repositories/account_deletion_repository.dart';
import 'package:family_budget/features/vault/data/repositories/firebase_vault_repository.dart';
import 'package:family_budget/features/vault/domain/repositories/vault_repository.dart';

import 'package:family_budget/firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/settings/app_settings.dart';

void main() async {
  // 1. Asegurar que los bindings de Flutter estén listos
  WidgetsFlutterBinding.ensureInitialized();

  // En release, un error al construir una pantalla se muestra como pantalla
  // negra sin ninguna pista (así se veía el fallo de "editar categoría").
  // Esto lo convierte en un mensaje legible y deja el detalle en el log.
  ErrorWidget.builder = (details) {
    debugPrint('Error de UI: ${details.exception}');
    return const _PantallaConError();
  };

  // 2. Cargar variables de entorno desde el archivo .env
  await dotenv.load(fileName: '.env');

  // Preferencias del dispositivo (idioma y moneda principal).
  await AppSettings.instance.load();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final firestore = FirebaseFirestore.instance;
  final authRepository = FirebaseAuthRepository(auth: FirebaseAuth.instance);
  final vaultRepository = FirebaseVaultRepository(firestore: firestore);

  // 2. INICIALIZAR APP DATABASE (Drift)
  final appDatabase = AppDatabase();

  final exchangeRateRepository = HttpExchangeRateRepository();

  final accountDeletionRepository = FirebaseAccountDeletionRepository(
    auth: FirebaseAuth.instance,
    firestore: firestore,
    database: appDatabase,
    vaultRepository: vaultRepository,
  );

  // 6. CORRER LA APP
  runApp(
    MultiBlocProvider(
      providers: [
        RepositoryProvider<AppDatabase>.value(value: appDatabase),
        RepositoryProvider<FirebaseFirestore>.value(value: firestore),
        RepositoryProvider<VaultRepository>.value(value: vaultRepository),
        RepositoryProvider<ExchangeRateRepository>.value(
          value: exchangeRateRepository,
        ),
        RepositoryProvider<AccountDeletionRepository>.value(
          value: accountDeletionRepository,
        ),

        BlocProvider(
          create: (_) => AuthBloc(authRepository)..add(const AuthStarted()),
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Se reconstruye al cambiar idioma/moneda desde Perfil.
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'nidoa',
          locale: AppSettings.instance.locale,
          supportedLocales: const [Locale('es'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const AuthGate(),
        );
      },
    );
  }
}

/// Se muestra en lugar de una pantalla negra cuando un widget falla al
/// construirse en release. No depende de MaterialApp ni de fuentes de red.
class _PantallaConError extends StatelessWidget {
  const _PantallaConError();

  @override
  Widget build(BuildContext context) {
    return const Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: Color(0xFFFDFBFF),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'No se pudo mostrar esta pantalla.\n'
              'Vuelve atrás e inténtalo de nuevo.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Color(0xFF1F2937)),
            ),
          ),
        ),
      ),
    );
  }
}
