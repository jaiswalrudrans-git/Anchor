import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/dimens.dart';
import '../../core/constants/motion.dart';
import '../../core/constants/theme.dart';
import '../../core/design/app_icons.dart';
import '../../core/design/shapes.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/responsive.dart';
import '../../screens/notifications/notifications_screen.dart';
import '../app_card.dart';
import '../brand/anchor_logo.dart';
import '../motion/animated_progress_bar.dart';
import '../motion/pressable_scale.dart';
import '../stat_chip.dart';
import 'profile_avatar.dart';

/// Modal bottom sheet (on compact) or anchored popover (on medium/expanded)
/// displaying Appearance mode, 7-accent color picker, preview strip, and Sign out.
class ProfileMenu extends ConsumerStatefulWidget {
  const ProfileMenu({super.key});

  /// Opens the ProfileMenu adaptively:
  /// - Compact (< 600 dp): Bottom sheet
  /// - Medium / Expanded (>= 600 dp): Anchored popover dialog (width 340)
  static Future<void> show(BuildContext context) {
    final isCompact = Breakpoints.isCompact(context);
    final reduced = Motion.reduced(context);

    if (isCompact) {
      return showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: context.palette.cardRaised,
        shape: AppShapes.sheetShape,
        sheetAnimationStyle: reduced
            ? const AnimationStyle(
                duration: Motion.reducedFade,
                reverseDuration: Motion.reducedFade,
              )
            : AnimationStyle(
                duration: Springs.gentle.duration,
                reverseDuration: Springs.snappy.duration,
              ),
        builder: (ctx) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          builder: (context, scrollController) =>
              ProfileMenuContent(scrollController: scrollController),
        ),
      );
    }

    return showDialog<void>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (ctx) => Stack(
        children: [
          // Dismiss barrier
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(ctx).pop(),
            ),
          ),
          Positioned(
            top: 56,
            right: 24,
            child: Material(
              color: Colors.transparent,
              child: Container(
                width: 340,
                constraints: const BoxConstraints(maxHeight: 640),
                decoration: ShapeDecoration(
                  color: ctx.palette.cardRaised,
                  shape: AppShapes.dialogShape,
                  shadows: ctx.palette.shadowPop,
                ),
                clipBehavior: Clip.antiAlias,
                child: const ProfileMenuContent(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  ConsumerState<ProfileMenu> createState() => _ProfileMenuState();
}

class _ProfileMenuState extends ConsumerState<ProfileMenu> {
  @override
  Widget build(BuildContext context) {
    return const ProfileMenuContent();
  }
}

class ProfileMenuContent extends ConsumerStatefulWidget {
  final ScrollController? scrollController;

  const ProfileMenuContent({super.key, this.scrollController});

  @override
  ConsumerState<ProfileMenuContent> createState() => _ProfileMenuContentState();
}

class _ProfileMenuContentState extends ConsumerState<ProfileMenuContent> {
  String _version = '1.0.0';

  @override
  void initState() {
    super.initState();
    _loadAppVersion();
  }

  Future<void> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(() {
          _version = '${info.version}+${info.buildNumber}';
        });
      }
    } catch (_) {
      // Fallback
    }
  }

  Future<void> _handleSignOut(BuildContext context) async {
    final nav = Navigator.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.palette.cardRaised,
        shape: RoundedRectangleBorder(
          borderRadius: AppDimens.borderRadiusMd,
          side: BorderSide(
            color: ctx.palette.border,
            width: AppDimens.hairline,
          ),
        ),
        title: Text(
          'Sign out of Anchor?',
          style: TextStyle(
            color: ctx.palette.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Text(
          'You can sign back in at any time with your Google account.',
          style: TextStyle(color: ctx.palette.textSecondary, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: TextStyle(color: ctx.palette.textSecondary),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ctx.palette.danger,
              foregroundColor: ctx.palette.onDanger,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      nav.pop(); // Close menu
      await ref.read(notificationServiceProvider).cancelAll();
      await ref.read(authServiceProvider).signOut();
    }
  }

  static User? getCurrentUser() {
    try {
      return Supabase.instance.client.auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final themeState = ref.watch(themeControllerProvider);
    final user = getCurrentUser();

    return SingleChildScrollView(
      controller: widget.scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle for bottom sheet
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16.0),
              decoration: BoxDecoration(
                color: palette.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // 1. User Header (avatar 48, name headline, email caption)
          Row(
            children: [
              const ProfileAvatar(size: 48),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ProfileAvatar.getDisplayName(user),
                      style: context.text.headline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user?.email ?? 'Signed In',
                      style: context.text.caption.copyWith(
                        color: palette.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),
          Divider(height: 1, color: palette.border),
          const SizedBox(height: 16),

          // 2. Appearance Section (Light | Dark | System) with spring thumb
          Text(
            'APPEARANCE',
            style: context.text.micro.copyWith(
              color: palette.textSecondary,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 10),
          _SpringSegmentedControl<ThemeMode>(
            value: themeState.mode,
            items: const [
              _SegmentOption(
                value: ThemeMode.light,
                label: 'Light',
                icon: AppIcons.lightMode,
              ),
              _SegmentOption(
                value: ThemeMode.dark,
                label: 'Dark',
                icon: AppIcons.darkMode,
              ),
              _SegmentOption(
                value: ThemeMode.system,
                label: 'System',
                icon: AppIcons.autoMode,
              ),
            ],
            onChanged: (mode) {
              Haptics.selection();
              ref.read(themeControllerProvider.notifier).setThemeMode(mode);
            },
          ),
          if (themeState.mode == ThemeMode.system) ...[
            const SizedBox(height: 6),
            Text(
              'Follows your device',
              style: context.text.caption.copyWith(
                fontSize: 11,
                color: palette.textMuted,
              ),
            ),
          ],

          const SizedBox(height: 20),
          Divider(height: 1, color: palette.border),
          const SizedBox(height: 16),

          // 3. Accent Color Section (36 dp circles, 2 px textPrimary ring on selected)
          Text(
            'ACCENT COLOR',
            style: context.text.micro.copyWith(
              color: palette.textSecondary,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 14,
            alignment: WrapAlignment.start,
            children: AppAccent.values.map((accent) {
              final isSelected = accent == themeState.accent;
              final swatchColor = accent.colorFor(Theme.of(context).brightness);
              final onColor = ContrastHelper.onAccent(swatchColor);

              return Semantics(
                label:
                    'Accent color ${accent.displayName}${isSelected ? ", selected" : ""}',
                button: true,
                selected: isSelected,
                child: PressableScale(
                  key: Key('accent_swatch_${accent.id}'),
                  onTap: () {
                    Haptics.selection();
                    ref
                        .read(themeControllerProvider.notifier)
                        .setAccent(accent);
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: swatchColor,
                          shape: BoxShape.circle,
                          border: isSelected
                              ? Border.all(
                                  color: palette.textPrimary,
                                  width: 2.0,
                                )
                              : null,
                        ),
                        child: isSelected
                            ? Icon(AppIcons.check, size: AppIcons.size18, color: onColor)
                            : null,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        accent.displayName,
                        style: context.text.micro.copyWith(
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w500,
                          color: isSelected
                              ? palette.textPrimary
                              : palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 14),
          Text(
            'Switch the accent whenever you want a fresh look.',
            style: context.text.caption.copyWith(
              fontSize: 11,
              color: palette.textSecondary,
            ),
          ),

          const SizedBox(height: 20),
          Divider(height: 1, color: palette.border),
          const SizedBox(height: 16),

          // 4. Motion / Animations Section (spring thumb segmented control)
          Text(
            'ANIMATIONS',
            style: context.text.micro.copyWith(
              color: palette.textSecondary,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 10),
          Consumer(
            builder: (context, ref, _) {
              final activeMotion = ref.watch(motionModeProvider);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SpringSegmentedControl<MotionMode>(
                    value: activeMotion,
                    items: const [
                      _SegmentOption(value: MotionMode.full, label: 'Full'),
                      _SegmentOption(
                        value: MotionMode.reduced,
                        label: 'Reduced',
                      ),
                      _SegmentOption(value: MotionMode.system, label: 'System'),
                    ],
                    onChanged: (mode) {
                      Haptics.selection();
                      ref.read(motionModeProvider.notifier).setMode(mode);
                    },
                  ),
                  if (activeMotion == MotionMode.system) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Follows your device settings',
                      style: context.text.caption.copyWith(
                        fontSize: 11,
                        color: palette.textMuted,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),

          const SizedBox(height: 20),
          Divider(height: 1, color: palette.border),
          const SizedBox(height: 16),

          // 5. Compact Live Preview Strip
          Text(
            'PREVIEW',
            style: context.text.micro.copyWith(
              color: palette.textSecondary,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 10),
          AppCard.tonal(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Daily Goals',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                      ),
                    ),
                    Text(
                      '70%',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: palette.accent,
                        fontFeatures: AppTypography.tabularFigures,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const AnimatedProgressBar(value: 0.7, height: 6),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: palette.accent,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Icon(
                        AppIcons.check,
                        size: 12,
                        color: palette.onAccent,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Review discrete mathematics',
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.textPrimary,
                          decoration: TextDecoration.lineThrough,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    StatChip(
                      icon: AppIcons.navHabitsSelected,
                      value: '7',
                      label: 'Day streak',
                      iconColor: palette.accent,
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          Divider(height: 1, color: palette.border),
          const SizedBox(height: 10),

          // Notifications Settings
          ListTile(
            key: const Key('profile_menu_notifications_row'),
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              AppIcons.bell,
              size: AppIcons.size20,
              color: palette.textPrimary,
            ),
            title: Text(
              'Notifications',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: palette.textPrimary,
              ),
            ),
            trailing: Icon(
              AppIcons.chevronRight,
              size: AppIcons.size18,
              color: palette.textMuted,
            ),
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).push(NotificationsScreen.route());
            },
          ),

          const SizedBox(height: 10),

          // 6. Account Section: Sign Out (destructive tonal row)
          Material(
            color: palette.dangerSoft,
            shape: AppShapes.tileShape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _handleSignOut(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(
                      AppIcons.signOut,
                      size: AppIcons.size20,
                      color: palette.danger,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Sign out',
                      style: context.text.bodyStrong.copyWith(
                        fontSize: 14,
                        color: palette.danger,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),
          // 7. Version Footer
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                AnchorMark(size: 16.0, color: palette.textSecondary),
                const SizedBox(width: 6),
                Text(
                  'Anchor v$_version',
                  style: context.text.caption.copyWith(
                    fontSize: 11,
                    color: palette.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _SegmentOption<T> {
  final T value;
  final String label;
  final IconData? icon;

  const _SegmentOption({
    required this.value,
    required this.label,
    this.icon,
  });
}

/// Segmented control with a sliding [Springs.snappy] thumb on a `fill` track.
class _SpringSegmentedControl<T> extends StatelessWidget {
  final T value;
  final List<_SegmentOption<T>> items;
  final ValueChanged<T> onChanged;

  const _SpringSegmentedControl({
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final reduced = Motion.reduced(context);
    final selectedIndex = items.indexWhere((e) => e.value == value).clamp(0, items.length - 1);

    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: ShapeDecoration(
        color: palette.fill,
        shape: AppShapes.tileShape,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = constraints.maxWidth / items.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: reduced ? Duration.zero : Springs.snappy.duration,
                curve: Springs.snappy.curve,
                left: selectedIndex * itemWidth,
                top: 0,
                bottom: 0,
                width: itemWidth,
                child: Container(
                  decoration: ShapeDecoration(
                    color: palette.cardRaised,
                    shape: AppShapes.squircle(13),
                    shadows: palette.shadowSoft,
                  ),
                ),
              ),
              Row(
                children: items.map((item) {
                  final isSelected = item.value == value;
                  return Expanded(
                    child: Semantics(
                      button: true,
                      selected: isSelected,
                      label: item.label,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (!isSelected) onChanged(item.value);
                        },
                        child: Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (item.icon != null) ...[
                                Icon(
                                  item.icon,
                                  size: 15,
                                  color: isSelected
                                      ? palette.textPrimary
                                      : palette.textSecondary,
                                ),
                                const SizedBox(width: 5),
                              ],
                              Flexible(
                                child: Text(
                                  item.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.label.copyWith(
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    color: isSelected
                                        ? palette.textPrimary
                                        : palette.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }
}
