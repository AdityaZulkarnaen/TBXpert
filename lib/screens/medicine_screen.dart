import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/medicine_reminder.dart';
import '../models/user_profile.dart';
import '../services/google_calendar_service.dart';
import '../services/notification_service.dart';
import '../services/reminder_service.dart';
import '../services/reminder_store.dart';
import '../services/user_profile_service.dart';
import 'add_reminder_screen.dart';
import 'schedule_screen.dart';

const Color _primary = Color(0xFF0E7C8E);
const Color _primaryDark = Color(0xFF0A6B7A);
const Color _surface = Colors.white;
const Color _textDark = Color(0xFF0E2E36);
const Color _textMuted = Color(0xFF6C7E84);

class MedicineScreen extends StatefulWidget {
  const MedicineScreen({super.key});

  @override
  State<MedicineScreen> createState() => _MedicineScreenState();
}

class _MedicineScreenState extends State<MedicineScreen> {
  static DateTime _normalizeDay(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  static const int _onTimeWindowMinutes = 60;
  static const int _earlyCheckinWindowMinutes = 15;

  late DateTime _baseDate;
  late List<DateTime> _weekDates;
  static const double _uiScale = 1.15;

  late DateTime _selectedDate;

  final GoogleCalendarService _calendarService = GoogleCalendarService.instance;
  final ReminderService _reminderService = ReminderService.instance;
  final ReminderStore _reminderStore = ReminderStore.instance;
  final UserProfileService _profileService = UserProfileService.instance;
  final List<MedicineReminder> _reminders = <MedicineReminder>[];
  StreamSubscription<List<MedicineReminder>>? _reminderSub;
  StreamSubscription<UserProfile?>? _profileSub;
  bool _loadingReminders = true;
  UserProfile? _profile;
  int _streakCount = 0;

  @override
  void initState() {
    super.initState();
    final DateTime today = _normalizeDay(DateTime.now());
    _baseDate = today.subtract(Duration(days: today.weekday - 1));
    _weekDates = List.generate(
      7,
      (i) => DateTime(_baseDate.year, _baseDate.month, _baseDate.day + i),
    );
    _selectedDate = today;
    _bindProfile();
    _bindReminders();
  }

  void _bindProfile() {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    _profileSub?.cancel();
    _profileSub = _profileService.watchProfile(user.uid).listen(
      (profile) {
        if (!mounted) return;
        setState(() {
          _profile = profile;
          if (_reminders.isEmpty && profile?.medicationStreak != null) {
            _streakCount = profile!.medicationStreak!;
          }
        });
      },
      onError: (_) {},
    );
  }

  void _bindReminders() {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() {
        _loadingReminders = false;
        _reminders.clear();
      });
      _reminderStore.replaceAll(_reminders);
      NotificationService.instance.syncReminders(_reminders);
      return;
    }

