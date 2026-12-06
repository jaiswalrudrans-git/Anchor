import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/app_log.dart';
import '../providers/home_providers.dart';
import '../screens/home/widgets/kill_idle_dialog.dart';
import '../screens/main_shell.dart';
import '../widgets/quick_add/quick_add_sheet.dart';
import 'deep_link_service.dart';

/// Routes notification tap payloads into appropriate screens/actions.
class NotificationRouter {
  /// Routes an Anchor payload string (e.g. `anchor://habits`).
  static void handlePayload({
    required String? payload,
    required BuildContext Function() contextGetter,
    required WidgetRef ref,
  }) {
    if (payload == null || payload.isEmpty) return;

    try {
      final uri = Uri.parse(payload);
      final parsed = parseAnchorDeepLink(uri);
      if (parsed.action == DeepLinkAction.unknown) return;

      AppLog.d('NotificationRouter: handling payload $payload -> ${parsed.action}');
      final nav = ref.read(mainNavIndexProvider.notifier);

      switch (parsed.action) {
        case DeepLinkAction.home:
          nav.setIndex(0);
          break;
        case DeepLinkAction.academics:
          nav.setIndex(1);
          break;
        case DeepLinkAction.expenses:
          nav.setIndex(2);
          break;
        case DeepLinkAction.habits:
          nav.setIndex(3);
          break;
        case DeepLinkAction.quickAdd:
          try {
            final ctx = contextGetter();
            QuickAddSheet.show(ctx, initialType: parsed.quickAddType);
          } catch (e) {
            AppLog.e('NotificationRouter: failed to open QuickAddSheet', e);
          }
          break;
        case DeepLinkAction.killIdle:
          nav.setIndex(0);
          final isUnlocked = ref.read(killIdleUnlockedProvider);
          if (isUnlocked) {
            try {
              final ctx = contextGetter();
              KillIdleDialog.show(ctx);
            } catch (e) {
              AppLog.e('NotificationRouter: failed to open KillIdleDialog', e);
            }
          }
          break;
        case DeepLinkAction.unknown:
          break;
      }
    } catch (e) {
      AppLog.e('NotificationRouter error parsing payload: $payload', e);
    }
  }
}
