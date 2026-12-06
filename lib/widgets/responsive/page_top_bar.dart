import 'package:flutter/material.dart';

import '../layout/app_page_header.dart';

/// Legacy PageTopBar retained for backwards-compatibility; delegates to [AppPageHeader].
class PageTopBar extends StatelessWidget implements PreferredSizeWidget {
  final Widget title;
  final List<Widget>? actions;
  final Widget? leading;
  final double? height;

  const PageTopBar({
    super.key,
    required this.title,
    this.actions,
    this.leading,
    this.height,
  });

  @override
  Size get preferredSize => Size.fromHeight(height ?? 56.0);

  @override
  Widget build(BuildContext context) {
    final titleString = title is Text ? (title as Text).data ?? '' : '';
    return AppPageHeader(
      title: titleString,
      actions: actions ?? const [],
      height: height,
    );
  }
}

