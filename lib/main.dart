import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'screens/splash_screen.dart';
import 'services/notification_service.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Loads GEMINI_API_KEY from the gitignored .env file. isOptional keeps the
  // app booting even if the file is missing (the Consult tab shows a banner).
  await dotenv.load(fileName: '.env', isOptional: true);
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  // Prepares the medicine-reminder notification channel and asks for the
  // notification permission so scheduled doses can alert the user on time.
  await NotificationService.instance.init();
  await NotificationService.instance.requestPermissions();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Color(0xFFEBF4F6),
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFFEBF4F6),
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const TBXpertApp());
}

class TBXpertApp extends StatelessWidget {
  const TBXpertApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TBXpert',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        scaffoldBackgroundColor: const Color(0xFFEBF4F6),
      ),
      home: const SplashScreen(),
    );
  }
}
