import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/dimens.dart';
import '../../core/constants/motion.dart';
import '../../core/constants/theme.dart';
import '../../core/design/app_icons.dart';
import '../../core/utils/responsive.dart';
import '../profile/profile_avatar.dart';
import '../profile/profile_menu.dart';
import 'app_page_header.dart';

/// Sliver large collapsing header for phone viewports (< 600 dp).
///
/// Renders a pinned 56 dp slim top row with right-aligned actions
/// (`[page actions, refresh, avatar]` in the exact same slots as [AppPageHeader])
/// and a large left-aligned title block (`display` style, optional `caption`)
/// that collapses smoothly over [collapseDistance] (~48 dp) into the slim top row.
class LargeTitleHeader extends StatefulWidget {
  /// Large title displayed when expanded (e.g. "Good evening" on Home, or tab name).
  final String title;

  /// Slim title displayed in the pinned top row when collapsed. Defaults to [title].
  final String? slimTitle;

  /// Optional caption rendered below the large title (e.g. date string on Home).
  final String? subtitle;

  /// Optional page-specific header actions (e.g. "+ New Habit" or "+ Log").
  final List<Widget> actions;

  /// Refresh callback for the header refresh button and Ctrl+R / F5 shortcuts.
  final FutureOr<void> Function()? onRefresh;

  /// Optional key for the profile avatar button.
  final Key? avatarKey;

  /// Optional key for the refresh button.
  final Key? refreshKey;

  /// Scroll distance in logical pixels over which the large title collapses.
  final double collapseDistance;

  const LargeTitleHeader({
    super.key,
    required this.title,
    this.slimTitle,
    this.subtitle,
    this.actions = const [],
    this.onRefresh,
    this.avatarKey,
    this.refreshKey,
    this.collapseDistance = 48.0,
  });

  /// Computes normalized collapse progress `[0.0, 1.0]` for a given [shrinkOffset].
  static double computeCollapseProgress(
    double shrinkOffset, {
    double collapseDistance = 48.0,
  }) {
    if (collapseDistance <= 0) return 1.0;
    return (shrinkOffset / collapseDistance).clamp(0.0, 1.0);
  }

  /// Opacity of the slim title in the pinned top row.
  static double slimTitleOpacity(double progress) {
    return ((progress - 0.5) / 0.5).clamp(0.0, 1.0);
  }

  /// Opacity of the large title block.
  static double largeTitleOpacity(double progress) {
    return (1.0 - (progress * 1.6)).clamp(0.0, 1.0);
  }

  /// Opacity of the bottom hairline divider (appears only when collapsed).
  static double hairlineOpacity(double progress) {
    return ((progress - 0.8) / 0.2).clamp(0.0, 1.0);
  }

  /// Snaps a [ScrollController] to either 0 or [collapseDistance] with [Springs.snappy]
  /// when a user drag ends partway through the collapse range.
  static void handleScrollEnd(
    ScrollEndNotification notification,
    ScrollController controller, {
    required BuildContext context,
    double collapseDistance = 48.0,
  }) {
    if (notification.dragDetails == null || !controller.hasClients) return;
    final offset = controller.offset;
    if (offset <= 0.0 || offset >= collapseDistance) return;

    final target = offset < (collapseDistance * 0.5) ? 0.0 : collapseDistance;
    final reduced = Motion.reduced(context);

    scheduleMicrotask(() {
      if (!controller.hasClients) return;
      if (reduced) {
        controller.jumpTo(target);
      } else {
        controller.animateTo(
          target,
          duration: Springs.snappy.duration,
          curve: Springs.snappy.curve,
        );
      }
    });
  }

  @override
  State<LargeTitleHeader> createState() => _LargeTitleHeaderState();
}

