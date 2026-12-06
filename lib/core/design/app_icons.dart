import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

/// Centralized Lucide icon mapping and size tokens for Anchor.
///
/// Default icons use [LucideIcons300] (~1.5px stroke weight) for a calm,
/// refined line-art feel. Selected navigation/state icons use [LucideIcons]
/// (2.0px stroke weight) for subtle emphasis.
class AppIcons {
  AppIcons._();

  // Size tokens
  static const double size18 = 18.0;
  static const double size20 = 20.0;
  static const double size22 = 22.0;
  static const double size24 = 24.0;

  // Navigation (unselected 1.5px / selected 2.0px)
  static const IconData navHome = LucideIcons300.house;
  static const IconData navHomeSelected = LucideIcons.house;
  static const IconData navAcademics = LucideIcons300.graduationCap;
  static const IconData navAcademicsSelected = LucideIcons.graduationCap;
  static const IconData navExpenses = LucideIcons300.wallet;
  static const IconData navExpensesSelected = LucideIcons.wallet;
  static const IconData navHabits = LucideIcons300.flame;
  static const IconData navHabitsSelected = LucideIcons.flame;

  // Actions
  static const IconData add = LucideIcons300.plus;
  static const IconData close = LucideIcons300.x;
  static const IconData check = LucideIcons300.check;
  static const IconData checkDone = LucideIcons300.checkCheck;
  static const IconData edit = LucideIcons300.squarePen;
  static const IconData delete = LucideIcons300.trash2;
  static const IconData search = LucideIcons300.search;
  static const IconData refresh = LucideIcons300.refreshCw;
  static const IconData settings = LucideIcons300.settings;
  static const IconData signOut = LucideIcons300.logOut;
  static const IconData filter = LucideIcons300.filter;
  static const IconData sliders = LucideIcons300.slidersHorizontal;
  static const IconData moreVert = LucideIcons300.ellipsisVertical;
  static const IconData moreHoriz = LucideIcons300.moreHorizontal;
  static const IconData copy = LucideIcons300.copy;
  static const IconData upload = LucideIcons300.upload;
  static const IconData download = LucideIcons300.download;
  static const IconData externalLink = LucideIcons300.externalLink;
  static const IconData undo = LucideIcons300.rotateCcw;
  static const IconData play = LucideIcons300.play;
  static const IconData pause = LucideIcons300.pause;
  static const IconData eye = LucideIcons300.eye;
  static const IconData eyeOff = LucideIcons300.eyeOff;
  static const IconData lock = LucideIcons300.lock;
  static const IconData unlock = LucideIcons300.unlock;

  // Chevrons & Arrows
  static const IconData chevronLeft = LucideIcons300.chevronLeft;
  static const IconData chevronRight = LucideIcons300.chevronRight;
  static const IconData chevronDown = LucideIcons300.chevronDown;
  static const IconData chevronUp = LucideIcons300.chevronUp;
  static const IconData arrowLeft = LucideIcons300.arrowLeft;
  static const IconData arrowRight = LucideIcons300.arrowRight;
  static const IconData arrowUp = LucideIcons300.arrowUp;
  static const IconData arrowDown = LucideIcons300.arrowDown;

  // Status & Empty / Error
  static const IconData info = LucideIcons300.info;
  static const IconData warning = LucideIcons300.circleAlert;
  static const IconData error = LucideIcons300.shieldAlert;
  static const IconData empty = LucideIcons300.sparkles;
  static const IconData bell = LucideIcons300.bell;
  static const IconData bellRing = LucideIcons300.bellRing;
  static const IconData bellOff = LucideIcons300.bellOff;
  static const IconData calendar = LucideIcons300.calendar;
  static const IconData clock = LucideIcons300.clock;
  static const IconData repeat = LucideIcons300.repeat;
  static const IconData todo = LucideIcons300.listTodo;
  static const IconData assignment = LucideIcons300.clipboardList;
  static const IconData attach = LucideIcons300.paperclip;
  static const IconData lightMode = LucideIcons300.sun;
  static const IconData darkMode = LucideIcons300.moon;
  static const IconData autoMode = LucideIcons300.monitor;
  static const IconData circleCheck = LucideIcons300.circleCheck;
  static const IconData zap = LucideIcons300.zap;
  static const IconData award = LucideIcons300.award;
  static const IconData trophy = LucideIcons300.trophy;
  static const IconData trendingUp = LucideIcons300.trendingUp;
  static const IconData trendingDown = LucideIcons300.trendingDown;

  // Expense Categories & Finance
  static const IconData catFood = LucideIcons300.utensils;
  static const IconData catTravel = LucideIcons300.car;
  static const IconData catStudy = LucideIcons300.graduationCap;
  static const IconData catGym = LucideIcons300.dumbbell;
  static const IconData catPersonal = LucideIcons300.user;
  static const IconData catGeneral = LucideIcons300.layoutGrid;
  static const IconData savings = LucideIcons300.piggyBank;
  static const IconData credit = LucideIcons300.creditCard;
  static const IconData goal = LucideIcons300.target;

  // File Types
  static const IconData file = LucideIcons300.file;
  static const IconData fileText = LucideIcons300.fileText;
  static const IconData image = LucideIcons300.image;
  static const IconData folder = LucideIcons300.folder;
  static const IconData folderOpen = LucideIcons300.folderOpen;

  // Default fallback
  static const IconData fallback = LucideIcons300.circleCheck;

  /// Key-based lookup for habit, category, and goal icons stored in the DB.
  /// Keys are preserved verbatim; unknown keys return [fallback].
  static const Map<String, IconData> _keyMap = {
    // Habit keys (24)
    'check_circle': LucideIcons300.circleCheck,
    'fitness_center': LucideIcons300.dumbbell,
    'menu_book': LucideIcons300.bookOpen,
    'water_drop': LucideIcons300.droplet,
    'self_improvement': LucideIcons300.sparkles,
    'code': LucideIcons300.code,
    'bedtime': LucideIcons300.moon,
    'directions_run': LucideIcons300.footprints,
    'restaurant': LucideIcons300.utensils,
    'school': LucideIcons300.graduationCap,
    'edit_note': LucideIcons300.pencil,
    'savings': LucideIcons300.piggyBank,
    'music_note': LucideIcons300.music,
    'brush': LucideIcons300.paintbrush,
    'language': LucideIcons300.globe,
    'spa': LucideIcons300.flower2,
    'directions_bike': LucideIcons300.bike,
    'wb_sunny': LucideIcons300.sun,
    'no_food': LucideIcons300.ban,
    'phone_disabled': LucideIcons300.smartphone,
    'timer': LucideIcons300.timer,
    'favorite': LucideIcons300.heart,
    'psychology': LucideIcons300.brain,
    'cleaning_services': LucideIcons300.sparkles,

    // Expense category & goal keys
    'food': catFood,
    'travel': catTravel,
    'study': catStudy,
    'college_study': catStudy,
    'gym': catGym,
    'gym_diet': catGym,
    'personal': catPersonal,
    'general': catGeneral,
    'credit': credit,
    'goal': goal,
    'target': goal,
  };

  /// Returns the Lucide [IconData] for a persisted [key], or [fallback].
  static IconData byKey(String? key) {
    if (key == null) return fallback;
    return _keyMap[key] ?? _keyMap[key.trim().toLowerCase()] ?? fallback;
  }
}
