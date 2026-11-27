import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/notification_service.dart';
import '../screens/evidence_gallery_screen.dart';

class NotificationsSheet extends StatelessWidget {
  const NotificationsSheet({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const NotificationsSheet(),
    );
  }

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    final now = DateTime.now();
    final isToday = local.year == now.year && local.month == now.month && local.day == now.day;
    if (isToday) {
      return DateFormat('hh:mm a').format(local);
    }
    return DateFormat('dd MMM, hh:mm a').format(local);
  }

  @override
  Widget build(BuildContext context) {
    final notifService = NotificationService.instance;

    return ListenableBuilder(
      listenable: notifService,
      builder: (context, _) {
        final list = notifService.notifications;

        return SafeArea(
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.75,
            ),
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Handle bar
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      const Icon(Icons.notifications_active_outlined, color: Colors.indigo),
                      const SizedBox(width: 8),
                      const Text(
                        'Approval Notifications',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      if (list.isNotEmpty)
                        TextButton(
                          onPressed: () => notifService.markAllAsRead(),
                          child: const Text('Mark all as read'),
                        ),
                    ],
                  ),
                ),
                const Divider(),

                // Notification Items List
                Expanded(
                  child: list.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.notifications_none, size: 54, color: Colors.grey.shade400),
                                const SizedBox(height: 10),
                                const Text(
                                  'No notifications yet',
                                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black54),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'You will be notified immediately when your evidence or task is approved by admin.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 12, color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          itemCount: list.length,
                          separatorBuilder: (c, i) => const SizedBox(height: 6),
                          itemBuilder: (ctx, idx) {
                            final n = list[idx];
                            final isApproved = n.type == 'approved';
                            final isRejected = n.type == 'rejected';

                            return Material(
                              color: n.isRead ? Colors.grey.shade50 : Colors.indigo.shade50.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(10),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () {
                                  notifService.markAsRead(n.id);
                                  if (n.assignmentId != null) {
                                    Navigator.pop(ctx);
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => EvidenceGalleryScreen(
                                          initialAssignmentId: n.assignmentId,
                                        ),
                                      ),
                                    );
                                  }
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: isApproved
                                              ? Colors.green.shade100
                                              : isRejected
                                                  ? Colors.red.shade100
                                                  : Colors.indigo.shade100,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          isApproved
                                              ? Icons.check_circle
                                              : isRejected
                                                  ? Icons.cancel
                                                  : Icons.info,
                                          size: 20,
                                          color: isApproved
                                              ? Colors.green.shade800
                                              : isRejected
                                                  ? Colors.red.shade800
                                                  : Colors.indigo,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    n.title,
                                                    style: TextStyle(
                                                      fontWeight: n.isRead ? FontWeight.w600 : FontWeight.bold,
                                                      fontSize: 14,
                                                      color: isApproved ? Colors.green.shade900 : Colors.black87,
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  _formatTime(n.timestamp),
                                                  style: const TextStyle(fontSize: 11, color: Colors.black45),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              n.message,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey.shade800,
                                              ),
                                            ),
                                            if (n.assignmentId != null) ...[
                                              const SizedBox(height: 6),
                                              Text(
                                                'Tap to view in Evidence Gallery →',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.indigo.shade700,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      if (!n.isRead)
                                        Container(
                                          margin: const EdgeInsets.only(left: 6, top: 4),
                                          width: 8,
                                          height: 8,
                                          decoration: const BoxDecoration(
                                            color: Colors.indigo,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
