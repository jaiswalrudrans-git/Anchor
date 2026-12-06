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

/// Scope exposing layout properties of [AppPageHeader] to child action widgets.
class AppHeaderScope extends InheritedWidget {
  final bool isCollapsed;

  const AppHeaderScope({
    super.key,
    required this.isCollapsed,
    required super.child,
  });

  static AppHeaderScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppHeaderScope>();
  }

  static bool isCollapsedOf(BuildContext context) {
    return maybeOf(context)?.isCollapsed ?? false;
  }

  @override
  bool updateShouldNotify(AppHeaderScope oldWidget) =>
      isCollapsed != oldWidget.isCollapsed;
}

/// A compact 40 dp tall page action button that automatically collapses
/// to an icon-only button with a tooltip when horizontal space is constrained.
class AppHeaderAction extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final String? tooltip;
  final bool? collapse;
  final bool filled;

  const AppHeaderAction({
    super.key,
    this.buttonKey,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.tooltip,
    this.collapse,
    this.filled = false,
  });

  @override
  State<AppHeaderAction> createState() => _AppHeaderActionState();
}

class _AppHeaderActionState extends State<AppHeaderAction> {
  bool _isHovered = false;
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isCollapsed =
        widget.collapse ?? AppHeaderScope.isCollapsedOf(context);
    final tooltipMessage = widget.tooltip ?? widget.label;

    final borderSide = _isFocused
        ? BorderSide(color: widget.filled ? palette.onAccent : palette.accent, width: 2.0)
        : (widget.filled ? BorderSide.none : BorderSide(color: palette.border, width: AppDimens.hairline));

    final backgroundColor = widget.filled
        ? (_isHovered ? palette.accent.withValues(alpha: 0.88) : palette.accent)
        : (_isHovered
            ? palette.textPrimary.withValues(alpha: 0.06)
            : Colors.transparent);

    final foregroundColor = widget.filled ? palette.onAccent : palette.textPrimary;

    Widget buttonContent;
    if (isCollapsed) {
      buttonContent = Container(
        width: AppDimens.headerActionHeight,
        height: AppDimens.headerActionHeight,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: AppDimens.borderRadiusSm,
          border: Border.fromBorderSide(borderSide),
        ),
        alignment: Alignment.center,
        child: Icon(widget.icon, size: 18, color: foregroundColor),
      );
    } else {
      buttonContent = Container(
        height: AppDimens.headerActionHeight,
        padding: const EdgeInsets.symmetric(horizontal: 12.0),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: AppDimens.borderRadiusSm,
          border: Border.fromBorderSide(borderSide),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(widget.icon, size: 16, color: foregroundColor),
            const SizedBox(width: 6.0),
            Text(
              widget.label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: foregroundColor,
                letterSpacing: -0.2,
              ),
              maxLines: 1,
            ),
          ],
        ),
      );
    }

    return FocusableActionDetector(
      key: widget.buttonKey,
      enabled: widget.onPressed != null,
      onShowHoverHighlight: (hover) {
        if (mounted) {
          setState(() {
            _isHovered = hover;
          });
        }
      },
      onShowFocusHighlight: (focus) {
        if (mounted) {
          setState(() {
            _isFocused = focus;
          });
        }
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) => widget.onPressed?.call(),
        ),
      },
      child: Tooltip(
        message: tooltipMessage,
        child: Semantics(
          button: true,
          label: widget.label,
          child: InkWell(
            onTap: widget.onPressed,
            borderRadius: AppDimens.borderRadiusSm,
            hoverColor: Colors.transparent,
            focusColor: Colors.transparent,
            splashColor: palette.accentSoft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppDimens.minTouchTarget,
              ),
              child: Center(child: buttonContent),
            ),
          ),
        ),
      ),
    );
  }
}

