
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'config/app_config.dart';
import 'auth_gate.dart';
import 'firebase_options.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// Handler untuk pesan FCM ketika aplikasi berada di background.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  // Memastikan Firebase tersedia pada background isolate.
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  debugPrint('Pesan FCM background diterima: ${message.messageId}');
}

/// Titik awal aplikasi Finance Tracker.
Future<void> main() async {
  // Memastikan Flutter siap sebelum menjalankan kode asynchronous.
  WidgetsFlutterBinding.ensureInitialized();

  // Menginisialisasi data format tanggal dan waktu Indonesia.
  await initializeDateFormatting('id_ID', null);

  // Memeriksa apakah konfigurasi Supabase tersedia.
  if (!AppConfig.isConfigured) {
    runApp(const _ConfigErrorApp());
    return;
  }

  // Menginisialisasi Firebase.
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Mendaftarkan handler notifikasi background.
  FirebaseMessaging.onBackgroundMessage(
    firebaseMessagingBackgroundHandler,
  );

  // Menginisialisasi koneksi Supabase.
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabaseAnonKey,
  );

  // Menjalankan aplikasi utama.
  runApp(const MyApp());
}
/// Widget utama aplikasi.
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Finance Tracker',

      // Mengatur tema visual aplikasi.
      theme: ThemeData(
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
      ),

      // Mengatur localization aplikasi.
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],

      // Bahasa utama Indonesia, dengan dukungan bahasa Inggris.
      supportedLocales: const [
        Locale('id'),
        Locale('en'),
      ],

      // AuthGate menentukan halaman berdasarkan status login.
      home: const AuthGate(),
    );
  }
}

/// Halaman yang ditampilkan jika konfigurasi Supabase kosong.
class _ConfigErrorApp extends StatelessWidget {
  const _ConfigErrorApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'SUPABASE_URL / SUPABASE_ANON_KEY kosong.\n'
              'Jalankan aplikasi dengan --dart-define-from-file=env.json',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
