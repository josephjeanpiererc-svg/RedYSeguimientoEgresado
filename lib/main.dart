import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    final auth = FirebaseAuth.instance;
    if (kIsWeb) {
      await auth.setPersistence(Persistence.SESSION);
    } else {
      const sessionMarker = 'mobile_app_session_active';
      final preferences = await SharedPreferences.getInstance();
      if (preferences.getBool(sessionMarker) ?? false) {
        await auth.signOut();
      }
      final markerSaved = await preferences.setBool(sessionMarker, true);
      if (!markerSaved) {
        throw StateError('No se pudo preparar el cierre de sesión al salir.');
      }
    }
    await auth.authStateChanges().first;
    runApp(const MyApp());
  } on StateError catch (error) {
    runApp(FirebaseSetupErrorApp(message: error.message));
  } on FirebaseException catch (error) {
    runApp(FirebaseSetupErrorApp(message: error.message ?? error.code));
  }
}

class FirebaseSetupErrorApp extends StatelessWidget {
  const FirebaseSetupErrorApp({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'No se pudo iniciar Firebase.\n$message\n\n'
              'Ejecuta flutterfire configure y vuelve a configurar la app.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