/// Universal responsive header shared by all main pages (Home, Academics, Expenses, Habits).
///
/// Features:
/// - Single Row layout with zero stacks and zero fixed offsets.
/// - Left-aligned expanded title block (maxLines: 1, ellipsis, no FittedBox scale-down).
/// - Optional subtitle (caption style, hidden on short screens < 480 dp).
/// - Trailing right-aligned actions row with consistent 8 dp gaps.
/// - Right-to-left slot order: [avatar (rightmost)] [refresh] [page actions].
/// - 36 dp avatar with 44 dp tap target using negative visual compensation so the visible circle
///   aligns precisely to the content's right margin.
/// - 44 dp refresh IconButton with 600 ms single-turn rotation animation during reload.
/// - Global keyboard shortcuts (`Ctrl+R` / `F5`) on Windows.
/// - Hover (6% overlay) and focus (2 px accent ring) states on interactive elements.
/// - 1 px bottom hairline border appearing only when scrolled.
/// - Max width 1200 dp centered layout matching [PageContainer].
class AppPageHeader extends StatefulWidget implements PreferredSizeWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final FutureOr<void> Function()? onRefresh;
  final double? height;
  final Key? avatarKey;
  final Key? refreshKey;
  final bool showBottomBorder;
  final ScrollController? scrollController;

  const AppPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.onRefresh,
    this.height,
    this.avatarKey,
    this.refreshKey,
    this.showBottomBorder = false,
    this.scrollController,
  });

  /// Computes the responsive header height based on screen height, size class, and text scale.
  static double computeHeight(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final screenHeight = mediaQuery.size.height;
    final sizeClass = Breakpoints.of(context);
    final textScale = mediaQuery.textScaler.scale(1.0).clamp(0.85, 1.3);

    final double baseHeight;
    if (screenHeight < 480) {
      baseHeight = AppDimens.headerHeightShort;
    } else {
      switch (sizeClass) {
        case SizeClass.compact:
          baseHeight = AppDimens.headerHeightCompact;
          break;
        case SizeClass.medium:
          baseHeight = AppDimens.headerHeightMedium;
          break;
        case SizeClass.expanded:
          baseHeight = AppDimens.headerHeightExpanded;
          break;
      }
    }
    return baseHeight * textScale;
  }

  @override
  Size get preferredSize {
    if (height != null) return Size.fromHeight(height!);
    final view = WidgetsBinding.instance.platformDispatcher.views.firstOrNull;
    if (view != null && view.physicalSize.height > 0) {
      final size = view.physicalSize / view.devicePixelRatio;
      final textScale =
          view.platformDispatcher.textScaleFactor.clamp(0.85, 1.3);
      final isShort = size.height < 480;
      final baseHeight = isShort
          ? AppDimens.headerHeightShort
          : (size.width < Breakpoints.compactMax
              ? AppDimens.headerHeightCompact
              : (size.width < Breakpoints.mediumMax
                  ? AppDimens.headerHeightMedium
                  : AppDimens.headerHeightExpanded));
      return Size.fromHeight(baseHeight * textScale);
    }
    return const Size.fromHeight(AppDimens.headerHeightCompact);
  }

  @override
  State<AppPageHeader> createState() => _AppPageHeaderState();
}