    _reminderSub?.cancel();
    _reminderSub = _reminderService.watchReminders(user.uid).listen(
      (items) {
        if (!mounted) return;
        final List<MedicineReminder> sorted = List.of(items);
        setState(() {
          _loadingReminders = false;
          _reminders
            ..clear()
            ..addAll(sorted);
          _streakCount = _calculateOnTimeStreak();
        });
        _reminderStore.replaceAll(_reminders);
        _syncStreakToProfile(_streakCount);
        // Keep scheduled push notifications in sync with the latest reminders:
        // this fires on add, delete and "mark as done" since watchReminders
        // streams the full collection each time it changes.
        NotificationService.instance.syncReminders(_reminders);
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _loadingReminders = false);
      },
    );
  }

  @override
  void dispose() {
    _reminderSub?.cancel();
    _profileSub?.cancel();
    super.dispose();
  }

  String get _displayName {
    final String fromProfile = (_profile?.name ?? '').trim();
    if (fromProfile.isNotEmpty) return fromProfile;
    final String fromAuth =
        (FirebaseAuth.instance.currentUser?.displayName ?? '').trim();
    return fromAuth.isEmpty ? 'User' : fromAuth;
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.of(context).viewPadding.bottom;
    final List<MedicineReminder> dailyReminders = _reminders
        .where((reminder) => _isSameDay(reminder.date, _selectedDate))
        .toList();

    return SafeArea(
      bottom: false,
      child: Stack(
        children: [
          if (_loadingReminders)
            const Center(child: CircularProgressIndicator())
          else
            SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(_s(20), _s(12), _s(20), _s(140)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildProfileCard(),
                  SizedBox(height: _s(18)),
                  _buildWelcome(),
                  SizedBox(height: _s(16)),
                  _buildProgressCard(),
                  SizedBox(height: _s(18)),
                  Text(
                    "Today's reminder",
                    style: TextStyle(
                      fontSize: _s(18),
                      fontWeight: FontWeight.w600,
                      color: _textDark,
                    ),
                  ),
                  SizedBox(height: _s(12)),
                  for (int i = 0; i < dailyReminders.length; i++) ...[
                    _buildReminderCard(dailyReminders[i]),
                    SizedBox(height: _s(12)),
                  ],
                ],
              ),
            ),
          Positioned(
            right: _s(20),
            bottom: _s(84) + bottomInset,
            child: _buildAddReminderButton(),
          ),
        ],
      ),
    );
  }

  Future<void> _openAddReminder() async {
    final List<MedicineReminder>? reminders = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => AddReminderScreen(selectedDate: _selectedDate),
      ),
    );
    if (reminders == null || reminders.isEmpty) return;

    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final List<MedicineReminder> saved = await _reminderService.saveReminders(
        uid: user.uid,
        reminders: reminders,
      );
      if (!mounted) return;
      setState(() {
        _reminders.addAll(saved);
        _streakCount = _calculateOnTimeStreak();
      });
      _reminderStore.addAll(saved);
      _syncStreakToProfile(_streakCount);
      await _syncRemindersToCalendar(saved);
    } catch (error, stackTrace) {
      debugPrint('Failed to save reminder: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save reminder: $error')),
      );
    }
  }

  void _openSchedule() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => ScheduleScreen()),
    );
  }

  Future<void> _syncRemindersToCalendar(
      List<MedicineReminder> reminders) async {
    final bool signedIn = await _calendarService.ensureSignedIn();
    if (!signedIn) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Google Calendar not connected.')),
      );
      return;
    }
    try {
      final User? user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final profile = await UserProfileService.instance.fetchProfile(user.uid);
      final List<String> attendeeEmails = [
        if ((user.email ?? '').trim().isNotEmpty) user.email!.trim(),
        if ((profile?.picEmail ?? '').trim().isNotEmpty)
          profile!.picEmail!.trim(),
      ];
      await _calendarService.insertReminders(
        reminders,
        attendeeEmails: attendeeEmails,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reminder synced to Google Calendar.')),
      );
    } catch (error, stackTrace) {
      debugPrint('Failed to sync reminder: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to sync reminder: $error')),
      );
    }
  }

  Widget _buildProfileCard() {
    final String initial =
        _displayName.isNotEmpty ? _displayName[0].toUpperCase() : 'U';
    return Container(
      padding: EdgeInsets.symmetric(horizontal: _s(16), vertical: _s(12)),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(_s(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: _s(12),
            offset: Offset(0, _s(6)),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: _s(44),
            height: _s(44),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [Color(0xFF0E7C8E), Color(0xFF1FA0A5)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: TextStyle(
                fontSize: _s(18),
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          SizedBox(width: _s(12)),
          Expanded(
            child: Text(
              _displayName,
              style: TextStyle(
                fontSize: _s(16),
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
          ),
          SizedBox(width: _s(12)),
          Icon(Icons.notifications_none_rounded,
              color: _textDark, size: _s(24)),
        ],
      ),
    );
  }

  Widget _buildWelcome() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Welcome, $_displayName.',
          style: TextStyle(
            fontSize: _s(20),
            fontWeight: FontWeight.w600,
            color: Colors.black,
          ),
        ),
        SizedBox(height: _s(4)),
        Text(
          "Let's start your health journey here.",
          style: TextStyle(
            fontSize: _s(16),
            color: Colors.black,
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
  }

  Widget _buildProgressCard() {
    final int streakDays = _streakCount;
    final _DueStats dueStats = _calculateDueStats(_selectedDate);
    final double progress =
        dueStats.total == 0 ? 0.0 : dueStats.onTime / dueStats.total;

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF09637E), Color(0xFF088395)],
        ),
        borderRadius: BorderRadius.circular(_s(18)),
      ),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(_s(16), _s(16), _s(16), _s(12)),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: _s(100),
                    padding: EdgeInsets.symmetric(vertical: _s(10)),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(_s(14)),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.local_fire_department,
                          color: Color(0xFFF4B73F),
                          size: _s(48),
                        ),
                        SizedBox(height: _s(0)),
                        Text(
                          '$streakDays reminders',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: _s(14),
                            fontWeight: FontWeight.w600,
                            color: Colors.black,
                          ),
                        ),
                        Text(
                          'Total reminders',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: _s(10),
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF434652),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: _s(14)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${dueStats.onTime}',
                              style: TextStyle(
                                fontSize: _s(24),
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(width: _s(4)),
                            Text(
                              '/ ${dueStats.total}',
                              style: TextStyle(
                                fontSize: _s(16),
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: _s(8)),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(_s(8)),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: _s(18),
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.35),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                                Colors.white),
                          ),
                        ),
                        const Spacer(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Completed doses',
                                    style: TextStyle(
                                      fontSize: _s(12),
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                  SizedBox(height: _s(4)),
                                  Text(
                                    'Complete every dose to finish today\'s plan.',
                                    style: TextStyle(
                                      fontSize: _s(11),
                                      color: Colors.white70,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(_s(16), _s(0), _s(16), _s(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: _openSchedule,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'May 2026',
                        style:
                            TextStyle(fontSize: _s(12), color: Colors.white70),
                      ),
                      Container(
                        width: _s(28),
                        height: _s(28),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.white,
                          size: _s(18),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: _s(10)),
                LayoutBuilder(
                  builder: (context, constraints) {
                    const int dayCount = 7;
                    final double gap = _s(4);
                    final double pillWidth =
                        ((constraints.maxWidth - gap * (dayCount - 1)) /
                                dayCount)
                            .clamp(0.0, _s(38));
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(_weekDates.length, (index) {
                        final DateTime date = _weekDates[index];
                        final bool selected = _isSameDay(date, _selectedDate);
                        return _DayPill(
                          label: _weekDayLabel(date.weekday),
                          day: date.day.toString().padLeft(2, '0'),
                          selected: selected,
                          scale: _uiScale,
                          width: pillWidth,
                          onTap: () => setState(() => _selectedDate = date),
                        );
                      }),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReminderCard(MedicineReminder reminder) {
    final bool isDone = reminder.isDone;

    return Container(
      padding: EdgeInsets.fromLTRB(_s(14), _s(12), _s(14), _s(12)),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(_s(18)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: _s(10),
            offset: Offset(0, _s(6)),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: _s(36),
                height: _s(36),
                decoration: BoxDecoration(
                  color: const Color(0xFF09637E).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(_s(10)),
                ),
                child: Icon(
                  Icons.medication_rounded,
                  color: _primary,
                  size: _s(20),
                ),
              ),
              SizedBox(width: _s(12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          reminder.time,
                          style: TextStyle(
                            fontSize: _s(16),
                            fontWeight: FontWeight.w700,
                            color: _primary,
                          ),
                        ),
                        SizedBox(width: _s(10)),
                        Expanded(
                          child: Text(
                            reminder.name,
                            style: TextStyle(
                              fontSize: _s(14),
                              fontWeight: FontWeight.w600,
                              color: _textDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: _s(4)),
                    Text(
                      '${reminder.doseLabel} - ${reminder.consumeLabel}',
                      style: TextStyle(fontSize: _s(11), color: _textMuted),
                    ),
                  ],
                ),
              ),
              if (isDone) ...[
                SizedBox(width: _s(8)),
                _buildTimingBadge(_timingStatus(reminder)),
              ],
              SizedBox(width: _s(8)),
              GestureDetector(
                onTap: () => _confirmConsume(reminder),
                child: Container(
                  width: _s(22),
                  height: _s(22),
                  decoration: BoxDecoration(
                    color: isDone ? _primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(_s(6)),
                    border: isDone ? null : Border.all(color: Colors.black26),
                  ),
                  child: isDone
                      ? Icon(Icons.check, size: _s(16), color: Colors.white)
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          ),
          if (isDone) ...[
            SizedBox(height: _s(10)),
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: _s(10)),
              decoration: BoxDecoration(
                color: _primary,
                borderRadius: BorderRadius.circular(_s(12)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check, color: Colors.white, size: _s(16)),
                  SizedBox(width: _s(8)),
                  Text(
                    'Marked as done at ${reminder.doneAt}',
                    style: TextStyle(
                      fontSize: _s(12),
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAddReminderButton() {
    return GestureDetector(
      onTap: _openAddReminder,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: _s(22), vertical: _s(14)),
        decoration: BoxDecoration(
          color: _primary,
          borderRadius: BorderRadius.circular(_s(28)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: _s(16),
              offset: Offset(0, _s(8)),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add, color: Colors.white, size: _s(20)),
            SizedBox(width: _s(10)),
            Text(
              'Add Reminder',
              style: TextStyle(
                fontSize: _s(14),
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmConsume(MedicineReminder reminder) async {
    if (reminder.isDone) return;

    final DateTime now = DateTime.now();
    final DateTime dueAt = _dueAt(reminder);
    if (now.isBefore(dueAt)) {
      final int minutesEarly = dueAt.difference(now).inMinutes;
      if (minutesEarly > _earlyCheckinWindowMinutes) {
        final TimeOfDay scheduled = TimeOfDay.fromDateTime(dueAt);
        await showDialog<void>(
          context: context,
          builder: (context) {
            return AlertDialog(
              title: const Text('Too early'),
              content: Text(
                'This dose is scheduled at ${_formatTime(scheduled)}. '
                'You can only check in up to '
                '$_earlyCheckinWindowMinutes minutes before the scheduled time.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('OK'),
                ),
              ],
            );
          },
        );
        return;
      }
      final TimeOfDay scheduled = TimeOfDay.fromDateTime(dueAt);
      final bool? proceedEarly = await showDialog<bool>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const Text('Too early'),
            content: Text(
              'This dose is scheduled at ${_formatTime(scheduled)}. '
              'You are still too early. Continue to mark it as taken now?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Back'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Continue'),
              ),
            ],
          );
        },
      );

      if (proceedEarly != true) return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Confirm medication'),
          content: Text(
            'Have you already taken ${reminder.name} at ${reminder.time}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Not yet'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Yes, I did'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;
    final String doneAt = _formatTime(TimeOfDay.now());
    final int index = _reminders.indexOf(reminder);
    if (index == -1 || reminder.id == null) return;

    setState(() {
      _reminders[index] = reminder.copyWith(status: 'done', doneAt: doneAt);
    });
    _reminderStore.replaceAll(_reminders);

    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await _reminderService.markDone(
      uid: user.uid,
      reminderId: reminder.id!,
      doneAt: doneAt,
    );
    setState(() => _streakCount = _calculateOnTimeStreak());
    _syncStreakToProfile(_streakCount);
  }

  Future<void> _syncStreakToProfile(int streak) async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    if (_profile?.medicationStreak == streak) return;
    try {
      await _profileService.updateMedicationStreak(
        uid: user.uid,
        streak: streak,
      );
    } catch (_) {
      // Ignore sync errors; UI still shows the local streak.
    }
  }

  Widget _buildTimingBadge(_TimingStatus status) {
    final Color bg = switch (status) {
      _TimingStatus.early => const Color(0xFFE3F1FF),
      _TimingStatus.onTime => const Color(0xFFDBF2EE),
      _TimingStatus.late => const Color(0xFFFDE9E1),
    };
    final Color text = switch (status) {
      _TimingStatus.early => const Color(0xFF2B5C9A),
      _TimingStatus.onTime => const Color(0xFF0A6B7A),
      _TimingStatus.late => const Color(0xFFB5532A),
    };
    final String label = switch (status) {
      _TimingStatus.early => 'Early',
      _TimingStatus.onTime => 'On time',
      _TimingStatus.late => 'Late',
    };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: _s(8), vertical: _s(4)),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(_s(10)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: _s(10),
          fontWeight: FontWeight.w600,
          color: text,
        ),
      ),
    );
  }

  _DueStats _calculateDueStats(DateTime day) {
    if (_reminders.isEmpty) return const _DueStats(0, 0);
    final List<MedicineReminder> dayReminders = _reminders
        .where((reminder) => _isSameDay(reminder.date, day))
        .toList();
    final int done = dayReminders.where((reminder) => reminder.isDone).length;
    return _DueStats(done, dayReminders.length);
  }

  int _calculateOnTimeStreak() {
    return _reminders.length;
  }

  bool _isOnTime(MedicineReminder reminder) {
    if (!reminder.isDone) return false;
    final DateTime? doneAt = _doneAt(reminder);
    if (doneAt == null) return false;
    final DateTime dueAt = _dueAt(reminder);
    final int diff = doneAt.difference(dueAt).inMinutes.abs();
    return diff <= _onTimeWindowMinutes;
  }

  _TimingStatus _timingStatus(MedicineReminder reminder) {
    final DateTime? doneAt = _doneAt(reminder);
    if (doneAt == null) return _TimingStatus.late;
    final DateTime dueAt = _dueAt(reminder);
    final int diff = doneAt.difference(dueAt).inMinutes;
    if (diff < 0) return _TimingStatus.early;
    if (diff <= _onTimeWindowMinutes) return _TimingStatus.onTime;
    return _TimingStatus.late;
  }

  DateTime? _doneAt(MedicineReminder reminder) {
    final String? doneAt = reminder.doneAt;
    if (doneAt == null || doneAt.trim().isEmpty) return null;
    return _combineDateTime(reminder.date, doneAt);
  }

  DateTime _dueAt(MedicineReminder reminder) {
    return reminder.dueAt ?? _combineDateTime(reminder.date, reminder.time);
  }

  DateTime _combineDateTime(DateTime date, String time) {
    final parts = time.split(':');
    final int hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final int minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return DateTime(date.year, date.month, date.day, hour, minute);
  }

  double _s(double value) => value * _uiScale;

  String _formatTime(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String _weekDayLabel(int weekday) {
    switch (weekday) {
      case DateTime.monday:
        return 'Mon';
      case DateTime.tuesday:
        return 'Tue';
      case DateTime.wednesday:
        return 'Wed';
      case DateTime.thursday:
        return 'Thu';
      case DateTime.friday:
        return 'Fri';
      case DateTime.saturday:
        return 'Sat';
      default:
        return 'Sun';
    }
  }
}

enum _TimingStatus { early, onTime, late }

class _DueStats {
  final int onTime;
  final int total;

  const _DueStats(this.onTime, this.total);
}

class _DayPill extends StatelessWidget {
  final String label;
  final String day;
  final bool selected;
  final VoidCallback onTap;
  final double scale;
  final double width;

  const _DayPill({
    required this.label,
    required this.day,
    required this.onTap,
    required this.scale,
    required this.width,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color background = selected ? Colors.white : Colors.transparent;
    final Color textColor = selected ? _primary : Colors.white;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        padding: EdgeInsets.symmetric(vertical: _s(8)),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(_s(20)),
          border: selected ? null : Border.all(color: Colors.white24),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: _s(10),
                color: textColor.withValues(alpha: 0.85),
              ),
            ),
            SizedBox(height: _s(4)),
            Text(
              day,
              style: TextStyle(
                fontSize: _s(12),
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _s(double value) => value * scale;
}
