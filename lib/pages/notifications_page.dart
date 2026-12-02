
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/notification_service.dart';

/// Halaman untuk menampilkan notifikasi rumah tangga.
class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  String _formatDate(dynamic value) {
    if (value == null) return '';

    final date = DateTime.tryParse(value.toString());

    if (date == null) return '';

    return DateFormat(
      'dd MMM yyyy, HH:mm',
      'id_ID',
    ).format(date.toLocal());
  }

  Future<void> _markAllAsRead(
    BuildContext context,
  ) async {
    try {
      await NotificationService.markAllAsRead();

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Semua notifikasi sudah dibaca.'),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memperbarui notifikasi: $e'),
        ),
      );
    }
  }

  Future<void> _markAsRead(
    BuildContext context,
    String notificationId,
  ) async {
    try {
      await NotificationService.markAsRead(notificationId);
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memperbarui notifikasi: $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        actions: [
          TextButton(
            onPressed: () => _markAllAsRead(context),
            child: const Text('Baca semua'),
          ),
        ],
      ),

      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: NotificationService.watchNotifications(),

        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Gagal memuat notifikasi.'),
            );
          }

          if (snapshot.connectionState ==
                  ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final notifications = snapshot.data ?? [];

          if (notifications.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.notifications_none,
                    size: 64,
                    color: Colors.grey,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Belum ada notifikasi',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Aktivitas rumah tangga akan muncul di sini.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: notifications.length,

            separatorBuilder: (_, _) =>
                const SizedBox(height: 8),

            itemBuilder: (context, index) {
              final notification = notifications[index];

              final id = notification['id'].toString();
              final title =
                  notification['title']?.toString() ??
                  'Notifikasi';
              final message =
                  notification['message']?.toString() ?? '';
              final isRead =
                  notification['is_read'] == true;

              return Card(
                elevation: 0,
                color: isRead
                    ? Theme.of(context).colorScheme.surface
                    : Theme.of(context)
                        .colorScheme
                        .primaryContainer
                        .withValues(alpha: 0.35),

                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isRead
                        ? Colors.grey.shade200
                        : Theme.of(context)
                            .colorScheme
                            .primary
                            .withValues(alpha: 0.12),
                    child: Icon(
                      isRead
                          ? Icons.notifications_none
                          : Icons.notifications_active,
                      color: isRead
                          ? Colors.grey
                          : Theme.of(context).colorScheme.primary,
                    ),
                  ),

                  title: Text(
                    title,
                    style: TextStyle(
                      fontWeight: isRead
                          ? FontWeight.normal
                          : FontWeight.bold,
                    ),
                  ),

                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text(message),
                      const SizedBox(height: 6),
                      Text(
                        _formatDate(notification['created_at']),
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall,
                      ),
                    ],
                  ),

                  trailing: isRead
                      ? null
                      : Icon(
                          Icons.circle,
                          size: 10,
                          color: Theme.of(context).colorScheme.primary,
                        ),

                  onTap: isRead
                      ? null
                      : () => _markAsRead(context, id),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
