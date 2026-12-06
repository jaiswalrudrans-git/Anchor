import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/dimens.dart';
import '../../core/constants/theme.dart';
import '../../core/design/app_icons.dart';
import '../../core/services/notification_service.dart';
import '../../providers/notification_providers.dart';
import 'notification_permission_sheet.dart';

/// Gentle one-time hint banner shown on Habits or Expenses when reminders are not active.
class NotificationHintBanner extends ConsumerStatefulWidget {
  final String title;

  const NotificationHintBanner({
    super.key,
    this.title = 'Turn on reminders so you don\'t forget',
  });

  @override
  ConsumerState<NotificationHintBanner> createState() =>
      _NotificationHintBannerState();
}

class _NotificationHintBannerState
    extends ConsumerState<NotificationHintBanner> {
  bool _dismissed = false;

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return const SizedBox.shrink();

    final status = ref.watch(notificationPermissionProvider);
    if (status == NotificationPermissionStatus.granted) {
      return const SizedBox.shrink();
    }

    final palette = context.palette;

    return Container(
      margin: const EdgeInsets.only(bottom: 16.0),
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: AppDimens.borderRadiusMd,
        border: Border.all(
          color: palette.border,
          width: AppDimens.hairline,
        ),
      ),
      child: Row(
        children: [
          Icon(
            AppIcons.bell,
            size: AppIcons.size20,
            color: palette.accent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: palette.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            key: const Key('notification_hint_turn_on_button'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              backgroundColor: palette.accentSoft,
            ),
            onPressed: () async {
              if (status == NotificationPermissionStatus.systemOff) {
                await ref
                    .read(notificationServiceProvider)
                    .openNotificationSettings();
              } else {
                NotificationPermissionSheet.show(context);
              }
            },
            child: Text(
              'Turn on',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: palette.accent,
              ),
            ),
          ),
          IconButton(
            icon: Icon(AppIcons.close, size: 16, color: palette.textMuted),
            splashRadius: 16,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
            onPressed: () {
              setState(() {
                _dismissed = true;
              });
            },
          ),
        ],
      ),
    );
  }
}
