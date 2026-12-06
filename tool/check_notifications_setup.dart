import 'dart:io';

void main() {
  stdout.writeln('Running notification setup static verification...');
  final failures = <String>[];

  // 1. AndroidManifest.xml verification
  final manifestFile = File('android/app/src/main/AndroidManifest.xml');
  if (!manifestFile.existsSync()) {
    failures.add('AndroidManifest.xml not found at ${manifestFile.path}');
  } else {
    final content = manifestFile.readAsStringSync();

    void assertContains(String pattern, String description) {
      if (!content.contains(pattern)) {
        failures.add('AndroidManifest.xml missing $description ("$pattern")');
      }
    }

    void assertNotContains(String pattern, String description) {
      if (content.contains(pattern)) {
        failures.add('AndroidManifest.xml contains forbidden $description ("$pattern")');
      }
    }

    assertContains('android.permission.POST_NOTIFICATIONS', 'POST_NOTIFICATIONS permission');
    assertContains('android.permission.RECEIVE_BOOT_COMPLETED', 'RECEIVE_BOOT_COMPLETED permission');
    assertContains('android.permission.VIBRATE', 'VIBRATE permission');
    assertContains('android.permission.SCHEDULE_EXACT_ALARM', 'SCHEDULE_EXACT_ALARM permission');
    assertNotContains('android.permission.USE_EXACT_ALARM', 'USE_EXACT_ALARM permission');

    assertContains('com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver', 'ScheduledNotificationReceiver');
    assertContains('com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver', 'ScheduledNotificationBootReceiver');
    assertContains('com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver', 'ActionBroadcastReceiver');
    assertContains('android.intent.action.BOOT_COMPLETED', 'BOOT_COMPLETED intent filter');
    assertContains('android.intent.action.MY_PACKAGE_REPLACED', 'MY_PACKAGE_REPLACED intent filter');
    assertContains('android.intent.action.QUICKBOOT_POWERON', 'QUICKBOOT_POWERON intent filter');
  }

  // 2. build.gradle.kts verification
  final gradleFile = File('android/app/build.gradle.kts');
  if (!gradleFile.existsSync()) {
    failures.add('build.gradle.kts not found at ${gradleFile.path}');
  } else {
    final content = gradleFile.readAsStringSync();
    if (!content.contains('isCoreLibraryDesugaringEnabled = true')) {
      failures.add('build.gradle.kts missing isCoreLibraryDesugaringEnabled = true');
    }
    if (!content.contains('desugar_jdk_libs')) {
      failures.add('build.gradle.kts missing desugar_jdk_libs dependency');
    }
  }

  // 3. proguard-rules.pro verification
  final proguardFile = File('android/app/proguard-rules.pro');
  if (!proguardFile.existsSync()) {
    failures.add('proguard-rules.pro not found at ${proguardFile.path}');
  } else {
    final content = proguardFile.readAsStringSync();
    if (!content.contains('com.dexterous.flutterlocalnotifications.**')) {
      failures.add('proguard-rules.pro missing flutterlocalnotifications keep rule');
    }
    if (!content.contains('com.google.gson.**')) {
      failures.add('proguard-rules.pro missing gson keep rule');
    }
  }

  // 4. Notification icon assets & string declaration
  final iconFile = File('android/app/src/main/res/drawable/ic_stat_anchor.png');
  if (!iconFile.existsSync()) {
    failures.add('Notification icon missing at ${iconFile.path}');
  }
  final serviceFile = File('lib/core/services/notification_service.dart');
  if (serviceFile.existsSync()) {
    final serviceContent = serviceFile.readAsStringSync();
    if (!serviceContent.contains("static const String smallIcon = 'ic_stat_anchor';")) {
      failures.add("NotificationService.smallIcon must be exactly 'ic_stat_anchor' (without @drawable/ prefix)");
    }
  }

  final schedulerFile = File('lib/core/services/notification_scheduler.dart');
  if (schedulerFile.existsSync()) {
    final schedulerContent = schedulerFile.readAsStringSync();
    for (final ch in ['tasks_v2', 'plan_v2', 'academics_v2', 'habits_v2', 'expenses_v2', 'summary_v2']) {
      if (!schedulerContent.contains("'$ch'")) {
        failures.add('NotificationScheduler missing v2 channel id "$ch"');
      }
    }
  } else {
    failures.add('notification_scheduler.dart not found');
  }

  if (failures.isNotEmpty) {
    stderr.writeln('Verification FAILED with ${failures.length} error(s):');
    for (final f in failures) {
      stderr.writeln('  • $f');
    }
    exit(1);
  }

  stdout.writeln('All notification setup static assertions PASSED cleanly.');
}
