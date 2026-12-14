class AppUser {
  const AppUser({required this.uid, this.email, this.displayName});

  final String uid;
  final String? email;
  final String? displayName;
}

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class AuthRepository {
  /// False when Firebase isn't configured (local-only mode).
  bool get isAvailable;

  Stream<AppUser?> authStateChanges();

  AppUser? get currentUser;

  Future<void> signIn({required String email, required String password});

  Future<void> signUp({required String email, required String password, String? name});

  Future<void> sendPasswordReset(String email);

  Future<void> signOut();

  /// Firebase ID token for calling the secure backend.
  Future<String?> idToken();
}

/// Used when Firebase isn't configured. Everything stays on device.
class UnavailableAuthRepository implements AuthRepository {
  const UnavailableAuthRepository();

  static const _message =
      'Cloud sync is not configured. Run `flutterfire configure` and rebuild the app.';

  @override
  bool get isAvailable => false;

  @override
  Stream<AppUser?> authStateChanges() => Stream.value(null);

  @override
  AppUser? get currentUser => null;

  @override
  Future<String?> idToken() async => null;

  @override
  Future<void> sendPasswordReset(String email) => throw const AuthFailure(_message);

  @override
  Future<void> signIn({required String email, required String password}) => throw const AuthFailure(_message);

  @override
  Future<void> signOut() async {}

  @override
  Future<void> signUp({required String email, required String password, String? name}) =>
      throw const AuthFailure(_message);
}
