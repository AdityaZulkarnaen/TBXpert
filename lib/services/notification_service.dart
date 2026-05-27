import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/medicine_reminder.dart';

/// Schedules local "time to take your medicine" push notifications that fire at
/// each reminder's [MedicineReminder.dueAt], even while the app is closed.
///
/// The medicine screen already streams the full set of reminders from
/// Firestore, so [syncReminders] is the single entry point: it cancels every
/// previously scheduled alarm and re-schedules the upcoming, not-yet-taken
/// doses. That keeps the notifications in lock-step with adds, deletes and
/// "mark as done" without each call site having to manage alarms itself.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const String _channelId = 'medicine_reminders';
  static const String _channelName = 'Medicine reminders';
  static const String _channelDescription =
      'Reminders to take your medicine on time';

  /// Android caps the number of pending exact alarms an app can hold (~500).
  /// We only ever schedule the soonest doses; the screen re-syncs whenever the
  /// reminder list changes, so further-out doses get scheduled over time.
  static const int _maxScheduled = 200;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  /// Sets up the timezone database, the notification channel and the plugin.
  /// Safe to call more than once.
  Future<void> init() async {
    if (_initialized) return;

    tzdata.initializeTimeZones();
    try {
      final String timeZoneName =
          (await FlutterTimezone.getLocalTimezone()).identifier;
      tz.setLocalLocation(tz.getLocation(timeZoneName));
    } catch (error) {
      debugPrint('NotificationService: failed to resolve timezone: $error');
    }

    const AndroidInitializationSettings androidInit =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      settings: const InitializationSettings(android: androidInit, iOS: iosInit),
    );

    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            _channelId,
            _channelName,
            description: _channelDescription,
            importance: Importance.max,
          ),
        );

    _initialized = true;
  }

  /// Asks the user for notification permission (Android 13+, iOS). Exact-alarm
  /// permission is declared as USE_EXACT_ALARM in the manifest, which is
  /// auto-granted for reminder apps, so no runtime prompt is needed there.
  Future<void> requestPermissions() async {
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();

    await _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  /// Cancels all existing reminder notifications and schedules a fresh set for
  /// every pending dose whose time is still in the future.
  Future<void> syncReminders(List<MedicineReminder> reminders) async {
    if (!_initialized) await init();

    await _plugin.cancelAll();

    final DateTime now = DateTime.now();
    final List<MedicineReminder> upcoming = reminders
        .where((r) => !r.isDone && r.id != null && _dueTime(r).isAfter(now))
        .toList()
      ..sort((a, b) => _dueTime(a).compareTo(_dueTime(b)));

    for (final MedicineReminder reminder in upcoming.take(_maxScheduled)) {
      await _schedule(reminder);
    }
  }

  Future<void> _schedule(MedicineReminder reminder) async {
    final tz.TZDateTime when = tz.TZDateTime.from(_dueTime(reminder), tz.local);

    const NotificationDetails details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.max,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    try {
      await _plugin.zonedSchedule(
        id: _notificationId(reminder.id!),
        title: 'Time to take ${reminder.name}',
        body: '${reminder.doseLabel} • ${reminder.consumeLabel}',
        scheduledDate: when,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: reminder.id,
      );
    } catch (error) {
      debugPrint('NotificationService: failed to schedule ${reminder.id}: $error');
    }
  }

  /// Cancels a single reminder's pending notification.
  Future<void> cancel(String reminderId) async {
    await _plugin.cancel(id: _notificationId(reminderId));
  }

  /// The exact moment the dose is due: prefer the stored [dueAt], otherwise
  /// rebuild it from the date + "HH:mm" time string.
  DateTime _dueTime(MedicineReminder reminder) {
    if (reminder.dueAt != null) return reminder.dueAt!;
    final List<String> parts = reminder.time.split(':');
    final int hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final int minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return DateTime(
      reminder.date.year,
      reminder.date.month,
      reminder.date.day,
      hour,
      minute,
    );
  }

  /// Maps a Firestore document id to a stable positive 31-bit int that the
  /// notification plugin requires.
  int _notificationId(String reminderId) => reminderId.hashCode & 0x7fffffff;
}
