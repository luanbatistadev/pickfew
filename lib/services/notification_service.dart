import 'dart:ui';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../l10n/app_localizations.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  AppLocalizations get _l10n {
    final deviceLocale = PlatformDispatcher.instance.locale;
    final supported = AppLocalizations.supportedLocales.any((locale) => locale.languageCode == deviceLocale.languageCode);
    return lookupAppLocalizations(supported ? Locale(deviceLocale.languageCode) : AppLocalizations.supportedLocales.first);
  }

  String _formatGb(double value) => NumberFormat('0.0', _l10n.localeName).format(value);

  NotificationDetails get _notificationDetails => NotificationDetails(
    android: AndroidNotificationDetails(
      'cleanup_channel',
      _l10n.notifChannelCleanup,
      channelDescription: _l10n.notifChannelCleanupDescription,
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    ),
    iOS: const DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    ),
  );

  Future<void> initialize() async {
    if (_initialized) return;

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );

    await _notifications.initialize(settings: settings);
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    final android = await _notifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();

    final ios = await _notifications
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);

    return (android ?? ios) ?? false;
  }

  Future<void> showCleanupAnalysis({
    required int blurryCount,
    required int duplicatesCount,
    required int screenshotsCount,
    required double estimatedSpaceGB,
  }) async {
    final items = <String>[
      if (blurryCount > 0) _l10n.notifBlurryCount(blurryCount),
      if (duplicatesCount > 0) _l10n.notifDuplicatesCount(duplicatesCount),
      if (screenshotsCount > 0) _l10n.groupPrintCount(screenshotsCount),
    ];

    if (items.isEmpty) return;

    await _show(
      id: 1,
      title: _l10n.notifCleanupTitle,
      body: _l10n.notifCleanupBody(items.join(', '), _formatGb(estimatedSpaceGB)),
    );
  }

  Future<void> showStorageAlert({
    required int totalPhotos,
    required double estimatedSpaceGB,
  }) async {
    await _show(
      id: 2,
      title: _l10n.notifStorageTitle,
      body: _l10n.notifStorageBody(totalPhotos, _formatGb(estimatedSpaceGB)),
    );
  }

  Future<void> showOnThisDay({
    required int yearsAgo,
    required int photoCount,
  }) async {
    await _show(
      id: 3,
      title: _l10n.notifMemoriesTitle(yearsAgo),
      body: _l10n.notifMemoriesBody(photoCount),
    );
  }

  Future<void> showOldPhotosReminder({
    required int year,
    required int photoCount,
  }) async {
    await _show(
      id: 4,
      title: _l10n.notifOldPhotosTitle,
      body: _l10n.notifOldPhotosBody(photoCount, year),
    );
  }

  Future<void> scheduleWeeklyCleanup() async {
    await _notifications.zonedSchedule(
      id: 100,
      title: _l10n.notifWeeklyTitle,
      body: _l10n.notifWeeklyBody,
      scheduledDate: _nextWeekday(DateTime.monday, 10),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'weekly_cleanup',
          _l10n.notifChannelWeekly,
          channelDescription: _l10n.notifChannelWeeklyDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );
  }

  Future<void> scheduleOnThisDayDaily() async {
    await _notifications.zonedSchedule(
      id: 101,
      title: _l10n.homeSectionOnThisDay,
      body: _l10n.notifOnThisDayBody,
      scheduledDate: _nextInstanceOfTime(9, 0),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'on_this_day',
          _l10n.homeSectionOnThisDay,
          channelDescription: _l10n.notifChannelOnThisDayDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> scheduleRecurringNotifications() async {
    final prefs = await SharedPreferences.getInstance();
    final isScheduled = prefs.getBool('notifications_scheduled') ?? false;
    if (isScheduled) return;

    await scheduleWeeklyCleanup();
    await scheduleOnThisDayDaily();
    await prefs.setBool('notifications_scheduled', true);
  }

  Future<void> cancelAll() async {
    await _notifications.cancelAll();
  }

  Future<void> cancel(int id) async {
    await _notifications.cancel(id: id);
  }

  Future<void> _show({
    required int id,
    required String title,
    required String body,
  }) async {
    await _notifications.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: _notificationDetails,
    );
  }

  tz.TZDateTime _nextWeekday(int day, int hour) {
    var scheduledDate = _nextInstanceOfTime(hour, 0);
    while (scheduledDate.weekday != day) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    return scheduledDate;
  }

  tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    return scheduledDate;
  }
}
