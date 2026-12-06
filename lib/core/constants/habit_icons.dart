import 'package:flutter/material.dart';

import '../design/app_icons.dart';

/// Fixed catalog of 24 curated habit icons and lookup helper.
class HabitIcons {
  HabitIcons._();

  static const String defaultKey = 'check_circle';

  static final Map<String, IconData> catalog = {
    for (final key in allKeys) key: AppIcons.byKey(key),
  };

  /// Returns the corresponding Lucide [IconData] or falls back to [AppIcons.fallback].
  static IconData getIcon(String? key) {
    if (key == null) return AppIcons.byKey(defaultKey);
    return AppIcons.byKey(key);
  }

  /// List of all 24 icon keys in display order.
  static const List<String> allKeys = [
    'check_circle',
    'fitness_center',
    'menu_book',
    'water_drop',
    'self_improvement',
    'code',
    'bedtime',
    'directions_run',
    'restaurant',
    'school',
    'edit_note',
    'savings',
    'music_note',
    'brush',
    'language',
    'spa',
    'directions_bike',
    'wb_sunny',
    'no_food',
    'phone_disabled',
    'timer',
    'favorite',
    'psychology',
    'cleaning_services',
  ];
}
