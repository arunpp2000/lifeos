// Placeholder so the project compiles before Firebase is set up.
//
// Run `flutterfire configure` in the project root to replace this file with
// your project's real options. Until then LifeOS runs in local-only mode
// (everything works offline; sign-in and cloud sync are disabled).
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => throw UnsupportedError(
        'Firebase is not configured. Run `flutterfire configure` to enable sync.',
      );
}
