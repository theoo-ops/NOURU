/// Meal reminders as on-device scheduled notifications. Replaces the
/// sendMealReminders function and FCM: free, and works offline.
///
/// Instead of one repeating notification per meal, we schedule individual
/// notifications for the next [daysAhead] days. That lets the app cancel
/// today's reminder as soon as the meal is logged (the old server version
/// skipped meals already logged). Call [reschedule] on app start and whenever
/// reminder settings change; call [onMealLogged] after logging a meal.
///
/// iOS allows 64 pending notifications: 4 meals x 7 days = 28 at most.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../logic/dates.dart';
import '../models/profile.dart';

const _messages = {
  MealType.breakfast: ('Good morning! 🍳', 'Time for almusal. Log your breakfast to keep your day on track.'),
  MealType.lunch: ('Lunch time 🍛', "Kain na! Don't forget to add your lunch to today's log."),
  MealType.dinner: ('Dinner check-in 🍲', 'How was hapunan? Log your dinner to close out the day.'),
  MealType.snack: ('Merienda break 🍌', 'Having a snack? Add it so your totals stay accurate.'),
};

class ReminderService {
  ReminderService({FlutterLocalNotificationsPlugin? plugin, this.daysAhead = 7})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final int daysAhead;
  bool _ready = false;

  static const _channel = AndroidNotificationDetails(
    'meal_reminders',
    'Meal reminders',
    channelDescription: 'Reminders to log breakfast, lunch, dinner and snacks',
    importance: Importance.high,
    priority: Priority.high,
  );

  /// Call once at startup. [timezoneName] is the device IANA zone,
  /// e.g. from the flutter_timezone package ("Asia/Manila").
  Future<void> init(String timezoneName) async {
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation(timezoneName));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Manila'));
    }
    // flutter_local_notifications 20+ uses named parameters.
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ),
    );
    _ready = true;
  }

  /// Asks for notification permission (Android 13+ / iOS). Returns true if granted.
  Future<bool> requestPermission() async {
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    final a = await android?.requestNotificationsPermission();
    final i = await ios?.requestPermissions(alert: true, badge: true, sound: true);
    return (a ?? true) && (i ?? true);
  }

  /// Stable id per (date, meal) so a single day's reminder can be cancelled.
  static int notificationId(String date, MealType meal) {
    final day = daysBetween('2024-01-01', date);
    return day * 10 + meal.index;
  }

  /// Cancels all meal reminders and schedules the next [daysAhead] days.
  /// [loggedToday] = meals already logged today (their reminder is skipped).
  Future<void> reschedule(ReminderSettings settings, {Set<MealType> loggedToday = const {}}) async {
    if (!_ready) throw StateError('Call ReminderService.init() first');
    await _plugin.cancelAll();
    if (!settings.enabled) return;

    final now = tz.TZDateTime.now(tz.local);
    final today = dateKey(DateTime(now.year, now.month, now.day));

    for (var offset = 0; offset < daysAhead; offset++) {
      final date = addDays(today, offset);
      final y = int.parse(date.substring(0, 4));
      final m = int.parse(date.substring(5, 7));
      final d = int.parse(date.substring(8, 10));

      for (final meal in MealType.values) {
        final slot = settings.meals[meal];
        if (slot == null || !slot.enabled) continue;
        if (offset == 0 && loggedToday.contains(meal)) continue;
        final hh = int.parse(slot.time.substring(0, 2));
        final mm = int.parse(slot.time.substring(3, 5));
        final when = tz.TZDateTime(tz.local, y, m, d, hh, mm);
        if (!when.isAfter(now)) continue;

        final (title, body) = _messages[meal]!;
        try {
          await _plugin.zonedSchedule(
            id: notificationId(date, meal),
            title: title,
            body: body,
            scheduledDate: when,
            notificationDetails: const NotificationDetails(android: _channel, iOS: DarwinNotificationDetails()),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: 'meal_reminder:${meal.name}:$date',
          );
        } catch (e) {
          debugPrint('ReminderService: could not schedule $meal on $date: $e');
        }
      }
    }
  }

  /// Cancels the reminder for a meal that was just logged.
  Future<void> onMealLogged(MealType meal, String date) => _plugin.cancel(id: notificationId(date, meal));

  Future<void> cancelAll() => _plugin.cancelAll();
}
