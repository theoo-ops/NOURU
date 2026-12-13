import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

/// Which Firebase backend the app talks to.
///
/// Default: the real project (`nouru-8f4c2`).
///
/// Local development against the Emulator Suite (no production data touched):
///
///   firebase emulators:start                       # from the repo root
///   flutter run -d chrome --dart-define=USE_EMULATORS=true
///
/// On a physical device, also pass `--dart-define=EMULATOR_HOST=<your PC's LAN IP>`.
class FirebaseEnv {
  FirebaseEnv._();

  static const bool useEmulators = bool.fromEnvironment('USE_EMULATORS');

  /// Must match the `default` project in `.firebaserc`. The `demo-` prefix
  /// guarantees the emulators can never reach a real Firebase project.
  static const String emulatorProjectId = 'demo-nouru';

  static const String _hostOverride = String.fromEnvironment('EMULATOR_HOST');

  static const int authPort = 9099;
  static const int firestorePort = 8080;

  /// The Android emulator reaches the host PC at 10.0.2.2.
  static String get emulatorHost {
    if (_hostOverride.isNotEmpty) return _hostOverride;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return '10.0.2.2';
    }
    return 'localhost';
  }

  /// Initializes Firebase and, in emulator mode, points Auth and Firestore
  /// at the local emulators. Call once, before `runApp`.
  static Future<void> initialize() async {
    final base = DefaultFirebaseOptions.currentPlatform;
    if (!useEmulators) {
      await Firebase.initializeApp(options: base);
      return;
    }

    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: base.apiKey,
        appId: base.appId,
        messagingSenderId: base.messagingSenderId,
        projectId: emulatorProjectId,
        authDomain: base.authDomain,
        storageBucket: base.storageBucket,
        iosClientId: base.iosClientId,
        iosBundleId: base.iosBundleId,
      ),
    );

    final host = emulatorHost;
    await FirebaseAuth.instance.useAuthEmulator(host, authPort);
    FirebaseFirestore.instance.useFirestoreEmulator(host, firestorePort);
    debugPrint('NOURU: using Firebase emulators at $host '
        '(auth:$authPort, firestore:$firestorePort, project:$emulatorProjectId)');
  }
}