class _LargeTitleHeaderState extends State<LargeTitleHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rotationController;
  bool _isRefreshing = false;
  bool _isAvatarHovered = false;
  bool _isAvatarFocused = false;
  bool _isRefreshHovered = false;
  bool _isRefreshFocused = false;

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
  }

  @override
  void dispose() {
    _rotationController.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    if (_isRefreshing || widget.onRefresh == null) return;
    final disableAnimations = Motion.reduced(context);

    setState(() => _isRefreshing = true);
    if (!disableAnimations) {
      _rotationController.repeat();
    }

    try {
      await widget.onRefresh!();
    } finally {
      if (mounted) {
        if (!disableAnimations) {
          _rotationController.stop();
          _rotationController.reset();
        }
        setState(() => _isRefreshing = false);
      }
    }
  }

  Widget _buildAvatar(BuildContext context) {
    final palette = context.palette;
    final focusBorder = _isAvatarFocused
        ? Border.all(color: palette.accent, width: 2.0)
        : null;
    final hoverOverlay = _isAvatarHovered
        ? palette.textPrimary.withValues(alpha: 0.06)
        : Colors.transparent;

    return SizedBox(
      width: AppDimens.headerAvatarSize,
      height: AppDimens.headerAvatarSize,
      child: OverflowBox(
        minWidth: AppDimens.headerAvatarTapSize,
        minHeight: AppDimens.headerAvatarTapSize,
        maxWidth: AppDimens.headerAvatarTapSize,
        maxHeight: AppDimens.headerAvatarTapSize,
        child: FocusableActionDetector(
          key: widget.avatarKey ?? const Key('app_header_avatar'),
          mouseCursor: SystemMouseCursors.click,
          onShowHoverHighlight: (hover) {
            if (mounted) setState(() => _isAvatarHovered = hover);
          },
          onShowFocusHighlight: (focus) {
            if (mounted) setState(() => _isAvatarFocused = focus);
          },
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) => ProfileMenu.show(context),
            ),
          },
          child: Tooltip(
            message: 'Profile and appearance',
            child: Semantics(
              button: true,
              label: 'Profile and appearance',
              child: InkWell(
                onTap: () => ProfileMenu.show(context),
                customBorder: const CircleBorder(),
                hoverColor: Colors.transparent,
                focusColor: Colors.transparent,
                splashColor: palette.accentSoft,
                child: SizedBox(
                  width: AppDimens.headerAvatarTapSize,
                  height: AppDimens.headerAvatarTapSize,
                  child: Center(
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        const ProfileAvatar(size: AppDimens.headerAvatarSize),
                        if (_isAvatarHovered)
                          Container(
                            width: AppDimens.headerAvatarSize,
                            height: AppDimens.headerAvatarSize,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: hoverOverlay,
                            ),
                          ),
                        if (focusBorder != null)
                          Container(
                            width: AppDimens.headerAvatarSize + 4.0,
                            height: AppDimens.headerAvatarSize + 4.0,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: focusBorder,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRefreshButton(BuildContext context) {
    final palette = context.palette;
    final focusBorder = _isRefreshFocused
        ? BorderSide(color: palette.accent, width: 2.0)
        : BorderSide.none;
    final hoverOverlay = _isRefreshHovered
        ? palette.textPrimary.withValues(alpha: 0.06)
        : Colors.transparent;

    return SizedBox(
      width: AppDimens.headerRefreshIconSize,
      height: AppDimens.headerRefreshIconSize,
      child: OverflowBox(
        minWidth: AppDimens.headerRefreshTapSize,
        minHeight: AppDimens.headerRefreshTapSize,
        maxWidth: AppDimens.headerRefreshTapSize,
        maxHeight: AppDimens.headerRefreshTapSize,
        child: FocusableActionDetector(
          key: widget.refreshKey ?? const Key('app_header_refresh_button'),
          enabled: widget.onRefresh != null && !_isRefreshing,
          mouseCursor: _isRefreshing
              ? SystemMouseCursors.basic
              : SystemMouseCursors.click,
          onShowHoverHighlight: (hover) {
            if (mounted) setState(() => _isRefreshHovered = hover);
          },
          onShowFocusHighlight: (focus) {
            if (mounted) setState(() => _isRefreshFocused = focus);
          },
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) => _handleRefresh(),
            ),
          },
          child: Tooltip(
            message: 'Refresh',
            child: Semantics(
              button: true,
              label: 'Refresh',
              enabled: !_isRefreshing && widget.onRefresh != null,
              child: InkWell(
                onTap: _isRefreshing ? null : _handleRefresh,
                borderRadius: BorderRadius.circular(22.0),
                hoverColor: Colors.transparent,
                focusColor: Colors.transparent,
                splashColor: palette.accentSoft,
                child: Container(
                  width: AppDimens.headerRefreshTapSize,
                  height: AppDimens.headerRefreshTapSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: hoverOverlay,
                    border: Border.fromBorderSide(focusBorder),
                  ),
                  alignment: Alignment.center,
                  child: RotationTransition(
                    turns: _rotationController,
                    child: Icon(
                      AppIcons.refresh,
                      size: AppDimens.headerRefreshIconSize,
                      color: _isRefreshing
                          ? palette.textMuted
                          : palette.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isShort = mediaQuery.size.height < 480;
    final textScale = mediaQuery.textScaler.scale(1.0).clamp(0.85, 1.3);

    final topInset = (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.linux ||
            kIsWeb)
        ? 0.0
        : mediaQuery.viewPadding.top;

    final slimHeight =
        (isShort ? AppDimens.headerHeightShort : AppDimens.headerHeightCompact);

    // Ensure large title block never overflows at textScale 1.3
    final displayHeight = 38.0 * textScale;
    final subtitleHeight =
        widget.subtitle != null ? (2.0 + 16.0 * textScale) : 0.0;
    final expandedBlockHeight = math.max(
      widget.collapseDistance,
      displayHeight + subtitleHeight + 10.0,
    );

    return SliverPersistentHeader(
      pinned: true,
      delegate: _LargeTitleHeaderDelegate(
        title: widget.title,
        slimTitle: widget.slimTitle ?? widget.title,
        subtitle: widget.subtitle,
        actions: widget.actions,
        topInset: topInset,
        slimHeight: slimHeight,
        expandedBlockHeight: expandedBlockHeight,
        collapseDistance: widget.collapseDistance,
        isShort: isShort,
        refreshButton: _buildRefreshButton(context),
        avatarButton: _buildAvatar(context),
        onRefreshShortcut: _handleRefresh,
      ),
    );
  }
}

class _LargeTitleHeaderDelegate extends SliverPersistentHeaderDelegate {
  final String title;
  final String slimTitle;
  final String? subtitle;
  final List<Widget> actions;
  final double topInset;
  final double slimHeight;
  final double expandedBlockHeight;
  final double collapseDistance;
  final bool isShort;
  final Widget refreshButton;
  final Widget avatarButton;
  final Future<void> Function() onRefreshShortcut;

  _LargeTitleHeaderDelegate({
    required this.title,
    required this.slimTitle,
    required this.subtitle,
    required this.actions,
    required this.topInset,
    required this.slimHeight,
    required this.expandedBlockHeight,
    required this.collapseDistance,
    required this.isShort,
    required this.refreshButton,
    required this.avatarButton,
    required this.onRefreshShortcut,
  });

  @override
  double get minExtent => topInset + slimHeight;

  @override
  double get maxExtent => minExtent + expandedBlockHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final palette = context.palette;
    final progress = LargeTitleHeader.computeCollapseProgress(
      shrinkOffset,
      collapseDistance: collapseDistance,
    );
    final slimOpacity = LargeTitleHeader.slimTitleOpacity(progress);
    final largeOpacity = LargeTitleHeader.largeTitleOpacity(progress);
    final borderOpacity = LargeTitleHeader.hairlineOpacity(progress);
    final largeScale = 1.0 - (0.06 * progress);

    final slimStyle = context.text.title.copyWith(
      fontSize: isShort ? 16.0 : 20.0,
      fontWeight: FontWeight.w700,
      color: palette.textPrimary,
      height: 1.2,
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyR, control: true):
            onRefreshShortcut,
        const SingleActivator(LogicalKeyboardKey.f5): onRefreshShortcut,
      },
      child: Focus(
        autofocus: true,
        child: Container(
          color: palette.background,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Pinned top row (56 dp)
              Positioned(
                top: topInset,
                left: 0,
                right: 0,
                height: slimHeight,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final pageAreaWidth = constraints.maxWidth.isFinite
                        ? constraints.maxWidth
                        : MediaQuery.sizeOf(context).width;
                    final sizeClass = Breakpoints.fromWidth(pageAreaWidth);
                    final hPadding = Breakpoints.horizontalPadding(sizeClass);

                    final maxAllowedContentWidth = math.min(
                      pageAreaWidth,
                      Breakpoints.maxContentWidth,
                    );
                    final availableContentWidth =
                        math.max(0.0, maxAllowedContentWidth - (hPadding * 2));

                    double estimatedActionsWidth = AppDimens.headerAvatarSize +
                        AppDimens.headerActionGap +
                        AppDimens.headerRefreshTapSize;
                    if (actions.isNotEmpty) {
                      estimatedActionsWidth +=
                          AppDimens.headerActionGap + (actions.length * 116.0);
                    }

                    final shouldCollapseActions =
                        (availableContentWidth - estimatedActionsWidth) <
                            AppDimens.headerTitleCollapseThreshold;

                    final actionWidgets = <Widget>[];
                    for (final action in actions) {
                      actionWidgets.add(action);
                      actionWidgets.add(
                        const SizedBox(width: AppDimens.headerActionGap),
                      );
                    }

                    return AppHeaderScope(
                      isCollapsed: shouldCollapseActions,
                      child: Align(
                        alignment: AlignmentDirectional.center,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: Breakpoints.maxContentWidth,
                          ),
                          child: Padding(
                            padding: EdgeInsetsDirectional.symmetric(
                              horizontal: hPadding,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Opacity(
                                    opacity: slimOpacity,
                                    child: Text(
                                      slimTitle,
                                      key: const Key('large_header_slim_title'),
                                      style: slimStyle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppDimens.headerActionGap),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    ...actionWidgets,
                                    refreshButton,
                                    const SizedBox(
                                      width: AppDimens.headerActionGap,
                                    ),
                                    avatarButton,
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Collapsing large title block below top row
              if (largeOpacity > 0.01)
                Positioned(
                  top: topInset + slimHeight,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: Alignment.topLeft,
                      minHeight: 0,
                      maxHeight: expandedBlockHeight,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final sizeClass =
                              Breakpoints.fromWidth(constraints.maxWidth);
                          final hPadding =
                              Breakpoints.horizontalPadding(sizeClass);

                          return Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxWidth: Breakpoints.maxContentWidth,
                              ),
                              child: Padding(
                                padding: EdgeInsetsDirectional.fromSTEB(
                                  hPadding,
                                  0,
                                  hPadding,
                                  8,
                                ),
                                child: SizedBox(
                                  width: double.infinity,
                                  child: Opacity(
                                    opacity: largeOpacity,
                                    child: Transform.scale(
                                      scale: largeScale,
                                      alignment: Alignment.centerLeft,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            title,
                                            key: const Key(
                                              'large_header_display_title',
                                            ),
                                            style: context.text.display,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          if (subtitle != null) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              subtitle!,
                                              key: const Key(
                                                'large_header_subtitle',
                                              ),
                                              style: context.text.caption
                                                  .copyWith(
                                                color: palette.textSecondary,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),

              // Bottom hairline appearing only when collapsed
              if (borderOpacity > 0.01)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: AppDimens.hairline,
                  child: ColoredBox(
                    color: palette.border.withValues(alpha: borderOpacity),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_LargeTitleHeaderDelegate oldDelegate) {
    return title != oldDelegate.title ||
        slimTitle != oldDelegate.slimTitle ||
        subtitle != oldDelegate.subtitle ||
        actions != oldDelegate.actions ||
        topInset != oldDelegate.topInset ||
        slimHeight != oldDelegate.slimHeight ||
        expandedBlockHeight != oldDelegate.expandedBlockHeight ||
        collapseDistance != oldDelegate.collapseDistance ||
        isShort != oldDelegate.isShort ||
        refreshButton != oldDelegate.refreshButton ||
        avatarButton != oldDelegate.avatarButton;
  }
}
