import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'models.dart';
import 'store.dart';
import 'alerts.dart';
import 'screens/auth_gate.dart';
import 'screens/home_shell.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    } catch (_) {}
  }

  bool fbReady = false;
  FirebaseFirestore? dataDb;
  try {
    final dataApp = await Firebase.initializeApp(
      name: 'aaj_data',
      options: const FirebaseOptions(
        apiKey: AppConst.firebaseApiKey,
        authDomain: AppConst.firebaseAuthDomain,
        projectId: AppConst.firebaseProjectId,
        storageBucket: AppConst.firebaseStorageBucket,
        messagingSenderId: AppConst.firebaseSenderId,
        appId: AppConst.firebaseAppId,
      ),
    );
    dataDb = FirebaseFirestore.instanceFor(app: dataApp);
    fbReady = true;
  } catch (_) {}

  await AlertsService.init();
  final store = ClinicStore();
  await store.init(fbReady, db: dataDb);
  runApp(AajClinicApp(store: store));
}

class AajClinicApp extends StatelessWidget {
  final ClinicStore store;
  const AajClinicApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final baseTheme = ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.ivory,
      colorScheme: ColorScheme.fromSeed(seedColor: AppColors.obsidian, primary: AppColors.obsidian, secondary: AppColors.gold),
      textTheme: GoogleFonts.tajawalTextTheme(),
    );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'عَاج — إدارة عيادة الأسنان',
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: baseTheme,
      home: AnimatedBuilder(
        animation: store,
        builder: (_, __) {
          if (store.currentDoc == null) return AuthGateScreen(store: store);
          if (!store.isSubscribed) return SubscriptionGateScreen(store: store);
          return HomeShellScreen(store: store);
        },
      ),
    );
  }
}
