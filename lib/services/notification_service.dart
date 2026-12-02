
import 'package:supabase_flutter/supabase_flutter.dart';

/// Service untuk membaca dan mengelola notifikasi rumah tangga.
class NotificationService {
  static SupabaseClient get _db => Supabase.instance.client;

  /// Mengambil ID pengguna yang sedang login.
  static String _getCurrentUserId() {
    final user = _db.auth.currentUser;

    if (user == null) {
      throw Exception('Pengguna belum login.');
    }

    return user.id;
  }

  // =========================================================
  // REALTIME
  // =========================================================

  /// Memantau notifikasi milik pengguna yang sedang login.
  ///
  /// Stream akan menerima perubahan ketika ada notifikasi baru
  /// atau ketika status notifikasi berubah.
  static Stream<List<Map<String, dynamic>>> watchNotifications() {
    final userId = _getCurrentUserId();

    return _db
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('recipient_id', userId)
        .order('created_at', ascending: false);
  }

  // =========================================================
  // UNREAD COUNT
  // =========================================================

  /// Menghitung jumlah notifikasi yang belum dibaca.
  static int countUnread(
    List<Map<String, dynamic>> notifications,
  ) {
    return notifications.where((notification) {
      return notification['is_read'] != true;
    }).length;
  }

  // =========================================================
  // MARK AS READ
  // =========================================================

  /// Menandai satu notifikasi sebagai sudah dibaca.
  static Future<void> markAsRead(String notificationId) async {
    final userId = _getCurrentUserId();

    await _db
        .from('notifications')
        .update({'is_read': true})
        .eq('id', notificationId)
        .eq('recipient_id', userId);
  }

  /// Menandai semua notifikasi sebagai sudah dibaca.
  static Future<void> markAllAsRead() async {
    final userId = _getCurrentUserId();

    await _db
        .from('notifications')
        .update({'is_read': true})
        .eq('recipient_id', userId)
        .eq('is_read', false);
  }
}
