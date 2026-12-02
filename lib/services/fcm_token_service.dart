
import 'package:flutter/foundation.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Mengelola pendaftaran dan penyimpanan token FCM.
class FcmTokenService {
  static SupabaseClient get _db => Supabase.instance.client;

  /// Meminta izin, mendaftarkan perangkat, dan mendengarkan token.
  static Future<void> initialize() async {
    final user = _db.auth.currentUser;

    // Jangan mendaftarkan token jika belum login.
    if (user == null) return;

    final messaging = FirebaseMessaging.instance;

    // Meminta izin notifikasi.
    final settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    debugPrint(
      'Status izin notifikasi: ${settings.authorizationStatus}',
    );

    // Mendengarkan token baru dari Firebase.
    messaging.onRegistered.listen((token) {
      saveToken(token);
    });

    // Mendaftarkan perangkat ke Firebase Messaging.
    await messaging.register();
  }

  /// Menyimpan token ke Supabase.
  static Future<void> saveToken(String token) async {
    final user = _db.auth.currentUser;

    if (user == null) return;

    try {
      await _db.from('user_fcm_tokens').upsert(
        {
          'user_id': user.id,
          'fcm_token': token,
          'device_name': 'Android',
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'user_id,fcm_token',
      );

      debugPrint('FCM Token berhasil disimpan ke Supabase.');
    } catch (error) {
      debugPrint('Gagal menyimpan FCM Token: $error');
    }
  }
}
