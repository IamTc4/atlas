import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'pages/splash_screen.dart';
import 'pages/sign_in.dart';
import 'pages/swasthya_home.dart';
import 'pages/citizen_flow.dart';
import 'pages/worker_flow.dart';
import 'pages/notification_service.dart';

// 🔥 Background FCM handler (unchanged)
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint('🔥 Background notification: ${message.notification?.title}');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // System UI overlay style — white status bar icons on green
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Color(0xFF1B5E20),
    statusBarIconBrightness: Brightness.light,
  ));

  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  runApp(const SwasthyaSaathiApp());
}

class SwasthyaSaathiApp extends StatelessWidget {
  const SwasthyaSaathiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<NotificationService>(
      create: (_) {
        final service = NotificationService();
        service.initialize().catchError((error) {
          debugPrint('❌ NotificationService init failed: $error');
        });
        return service;
      },
      child: MaterialApp(
        title: 'Swasthya Saathi',
        debugShowCheckedModeBanner: false,

        // ── Theme ────────────────────────────────────────────────────────
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF1B5E20),
            primary: const Color(0xFF1B5E20),
            secondary: const Color(0xFFB71C1C),
            brightness: Brightness.light,
          ),
          textTheme: GoogleFonts.notoSansTextTheme(),
          useMaterial3: true,
          appBarTheme: AppBarTheme(
            elevation: 0,
            centerTitle: true,
            backgroundColor: const Color(0xFF1B5E20),
            foregroundColor: Colors.white,
            titleTextStyle: GoogleFonts.notoSans(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
          pageTransitionsTheme: const PageTransitionsTheme(
            builders: {
              TargetPlatform.android: ZoomPageTransitionsBuilder(),
              TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
            },
          ),
        ),

        // ── Routes ───────────────────────────────────────────────────────
        home: const SplashScreen(),
        routes: {
          '/signin': (context) => const SignInPage(),
          '/home': (context) => const SwasthyaHomePage(),
          '/citizen': (context) => CitizenFlowPage(language: swasthyaLanguage),
          '/worker': (context) => WorkerFlowPage(language: swasthyaLanguage),
        },

        // ── Global text scale clamp ───────────────────────────────────────
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(
                MediaQuery.of(context).textScaleFactor.clamp(0.8, 1.2),
              ),
            ),
            child: child!,
          );
        },
      ),
    );
  }
}