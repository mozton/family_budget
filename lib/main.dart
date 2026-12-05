import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:family_budget/features/auth/data/repositories/firebase_auth_repository.dart';
import 'package:family_budget/features/auth/presentation/auth_gate.dart';
import 'package:family_budget/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:family_budget/features/auth/presentation/bloc/auth_event.dart';
import 'package:family_budget/features/vault/data/repositories/firebase_vault_repository.dart';
import 'package:family_budget/features/vault/domain/repositories/vault_repository.dart';

import 'package:family_budget/firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'package:family_budget/core/database/app_database.dart';

void main() async {
  // 1. Asegurar que los bindings de Flutter estén listos
  WidgetsFlutterBinding.ensureInitialized();

  // 2. Cargar variables de entorno desde el archivo .env
  await dotenv.load(fileName: '.env');

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final firestore = FirebaseFirestore.instance;
  final authRepository = FirebaseAuthRepository(auth: FirebaseAuth.instance);
  final vaultRepository = FirebaseVaultRepository(firestore: firestore);

  // 2. INICIALIZAR APP DATABASE (Drift)
  final appDatabase = AppDatabase();

  // 6. CORRER LA APP
  runApp(
    MultiBlocProvider(
      providers: [
        RepositoryProvider<AppDatabase>.value(value: appDatabase),
        RepositoryProvider<FirebaseFirestore>.value(value: firestore),
        RepositoryProvider<VaultRepository>.value(value: vaultRepository),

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
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Nuestra Bóveda',
      home: const AuthGate(),
    );
  }
}
