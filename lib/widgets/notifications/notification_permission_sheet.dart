import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/dimens.dart';
import '../../core/constants/theme.dart';
import '../../core/design/app_icons.dart';
import '../../providers/notification_providers.dart';
import '../../widgets/motion/pressable_scale.dart';
import '../../widgets/responsive/adaptive_sheet.dart';

/// Pre-permission modal sheet priming user before system notification dialog is invoked.
class NotificationPermissionSheet extends ConsumerWidget {
  const NotificationPermissionSheet({super.key});

  /// Opens the sheet adaptively.
  static Future<void> show(BuildContext context) {
    return showAdaptiveSheet<void>(
      context: context,
      builder: (ctx) => const NotificationPermissionSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Icon badge
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: palette.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              AppIcons.bellRing,
              size: 28,
              color: palette.accent,
            ),
          ),
          const SizedBox(height: 16),

          // Title
          Text(
            'Stay on track with reminders',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
              letterSpacing: -0.3,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),

          // Body
          Text(
            'Anchor can remind you about exams, deadlines, habits and logging your expenses. You can choose exactly which ones.',
            style: TextStyle(
              fontSize: 14,
              color: palette.textSecondary,
              height: 1.45,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),

          // Action buttons
          SizedBox(
            width: double.infinity,
            height: 44,
            child: PressableScale(
              onTap: () async {
                Navigator.of(context).pop();
                final granted = await ref
                    .read(notificationPermissionProvider.notifier)
                    .requestPermission();
                if (granted && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Reminders turned on',
                        style: TextStyle(color: palette.onAccent),
                      ),
                      backgroundColor: palette.accent,
                      behavior: SnackBarBehavior.floating,
                      duration: const Duration(seconds: 3),
                    ),
                  );
                }
              },
              child: Container(
                decoration: BoxDecoration(
                  color: palette.accent,
                  borderRadius: AppDimens.borderRadiusMd,
                ),
                alignment: Alignment.center,
                child: Text(
                  'Turn on reminders',
                  key: const Key('turn_on_reminders_button'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: palette.onAccent,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),

          TextButton(
            key: const Key('not_now_reminders_button'),
            onPressed: () {
              Navigator.of(context).pop();
              ref.read(notificationPermissionProvider.notifier).dismissNotNow();
            },
            child: Text(
              'Not now',
              style: TextStyle(
                fontSize: 14,
                color: palette.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}
