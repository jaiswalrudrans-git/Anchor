import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/app_log.dart';
import '../widgets/quick_add/quick_add_sheet.dart';
import 'notification_router.dart';

/// Actions recognized by Anchor custom deep links (`anchor://...`).
enum DeepLinkAction {
  home,
  academics,
  expenses,
  habits,
  quickAdd,
  killIdle,
  unknown,
}

/// Structured representation of an incoming Anchor deep link.
class ParsedDeepLink {
  final DeepLinkAction action;
  final QuickAddType? quickAddType;

  const ParsedDeepLink(this.action, {this.quickAddType});
}

/// Pure parser for `anchor://` URIs.
ParsedDeepLink parseAnchorDeepLink(Uri uri) {
  if (uri.scheme != 'anchor') {
    return const ParsedDeepLink(DeepLinkAction.unknown);
  }

  final target = (uri.host.isNotEmpty ? uri.host : uri.path)
      .replaceAll('/', '')
      .toLowerCase();

  switch (target) {
    case 'home':
      return const ParsedDeepLink(DeepLinkAction.home);
    case 'academics':
      return const ParsedDeepLink(DeepLinkAction.academics);
    case 'expenses':
      return const ParsedDeepLink(DeepLinkAction.expenses);
    case 'habits':
      return const ParsedDeepLink(DeepLinkAction.habits);
    case 'quickadd':
      final typeStr = uri.queryParameters['type']?.toLowerCase();
      QuickAddType? type;
      if (typeStr == 'task' || typeStr == 'todo') {
        type = QuickAddType.todo;
      } else if (typeStr == 'assignment') {
        type = QuickAddType.assignment;
      } else if (typeStr == 'exam') {
        type = QuickAddType.exam;
      } else if (typeStr == 'expense') {
        type = QuickAddType.expense;
      } else if (typeStr == 'habit') {
        type = QuickAddType.habit;
      }
      return ParsedDeepLink(DeepLinkAction.quickAdd, quickAddType: type);
    case 'killidle':
      return const ParsedDeepLink(DeepLinkAction.killIdle);
    default:
      return const ParsedDeepLink(DeepLinkAction.unknown);
  }
}

/// Service managing `anchor://` deep-link subscription and routing.
class DeepLinkService {
  final AppLinks _appLinks;
  StreamSubscription<Uri>? _sub;

  DeepLinkService({AppLinks? appLinks}) : _appLinks = appLinks ?? AppLinks();

  /// Starts listening to deep links and handles initial launch link.
  void init({
    required BuildContext Function() contextGetter,
    required WidgetRef ref,
  }) {
    _sub?.cancel();
    _sub = _appLinks.uriLinkStream.listen(
      (uri) => _route(uri, contextGetter, ref),
      onError: (e) => AppLog.e('DeepLinkService stream error', e),
    );

    _appLinks.getInitialLink().then((uri) {
      if (uri != null) {
        _route(uri, contextGetter, ref);
      }
    }).catchError((e) {
      AppLog.e('DeepLinkService getInitialLink error', e);
    });
  }

  void _route(
    Uri uri,
    BuildContext Function() contextGetter,
    WidgetRef ref,
  ) {
    NotificationRouter.handlePayload(
      payload: uri.toString(),
      contextGetter: contextGetter,
      ref: ref,
    );
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
  }
}
