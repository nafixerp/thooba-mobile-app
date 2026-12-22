import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/models.dart' as m;
import '../../services/api_service.dart';
import '../../widgets/common.dart';

/// Wishes, reminders and other messages from the shop, newest first.
/// Opening the screen marks everything shown as read.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<m.AppNotification> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _error = null);
    try {
      final items = await Api.customer.notifications();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
      _markAllRead(items);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  /// Fire and forget: a failure only means the badge shows them again.
  void _markAllRead(List<m.AppNotification> items) {
    for (final n in items.where((n) => !n.isRead)) {
      Api.customer.markNotificationRead(n.id).catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _error != null
                  ? ListView(
                      children: [ErrorState(message: _error!, onRetry: _load)],
                    )
                  : _items.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 80),
                        EmptyState(
                          icon: Icons.notifications_none,
                          title: 'No notifications yet',
                          message:
                              'Birthday and anniversary wishes, payment reminders and offers will appear here.',
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => _NotificationCard(_items[i]),
                    ),
            ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard(this.n);

  final m.AppNotification n;

  IconData get _icon {
    if (n.kind == 'anniversary') return Icons.favorite;
    if (n.isWish) return Icons.cake;
    if (n.type == 'REMINDER') return Icons.event_note;
    if (n.type == 'OFFER') return Icons.local_offer_outlined;
    if (n.type == 'GOLD_RATE') return Icons.trending_up;
    return Icons.notifications_outlined;
  }

  @override
  Widget build(BuildContext context) {
    // Wishes get the gold greeting-card look; everything else a plain card.
    if (n.isWish) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.ink, Color(0xFF2E2716)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: AppColors.gold.withValues(alpha: 0.2),
              child: Icon(_icon, color: AppColors.goldLight),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.title,
                    style: const TextStyle(
                      color: AppColors.goldLight,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    n.message,
                    style: const TextStyle(color: Colors.white, height: 1.4),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    Fmt.date(n.sentAt),
                    style: const TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(_icon, color: AppColors.gold),
        title: Text(
          n.title,
          style: TextStyle(
            fontWeight: n.isRead ? FontWeight.w600 : FontWeight.w800,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('${n.message}\n${Fmt.date(n.sentAt)}'),
        ),
        isThreeLine: true,
      ),
    );
  }
}