class _AppPageHeaderState extends State<AppPageHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rotationController;
  bool _isRefreshing = false;
  bool _isAvatarHovered = false;
  bool _isAvatarFocused = false;
  bool _isRefreshHovered = false;
  bool _isRefreshFocused = false;
  bool _isScrolled = false;

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _attachScrollController(widget.scrollController);
  }

  @override
  void didUpdateWidget(AppPageHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController?.removeListener(_onScrollChanged);
      _attachScrollController(widget.scrollController);
    }
  }

  void _attachScrollController(ScrollController? controller) {
    if (controller == null) {
      _isScrolled = false;
      return;
    }
    _isScrolled = controller.hasClients && controller.offset > 2.0;
    controller.addListener(_onScrollChanged);
  }

  void _onScrollChanged() {
    final controller = widget.scrollController;
    if (controller == null || !controller.hasClients) return;
    final scrolled = controller.offset > 2.0;
    if (scrolled != _isScrolled && mounted) {
      setState(() => _isScrolled = scrolled);
    }
  }

  @override
  void dispose() {
    widget.scrollController?.removeListener(_onScrollChanged);
    _rotationController.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    if (_isRefreshing) return;
    if (widget.onRefresh == null) return;

    final disableAnimations = Motion.reduced(context);

    setState(() {
      _isRefreshing = true;
    });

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
        setState(() {
          _isRefreshing = false;
        });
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
            if (mounted) {
              setState(() {
                _isAvatarHovered = hover;
              });
            }
          },
          onShowFocusHighlight: (focus) {
            if (mounted) {
              setState(() {
                _isAvatarFocused = focus;
              });
            }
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
                        const ProfileAvatar(
                          size: AppDimens.headerAvatarSize,
                        ),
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
            if (mounted) {
              setState(() {
                _isRefreshHovered = hover;
              });
            }
          },
          onShowFocusHighlight: (focus) {
            if (mounted) {
              setState(() {
                _isRefreshFocused = focus;
              });
            }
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
    final palette = context.palette;
    final mediaQuery = MediaQuery.of(context);
    final screenHeight = mediaQuery.size.height;
    final isShort = screenHeight < 480;

    final topInset = (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.linux ||
            kIsWeb)
        ? 0.0
        : mediaQuery.viewPadding.top;

    final effectiveHeight = widget.height ?? AppPageHeader.computeHeight(context);

    final titleStyle = context.text.title.copyWith(
      fontSize: isShort ? 16.0 : 20.0,
      fontWeight: FontWeight.w700,
      color: palette.textPrimary,
      height: 1.2,
    );

    final subtitleStyle = context.text.caption.copyWith(
      color: palette.textSecondary,
      height: 1.2,
    );

    final shortcutsWidget = CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyR, control: true):
            _handleRefresh,
        const SingleActivator(LogicalKeyboardKey.f5): _handleRefresh,
      },
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(
        builder: (context, constraints) {
          final pageAreaWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : mediaQuery.size.width;
          final sizeClass = Breakpoints.fromWidth(pageAreaWidth);
          final hPadding = Breakpoints.horizontalPadding(sizeClass);

          final maxAllowedContentWidth = math.min(
            pageAreaWidth,
            Breakpoints.maxContentWidth,
          );
          final availableContentWidth =
              math.max(0.0, maxAllowedContentWidth - (hPadding * 2));

          // Base actions width: avatar (36) + gap (8) + refresh (44) = 88 dp
          double estimatedActionsWidth = AppDimens.headerAvatarSize +
              AppDimens.headerActionGap +
              AppDimens.headerRefreshTapSize;

          if (widget.actions.isNotEmpty) {
            // Gap before refresh (8) + estimated uncollapsed action width (~116)
            estimatedActionsWidth +=
                AppDimens.headerActionGap + (widget.actions.length * 116.0);
          }

          final shouldCollapseActions =
              (availableContentWidth - estimatedActionsWidth) <
                  AppDimens.headerTitleCollapseThreshold;

          final actionWidgets = <Widget>[];
          for (final action in widget.actions) {
            actionWidgets.add(action);
            actionWidgets.add(
              const SizedBox(width: AppDimens.headerActionGap),
            );
          }

          return AppHeaderScope(
            isCollapsed: shouldCollapseActions,
            child: Align(
              alignment: AlignmentDirectional.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: Breakpoints.maxContentWidth,
                ),
                child: Padding(
                  padding: EdgeInsetsDirectional.symmetric(horizontal: hPadding),
                  child: SizedBox(
                    height: effectiveHeight,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Title block (Expanded, left-aligned, never pushes actions)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.title,
                                style: titleStyle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (widget.subtitle != null && !isShort) ...[
                                const SizedBox(height: 2.0),
                                Text(
                                  widget.subtitle!,
                                  style: subtitleStyle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: AppDimens.headerActionGap),

                        // Trailing actions group (Row, mainAxisSize: min, right-aligned)
                        // Fixed order right to left: avatar, refresh, page actions
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            ...actionWidgets,
                            _buildRefreshButton(context),
                            const SizedBox(width: AppDimens.headerActionGap),
                            _buildAvatar(context),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ));

    final hasBottomBorder = widget.showBottomBorder || _isScrolled;

    return Container(
      width: double.infinity,
      height: effectiveHeight + topInset,
      decoration: BoxDecoration(
        color: palette.background,
        border: hasBottomBorder
            ? Border(
                bottom: BorderSide(
                  color: palette.border,
                  width: AppDimens.hairline,
                ),
              )
            : null,
      ),
      child: SafeArea(
        top: topInset > 0,
        bottom: false,
        child: shortcutsWidget,
      ),
    );
  }
}
