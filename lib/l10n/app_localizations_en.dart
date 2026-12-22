// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Mamiro';

  @override
  String get navToday => 'Today';

  @override
  String get navMeds => 'Meds';

  @override
  String get navHistory => 'History';

  @override
  String get navSettings => 'Settings';

  @override
  String get storageUnavailable => 'Storage is temporarily unavailable.';

  @override
  String get storageCorrupt => 'Saved data could not be read.';

  @override
  String get storageConstraint => 'That change could not be saved.';

  @override
  String get storageNotFound => 'That item is no longer available.';

  @override
  String get todayUnavailable => 'Today is temporarily unavailable.';

  @override
  String get cabinetUnavailable => 'The cabinet is temporarily unavailable.';

  @override
  String get historyUnavailable => 'History is temporarily unavailable.';

  @override
  String get settingsUnavailable => 'Settings are temporarily unavailable.';

  @override
  String get greetingMorning => 'Good morning';

  @override
  String get greetingAfternoon => 'Good afternoon';

  @override
  String get greetingEvening => 'Good evening';

  @override
  String todayInMinutes(int minutes) {
    return 'In $minutes min';
  }

  @override
  String todayInHours(int hours) {
    return 'In $hours h';
  }

  @override
  String todayInHoursMinutes(int hours, int minutes) {
    return 'In $hours h $minutes min';
  }

  @override
  String todayTakeGroup(int count) {
    return 'Take all ($count)';
  }

  @override
  String get todayTaken => 'Taken';

  @override
  String get todayPending => 'Pending';

  @override
  String get todayAllDone => 'All done for today';

  @override
  String todayWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count doses are waiting',
      one: '1 dose is waiting',
    );
    return '$_temp0';
  }

  @override
  String get sectionDueNow => 'Due now';

  @override
  String get sectionNext => 'Next dose';

  @override
  String get sectionLater => 'Later today';

  @override
  String get sectionDone => 'Done';

  @override
  String get sectionRefill => 'Refill soon';

  @override
  String get takeAction => 'Take';

  @override
  String takeAll(int count) {
    return 'Take all ($count)';
  }

  @override
  String get skipAction => 'Skip';

  @override
  String get takeEarly => 'Take now';

  @override
  String get moreActions => 'More actions';

  @override
  String get statusMissed => 'Missed';

  @override
  String statusSnoozedUntil(String time) {
    return 'Snoozed until $time';
  }

  @override
  String get statusTaken => 'Taken';

  @override
  String get statusSkipped => 'Skipped';

  @override
  String get statusLater => 'Upcoming';

  @override
  String get statusDue => 'Due now';

  @override
  String get statusSnoozed => 'Snoozed';

  @override
  String doneTakenAt(String time) {
    return 'Taken at $time';
  }

  @override
  String get undo => 'Undo';

  @override
  String pillsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count left',
      one: '1 left',
    );
    return '$_temp0';
  }

  @override
  String get restock => 'Restock';

  @override
  String get restockField => 'Pills to add';

  @override
  String get restockConfirm => 'Add';

  @override
  String get cancel => 'Cancel';

  @override
  String get emptyCabinetTitle => 'Your first medication';

  @override
  String get emptyCabinetBody =>
      'Add it to your cabinet and Mimo will remind you when it’s time.';

  @override
  String get addMedication => 'Add medication';

  @override
  String get addShort => 'Add';

  @override
  String get nothingToday => 'Nothing scheduled today.';

  @override
  String get alarmDoseDue => 'Dose due';

  @override
  String alarmTaken(String name) {
    return 'I took $name';
  }

  @override
  String alarmTime(String time) {
    return 'Doses at $time';
  }

  @override
  String alarmPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pending',
      one: '1 due now',
    );
    return '$_temp0';
  }

  @override
  String alarmShow(int count) {
    return 'See all $count';
  }

  @override
  String alarmRecordGroup(int count) {
    return 'Log all $count doses';
  }

  @override
  String alarmReview(int count) {
    return 'Did you take all $count?';
  }

  @override
  String get alarmReviewBody =>
      'Only these medications will be marked as taken.';

  @override
  String alarmConfirm(int count) {
    return 'Confirm $count doses';
  }

  @override
  String get alarmBack => 'Back';

  @override
  String get alarmChoose => 'Choose a medication';

  @override
  String get alarmChooseHelp => 'Tap a medication to see it on the alarm.';

  @override
  String get alarmCurrent => 'Current';

  @override
  String get alarmReminder => 'Snoozed dose';

  @override
  String alarmOriginal(String time) {
    return 'Scheduled for $time';
  }

  @override
  String alarmDeferred(String name, String time) {
    return '$name snoozed until $time';
  }

  @override
  String alarmGroupTitle(int count, String time) {
    return '$count doses at $time';
  }

  @override
  String get alarmTestStop => 'Stop test';

  @override
  String get alarmTestLabel => 'Test alarm';

  @override
  String get alarmSampleDose => 'Sample dose';

  @override
  String get alarmOnTime => 'Right on time';

  @override
  String alarmLateMinutes(int minutes) {
    return 'Scheduled $minutes min ago';
  }

  @override
  String alarmLateHours(int hours, int minutes) {
    return 'Scheduled $hours h $minutes min ago';
  }

  @override
  String alarmSnooze(int minutes) {
    return 'Snooze $minutes min';
  }

  @override
  String get snoozeShort => 'Snooze';

  @override
  String alarmNotificationTitle(String name) {
    return 'Time for $name';
  }

  @override
  String get channelRingVibrate => 'Dose alarms';

  @override
  String get channelRing => 'Dose alarms (no vibration)';

  @override
  String get channelVibrate => 'Dose alarms (silent)';

  @override
  String get channelQuiet => 'Dose alarms (silent, no vibration)';

  @override
  String get channelDescription =>
      'Rings at dose time until you take, snooze, or skip';

  @override
  String get alarmRenewalChannel => 'Reminder coverage';

  @override
  String get alarmRenewalBody =>
      'Open Mamiro to refresh your upcoming reminders.';

  @override
  String get testNotificationBody => 'This is how Mamiro rings at dose time.';

  @override
  String get cabinetTitle => 'Cabinet';

  @override
  String cabinetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count medications',
      one: '1 medication',
    );
    return '$_temp0';
  }

  @override
  String get cabinetSearch => 'Search medications';

  @override
  String get cabinetNoMatches => 'No matching medications';

  @override
  String get cabinetAll => 'All medications';

  @override
  String get cabinetOthers => 'Other medications';

  @override
  String get cabinetStockOk => 'No refills needed';

  @override
  String get cabinetSortAscending => 'Sort A to Z';

  @override
  String get cabinetSortDescending => 'Sort Z to A';

  @override
  String get cabinetEdit => 'Edit';

  @override
  String get cabinetFrequency => 'Frequency';

  @override
  String get cabinetQuantity => 'Quantity';

  @override
  String get restockPositive => 'Enter a number greater than zero';

  @override
  String get everyDay => 'Every day';

  @override
  String get medicationPreview => 'Preview';

  @override
  String get editorSchedule => 'Schedule';

  @override
  String get editorAppearance => 'Shape and color';

  @override
  String get editorColor => 'Color';

  @override
  String get editorExtras => 'Inventory and notes';

  @override
  String get editorOptional => 'Optional';

  @override
  String get editorApply => 'Apply';

  @override
  String get editorSelectDays => 'Choose days';

  @override
  String get editorAvailable => 'Pills on hand';

  @override
  String get editorThreshold => 'Refill at';

  @override
  String editorQuantity(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pills',
      one: '1 pill',
    );
    return '$_temp0';
  }

  @override
  String editorRefillAt(int count) {
    return 'Refill at $count';
  }

  @override
  String get editorSave => 'Save medication';

  @override
  String get editorAddTitle => 'Add medication';

  @override
  String get editorEditTitle => 'Edit medication';

  @override
  String get fieldName => 'Name';

  @override
  String get nameRequired => 'Give it a name';

  @override
  String get fieldDosage => 'Dosage';

  @override
  String get dosageHint => '10 mg';

  @override
  String get dosageRequired => 'Add a dosage';

  @override
  String get fieldNotes => 'Notes';

  @override
  String get notesHint => 'with breakfast';

  @override
  String get sectionTimes => 'Times';

  @override
  String get addTime => 'Add time';

  @override
  String get timeHelp => 'Tap a time to change it.';

  @override
  String get timesRequired => 'Add at least one time';

  @override
  String get sectionDays => 'Days';

  @override
  String get daysSpecific => 'Specific days';

  @override
  String get daysRequired => 'Pick at least one day';

  @override
  String get sectionInventory => 'Inventory';

  @override
  String get trackPills => 'Track remaining pills';

  @override
  String get trackPillsHelp =>
      'One pill is subtracted each time you take a dose.';

  @override
  String get pillCount => 'Pills on hand';

  @override
  String get countRequired => 'Add a count';

  @override
  String get thresholdField => 'Remind me to refill at';

  @override
  String get thresholdRequired => 'Add a refill level';

  @override
  String get wholeNumber => 'Enter a whole number';

  @override
  String get thresholdWarning =>
      'You\'re already at or below the refill level.';

  @override
  String get sectionAppearance => 'Appearance';

  @override
  String get shapeCapsule => 'Capsule';

  @override
  String get shapeTablet => 'Tablet';

  @override
  String get shapeSoftgel => 'Softgel';

  @override
  String get colorSage => 'Sage';

  @override
  String get colorMoss => 'Moss';

  @override
  String get colorTerracotta => 'Terracotta';

  @override
  String get colorClay => 'Clay';

  @override
  String get colorSand => 'Sand';

  @override
  String get colorSlate => 'Slate';

  @override
  String get colorInk => 'Ink';

  @override
  String get colorBlush => 'Blush';

  @override
  String get save => 'Save';

  @override
  String get deleteMedication => 'Delete medication';

  @override
  String get delete => 'Delete';

  @override
  String historyRange(String month, int first, int last) {
    return '$month $first – $last';
  }

  @override
  String historyToday(String date) {
    return 'Today, $date';
  }

  @override
  String historyTakenCount(int count) {
    return '$count taken';
  }

  @override
  String historySkippedCount(int count) {
    return '$count skipped';
  }

  @override
  String historyMissedCount(int count) {
    return '$count missed';
  }

  @override
  String get historyTitle => 'Last 7 days';

  @override
  String historyTaken(int taken, int total) {
    return '$taken of $total taken';
  }

  @override
  String get historyNoData => 'No doses to count yet.';

  @override
  String get streakNone => 'No streak yet';

  @override
  String streakDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count-day streak',
      one: '1-day streak',
    );
    return '$_temp0';
  }

  @override
  String get legendComplete => 'All taken';

  @override
  String get legendMixed => 'Missed or skipped';

  @override
  String get legendPending => 'In progress';

  @override
  String get legendEmpty => 'No doses';

  @override
  String get historyDayEmpty => 'No doses were scheduled.';

  @override
  String get sectionLog => 'Recent log';

  @override
  String get logEmpty => 'Takes, skips, and snoozes will land here.';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String logSkippedAt(String time) {
    return 'Skipped at $time';
  }

  @override
  String logSnoozedAt(String time) {
    return 'Snoozed at $time';
  }

  @override
  String logScheduled(String time) {
    return 'scheduled $time';
  }

  @override
  String get settingsDevice => 'On this device';

  @override
  String get notificationsActive => 'Notifications enabled';

  @override
  String get notificationsActiveShort => 'Alerts on';

  @override
  String get enableNotifications => 'Enable notifications';

  @override
  String get reviewAccess => 'Review';

  @override
  String get themePickerTitle => 'Mamiro theme';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsIntro =>
      'Mamiro can alert you even when the app is closed.';

  @override
  String get sectionAccess => 'Alarm access';

  @override
  String get accessNotifications => 'Notifications';

  @override
  String get iosNotificationHelp =>
      'In Settings, find Mamiro and turn on notifications.';

  @override
  String get accessNotificationsHelp => 'Get alarms when the app is closed.';

  @override
  String get accessExact => 'Exact timing';

  @override
  String get accessExactHelp => 'Ring on the minute';

  @override
  String get accessFullScreen => 'Full-screen alarms';

  @override
  String get accessFullScreenHelp => 'Show alarms over the lock screen';

  @override
  String get accessBannerFullScreen => 'Alarms won’t open in full screen';

  @override
  String get allow => 'Allow';

  @override
  String get open => 'Open';

  @override
  String get allowed => 'Allowed';

  @override
  String get sound => 'Sound';

  @override
  String get vibration => 'Vibration';

  @override
  String get banners => 'Pending doses';

  @override
  String get bannersHelp => 'On the Today screen';

  @override
  String get sectionSnooze => 'Snooze alarm';

  @override
  String minutesShort(int minutes) {
    return '$minutes min';
  }

  @override
  String get sectionTest => 'Test';

  @override
  String get testNow => 'Test alarm now';

  @override
  String get testClosed => 'Test with the app closed';

  @override
  String get testClosedHelp =>
      'Close Mamiro within 10 seconds to test the alarm with the app closed.';

  @override
  String testScheduled(String time) {
    return 'Test alarm set for $time';
  }

  @override
  String get sectionAdvanced => 'Advanced';

  @override
  String get restoreDemo => 'Restore demo cabinet';

  @override
  String get clearAll => 'Clear all data';

  @override
  String get demoRestored => 'Demo cabinet restored';

  @override
  String get cleared => 'All data cleared';

  @override
  String get restoreTitle => 'Replace your medications and history?';

  @override
  String get restoreBody =>
      'The demo replaces your medications with examples and deletes your dose history. This cannot be undone.';

  @override
  String get restoreConfirm => 'Replace';

  @override
  String get clearTitle => 'Delete Mamiro data?';

  @override
  String get clearBody =>
      'This permanently deletes all medications and their history in Mamiro on this device.';

  @override
  String get clearConfirm => 'Clear all';

  @override
  String get notFoundTitle => 'We couldn\'t find that screen.';

  @override
  String get notFoundBody => 'It may have moved. Head back to Today.';

  @override
  String get goToday => 'Go to Today';

  @override
  String get demoVitaminD3 => 'Vitamin D3';

  @override
  String get demoMagnesium => 'Magnesium';

  @override
  String get demoWithBreakfast => 'with breakfast';

  @override
  String get demoSameTimes => 'same times each day';

  @override
  String get demoBeforeBed => 'before bed';

  @override
  String get sectionTheme => 'Theme';

  @override
  String get themeNightApricot => 'Night blue & apricot';

  @override
  String get themeCobaltPeach => 'Cobalt & peach';

  @override
  String get themeTealCoral => 'Teal & coral';

  @override
  String get themePlumPeach => 'Plum & peach';

  @override
  String get themeDefault => 'Default';

  @override
  String undoTaken(String name) {
    return 'Taken: $name';
  }

  @override
  String undoSkipped(String name) {
    return 'Skipped: $name';
  }

  @override
  String undoRecorded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count doses recorded',
      one: '1 dose recorded',
    );
    return '$_temp0';
  }

  @override
  String lateTakeTitleOne(String name) {
    return 'When did you take $name?';
  }

  @override
  String lateTakeTitleMany(int count) {
    return 'When did you take these $count doses?';
  }

  @override
  String get lateTakeOther => 'Another time…';

  @override
  String lateTakeAdjusted(String time) {
    return 'Set to $time: it must be between the scheduled time and now.';
  }

  @override
  String get accessBannerNotifications =>
      'Alarms won\'t ring while the app is closed';

  @override
  String get accessBannerExact => 'Alarms may ring late';

  @override
  String get accessBannerEnable => 'Turn on';

  @override
  String get primerTitle => 'So Mamiro rings on time';

  @override
  String get primerClosedApp =>
      'Alarms ring at dose time, even when the app is closed.';

  @override
  String get primerActions =>
      'Manage single doses from the notification. Open Mamiro to review a group.';

  @override
  String get primerLater => 'You can change this anytime in Settings.';

  @override
  String get primerAllow => 'Allow alarms';

  @override
  String get primerNotNow => 'Not now';

  @override
  String earlyTakeTitle(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Take $count doses now?',
      one: 'Take $name now?',
    );
    return '$_temp0';
  }

  @override
  String earlyTakeBody(String time) {
    return 'It\'s scheduled for $time.';
  }

  @override
  String get welcomeTitle => 'Your medicines,\non time';

  @override
  String get welcomeBody =>
      'Plan your doses and get a reminder when the next one is due.';

  @override
  String get welcomePrivacy => 'Your data stays on your phone';

  @override
  String get welcomeAdd => 'Add my first medicine';

  @override
  String get welcomeExplore => 'Explore Mamiro';

  @override
  String get stepsWelcome => 'Welcome to Mamiro.';

  @override
  String get stepsCabinet => 'Your cabinet';

  @override
  String get stepsStart => 'Start with your first medicine';

  @override
  String get stepsAddAction => 'Add medicine';

  @override
  String get stepsAdd => 'Add a medicine';

  @override
  String get stepsTitle => 'First steps';

  @override
  String stepsProgress(int count) {
    return '$count of 3';
  }

  @override
  String get stepsEnable => 'Enable notifications';

  @override
  String get stepsTest => 'Try the alarm';

  @override
  String get stepsHide => 'Hide first steps';

  @override
  String get stepsAction => 'Turn on reminders';

  @override
  String get stepsDescription => 'Get reminders even when Mamiro is closed.';

  @override
  String stepsReminder(String time) {
    return 'Remind you at $time?';
  }

  @override
  String get stepsReminders => 'Remind you at each dose?';

  @override
  String get stepsPermission =>
      'Allow notifications to get reminders even when the app is closed.';

  @override
  String get stepsAllow => 'Allow notifications';

  @override
  String get stepsDone => 'Completed';

  @override
  String get restockTotal => 'New total';

  @override
  String addPills(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count pills',
      one: 'Add 1 pill',
    );
    return '$_temp0';
  }

  @override
  String get increaseCount => 'Add one pill';

  @override
  String get decreaseCount => 'Subtract one pill';

  @override
  String get doseTime => 'Dose time';

  @override
  String get recordDose => 'Record dose';

  @override
  String get lateTakeNow => 'Now';

  @override
  String get lateTakeOnTime => 'On time';

  @override
  String deleteTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String get deleteBody =>
      'It will leave Today and its alarms will stop. Your history will be kept.';

  @override
  String get retry => 'Retry';

  @override
  String get doseNotSaved => 'Not saved';

  @override
  String get dosePending => 'Still pending.';

  @override
  String retryGroup(int count) {
    return 'Retry all $count';
  }

  @override
  String undoGroup(int count) {
    return 'Undo all $count';
  }
}
