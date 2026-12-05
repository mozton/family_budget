import 'package:firebase_auth/firebase_auth.dart';
import 'package:family_budget/features/auth/domain/entities/app_user.dart';
import 'package:family_budget/features/auth/domain/repositories/auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  final FirebaseAuth _auth;

  FirebaseAuthRepository({required FirebaseAuth auth}) : _auth = auth;

  @override
  Stream<AppUser?> authStateChanges() {
    return _auth.authStateChanges().map(_toAppUser);
  }

  @override
  AppUser? get currentUser => _toAppUser(_auth.currentUser);

  @override
  Future<void> signIn({required String email, required String password}) {
    return _run(
      () => _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      ),
    );
  }

  @override
  Future<void> register({required String email, required String password}) {
    return _run(
      () => _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      ),
    );
  }

  @override
  Future<void> updateDisplayName(String displayName) {
    return _run(() async {
      final user = _auth.currentUser;
      if (user == null) {
        throw const AuthException('No hay una sesión activa.');
      }
      await user.updateDisplayName(displayName.trim());
    });
  }

  @override
  Future<void> sendEmailVerification() {
    return _run(() async {
      final user = _auth.currentUser;
      if (user == null) {
        throw const AuthException('No hay una sesión activa.');
      }
      if (!user.emailVerified) {
        await user.sendEmailVerification();
      }
    });
  }

  @override
  Future<void> sendPasswordResetEmail(String email) {
    return _run(() => _auth.sendPasswordResetEmail(email: email.trim()));
  }

  @override
  Future<void> signOut() {
    return _run(_auth.signOut);
  }

  AppUser? _toAppUser(User? user) {
    if (user == null) {
      return null;
    }
    return AppUser(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
      photoUrl: user.photoURL,
      emailVerified: user.emailVerified,
    );
  }

  Future<void> _run(Future<dynamic> Function() action) async {
    try {
      await action();
    } on FirebaseAuthException catch (e) {
      throw AuthException(_friendlyMessage(e));
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(
        'No se pudo completar la operación. Revisa tu conexión e inténtalo de nuevo.',
      );
    }
  }

  String _friendlyMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'El correo electrónico no es válido.';
      case 'user-disabled':
        return 'Esta cuenta ha sido deshabilitada.';
      case 'user-not-found':
        return 'No existe una cuenta con ese correo.';
      case 'wrong-password':
        return 'La contraseña es incorrecta.';
      case 'invalid-credential':
        return 'Correo o contraseña incorrectos.';
      case 'email-already-in-use':
        return 'Ya existe una cuenta con ese correo.';
      case 'weak-password':
        return 'La contraseña debe tener al menos 6 caracteres.';
      case 'operation-not-allowed':
        return 'El inicio de sesión con correo no está habilitado en Firebase.';
      case 'too-many-requests':
        return 'Demasiados intentos. Espera un momento e inténtalo otra vez.';
      case 'network-request-failed':
        return 'No hay conexión a internet. Inténtalo de nuevo.';
      default:
        return e.message ?? 'Ocurrió un error de autenticación.';
    }
  }
}
