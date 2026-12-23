import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/notification_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class NotificationsScreen extends StatelessWidget {
  NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<NotificationController>();

    return Container(
      width: 380,
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: C.cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // Header
        Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 14, 14),
          decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: C.cardBorder))),
          child: Row(children: [
            const Icon(Icons.notifications_rounded,
                color: AppColors.primary, size: 18),
            const SizedBox(width: 8),
            Text('Notifications',
                style: TextStyle(
                    color: C.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w700)),
            const Spacer(),
            Obx(() => ctrl.unreadCount > 0
                ? GestureDetector(
                    onTap: ctrl.markAllRead,
                    child: Text('Mark all read',
                        style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)))
                : const SizedBox.shrink()),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: ctrl.clearAll,
              child: Icon(Icons.delete_outline_rounded,
                  color: C.textSub, size: 16),
            ),
          ]),
        ),

        // List
        Flexible(
          child: Obx(() {
            if (ctrl.notifications.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(40),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('🔔', style: TextStyle(fontSize: 40)),
                  const SizedBox(height: 12),
                  Text('All caught up!',
                      style: TextStyle(
                          color: C.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text('No new notifications',
                      style: TextStyle(
                          color: C.textSub, fontSize: 12)),
                ]),
              );
            }
            return ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 6),
              itemCount: ctrl.notifications.length,
              separatorBuilder: (_, __) =>
                  Divider(color: C.cardBorder, height: 1),
              itemBuilder: (_, i) {
                final n = ctrl.notifications[i];
                return _NotifTile(notif: n, ctrl: ctrl);
              },
            );
          }),
        ),
      ]),
    );
  }
}

class _NotifTile extends StatelessWidget {
  final AppNotif notif;
  final NotificationController ctrl;
  _NotifTile({required this.notif, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: Key(notif.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => ctrl.remove(notif.id),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: AppColors.red.withOpacity(0.1),
        child: const Icon(Icons.delete_rounded, color: AppColors.red, size: 18),
      ),
      child: GestureDetector(
        onTap: () => ctrl.markRead(notif.id),
        child: Container(
          color:
              notif.isRead ? Colors.transparent : notif.color.withOpacity(0.04),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: notif.color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(notif.icon, color: notif.color, size: 17),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: Text(notif.title,
                            style: TextStyle(
                                color: C.text,
                                fontSize: 13,
                                fontWeight: notif.isRead
                                    ? FontWeight.w400
                                    : FontWeight.w600)),
                      ),
                      if (!notif.isRead)
                        Container(
                          width: 7,
                          height: 7,
                          margin: const EdgeInsets.only(left: 6),
                          decoration: BoxDecoration(
                              color: notif.color, shape: BoxShape.circle),
                        ),
                    ]),
                    const SizedBox(height: 3),
                    Text(notif.body,
                        style: TextStyle(
                            color: C.textSub, fontSize: 11),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text(notif.timeAgo,
                        style: TextStyle(
                            color: C.textMuted, fontSize: 10)),
                  ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ── Bell icon widget — drop this anywhere in the header ──────────────────────

class NotificationBell extends StatelessWidget {
  NotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<NotificationController>();

    return GestureDetector(
      onTap: () => _showPanel(context, ctrl),
      child: Obx(() {
        final count = ctrl.unreadCount;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: C.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: C.cardBorder),
              ),
              child: Icon(
                count > 0
                    ? Icons.notifications_rounded
                    : Icons.notifications_outlined,
                color: count > 0 ? AppColors.primary : C.textSub,
                size: 18,
              ),
            ),
            if (count > 0)
              Positioned(
                top: -4,
                right: -4,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.red,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    count > 9 ? '9+' : '$count',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }

  void _showPanel(BuildContext context, NotificationController ctrl) {
    final RenderBox button = context.findRenderObject() as RenderBox;
    final RenderBox overlay =
        Navigator.of(context).overlay!.context.findRenderObject() as RenderBox;
    final Offset position =
        button.localToGlobal(Offset.zero, ancestor: overlay);

    showDialog(
      context: context,
      barrierColor: Colors.transparent,
      barrierDismissible: true,
      builder: (_) => Stack(
        children: [
          Positioned(
            top: position.dy + 44,
            right: MediaQuery.of(context).size.width - position.dx - 36,
            child: NotificationsScreen(),
          ),
        ],
      ),
    );
  }
}
