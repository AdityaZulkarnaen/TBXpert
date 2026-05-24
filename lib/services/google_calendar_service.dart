import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/calendar/v3.dart' as calendar;
import 'package:http/http.dart' as http;

import '../models/medicine_reminder.dart';

class CalendarEventItem {
  final DateTime date;
  final String timeLabel;
  final String title;
  final String subtitle;

  const CalendarEventItem({
    required this.date,
    required this.timeLabel,
    required this.title,
    required this.subtitle,
  });
}

class GoogleCalendarService {
  GoogleCalendarService._();

  static final GoogleCalendarService instance = GoogleCalendarService._();

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: [calendar.CalendarApi.calendarScope],
  );

  GoogleSignInAccount? _currentUser;

  Future<bool> signInSilently() async {
    try {
      _currentUser = await _googleSignIn.signInSilently();
      if (_currentUser == null) return false;
      await _signInFirebase(_currentUser!);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> signInInteractive() async {
    try {
      _currentUser = await _googleSignIn.signIn();
      if (_currentUser == null) return false;
      await _signInFirebase(_currentUser!);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> ensureSignedIn() async {
    if (_currentUser != null) return true;
    if (await signInSilently()) return true;
    return signInInteractive();
  }

  Future<void> signOut() async {
    _currentUser = null;
    await FirebaseAuth.instance.signOut();
    await _googleSignIn.signOut();
  }

  Future<List<CalendarEventItem>> listEventsForRange(
    DateTime start,
    DateTime end,
  ) async {
    final calendar.CalendarApi? api = await _getCalendarApi();
    if (api == null) return [];

    final events = await api.events.list(
      'primary',
      timeMin: start.toUtc(),
      timeMax: end.toUtc(),
      singleEvents: true,
      orderBy: 'startTime',
    );

    final items = events.items ?? [];
    return items
        .map((event) {
          final DateTime? startTime = _eventStart(event);
          if (startTime == null) return null;
          final String timeLabel = event.start?.date != null
              ? 'All day'
              : _formatTime(startTime);

          return CalendarEventItem(
            date: DateTime(startTime.year, startTime.month, startTime.day),
            timeLabel: timeLabel,
            title: event.summary ?? 'Untitled event',
            subtitle: event.description ?? 'Google Calendar',
          );
        })
        .whereType<CalendarEventItem>()
        .toList();
  }

  Future<void> insertReminders(
    List<MedicineReminder> reminders, {
    List<String> attendeeEmails = const [],
  }) async {
    if (reminders.isEmpty) return;
    final calendar.CalendarApi? api = await _getCalendarApi();
    if (api == null) {
      throw StateError('Google Calendar is not connected.');
    }

    final List<calendar.EventAttendee> attendees = attendeeEmails
        .map((email) => email.trim())
        .where((email) => email.isNotEmpty)
        .toSet()
        .map((email) => calendar.EventAttendee(email: email))
        .toList();

    for (final reminder in reminders) {
      final DateTime start = _combineDateTime(reminder.date, reminder.time);
      final DateTime end = start.add(const Duration(minutes: 30));
      final event = calendar.Event(
        summary: reminder.name,
        description: '${reminder.doseLabel} - ${reminder.consumeLabel}',
        attendees: attendees.isEmpty ? null : attendees,
        start: calendar.EventDateTime(
          dateTime: start,
          timeZone: start.timeZoneName,
        ),
        end: calendar.EventDateTime(
          dateTime: end,
          timeZone: end.timeZoneName,
        ),
      );
      await api.events.insert(
        event,
        'primary',
        sendUpdates: attendees.isEmpty ? 'none' : 'all',
      );
    }
  }

  Future<calendar.CalendarApi?> _getCalendarApi() async {
    final bool signedIn = await ensureSignedIn();
    if (!signedIn) return null;

    final GoogleSignInAccount account = _currentUser!;
    final Map<String, String> headers = await account.authHeaders;
    final http.Client client = _GoogleAuthClient(headers);
    return calendar.CalendarApi(client);
  }

  Future<void> _signInFirebase(GoogleSignInAccount account) async {
    if (FirebaseAuth.instance.currentUser != null) return;
    final GoogleSignInAuthentication auth = await account.authentication;
    final credential = GoogleAuthProvider.credential(
      idToken: auth.idToken,
      accessToken: auth.accessToken,
    );
    await FirebaseAuth.instance.signInWithCredential(credential);
  }

  DateTime? _eventStart(calendar.Event event) {
    if (event.start?.dateTime != null) return event.start!.dateTime!;
    if (event.start?.date != null) {
      final date = event.start!.date!;
      return DateTime(date.year, date.month, date.day);
    }
    return null;
  }

  DateTime _combineDateTime(DateTime date, String time) {
    final parts = time.split(':');
    final int hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final int minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return DateTime(date.year, date.month, date.day, hour, minute);
  }

  String _formatTime(DateTime date) {
    final String hour = date.hour.toString().padLeft(2, '0');
    final String minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

class _GoogleAuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _client = http.Client();

  _GoogleAuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _client.send(request);
  }
}
