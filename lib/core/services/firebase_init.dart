import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';

/// Initializes Firebase if it has been configured. Returns false (local-only
/// mode) instead of throwing when it hasn't.
Future<bool> initFirebase() async {
  try {
    if (Firebase.apps.isNotEmpty) return true;
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    return true;
  } catch (e) {
    debugPrint('Firebase unavailable — running in local-only mode. ($e)');
    return false;
  }
}
