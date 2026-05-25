import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/medicine_reminder.dart';
import '../services/reminder_service.dart';
import '../services/reminder_store.dart';

const Color _primary = Color(0xFF088395);
const Color _primaryDark = Color(0xFF09637E);
const Color _surface = Colors.white;
const Color _textDark = Color(0xFF0E2E36);
const Color _textMuted = Color(0xFF6C7E84);
const Color _background = Color(0xFFF4FAFB);

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  final ReminderStore _reminderStore = ReminderStore.instance;
  final ReminderService _reminderService = ReminderService.instance;
  StreamSubscription<List<MedicineReminder>>? _reminderSub;

  static const double _uiScale = 1.2;

  late DateTime _selectedDate;
  bool _loadingReminders = true;

  @override
  void initState() {
    super.initState();
    _selectedDate = _startOfDay(DateTime.now());
    _bindReminders();
  }

  void _bindReminders() {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => _loadingReminders = false);
      _reminderStore.replaceAll(const []);
      return;
    }

    _reminderSub?.cancel();
    _reminderSub = _reminderService.watchReminders(user.uid).listen(
      (items) {
        if (!mounted) return;
        setState(() => _loadingReminders = false);
        _reminderStore.replaceAll(items);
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'Schedule',
          style: TextStyle(
            color: _textDark,
            fontWeight: FontWeight.w700,
            fontSize: _s(18),
          ),
        ),
        iconTheme: IconThemeData(color: _textDark),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(_s(20), _s(12), _s(20), _s(24)),
        child: _loadingReminders
            ? const Center(child: Padding(padding: EdgeInsets.only(top: 64), child: CircularProgressIndicator()))
            : ValueListenableBuilder<List<MedicineReminder>>(
                valueListenable: _reminderStore.reminders,
                builder: (context, reminders, _) {
                  final DateTime monthAnchor =
                      DateTime(_selectedDate.year, _selectedDate.month, 1);
                  final List<_ScheduleDay> days =
                      _buildWeekDays(reminders, _selectedDate);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildCalendarHeader(monthAnchor),
                      SizedBox(height: _s(12)),
                      _buildCalendarCard(monthAnchor, reminders),
                      SizedBox(height: _s(18)),
                      _buildMonthlyReminderHeader(),
                      SizedBox(height: _s(12)),
                      for (final day in days) ...[
                        _buildDayCard(day),
                        SizedBox(height: _s(12)),
                      ],
                      if (days.isEmpty) _buildEmptyCard(),
                    ],
                  );
                },
              ),
      ),
    );
  }

  Widget _buildCalendarHeader(DateTime month) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          _monthLabel(month),
          style: TextStyle(
            fontSize: _s(16),
            fontWeight: FontWeight.w700,
            color: _textDark,
          ),
        ),
        Container(
          width: _s(34),
          height: _s(34),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_s(12)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: _s(10),
                offset: Offset(0, _s(6)),
              ),
            ],
          ),
          child: Icon(Icons.settings, size: _s(18), color: _textMuted),
        ),
      ],
    );
  }

  Widget _buildCalendarCard(DateTime month, List<MedicineReminder> reminders) {
    final List<String> weekLabels = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    final List<_CalendarCell> cells = _buildMonthCells(month);
    final int selectedDay = _selectedDate.day;
    final Map<int, List<MedicineReminder>> dayCounts =
        _buildDayCounts(reminders, month);

    return Container(
      padding: EdgeInsets.fromLTRB(_s(16), _s(14), _s(16), _s(16)),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(_s(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: _s(14),
            offset: Offset(0, _s(8)),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(height: _s(4)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: weekLabels
                .map(
                  (label) => Expanded(
                    child: Center(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: _s(11),
                          color: _textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          SizedBox(height: _s(10)),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cells.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisExtent: 40,
            ),
            itemBuilder: (context, index) {
              final _CalendarCell cell = cells[index];
              final bool isSelected = cell.day == selectedDay;
              final bool isActive = cell.day > 0;
                final List<MedicineReminder> dayItems =
                  isActive ? (dayCounts[cell.day] ?? const []) : const [];
              final Color textColor = isSelected
                  ? Colors.white
                  : isActive
                      ? _textDark
                      : _textMuted.withValues(alpha: 0.5);

              return Center(
                child: GestureDetector(
                  onTap: isActive ? () => _selectDate(month, cell.day) : null,
                  child: Container(
                    width: _s(34),
                    height: _s(36),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected ? _primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(_s(10)),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          cell.day > 0 ? cell.day.toString() : '',
                          style: TextStyle(
                            fontSize: _s(11),
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: textColor,
                          ),
                        ),
                        SizedBox(height: _s(3)),
                        _buildEventDots(dayItems, isSelected),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyReminderHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'Monthly reminder',
          style: TextStyle(
            fontSize: _s(15),
            fontWeight: FontWeight.w700,
            color: _textDark,
          ),
        ),
        Text(
          _dateLabel(_selectedDate),
          style: TextStyle(
            fontSize: _s(11),
            fontWeight: FontWeight.w600,
            color: _primaryDark,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyCard() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(_s(14)),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(_s(16)),
      ),
      child: Text(
        'No reminder.',
        style: TextStyle(
          fontSize: _s(12),
          color: _textMuted,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildDayCard(_ScheduleDay day) {
    return Container(
      padding: EdgeInsets.all(_s(12)),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(_s(16)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: _s(12),
            offset: Offset(0, _s(6)),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildDateBadge(day),
          SizedBox(width: _s(12)),
          Expanded(
            child: day.reminders.isEmpty
                ? Text(
                    'No reminder.',
                    style: TextStyle(
                      fontSize: _s(12),
                      color: _textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                : Column(
                    children: day.reminders
                        .map((item) => _buildReminderItem(item))
                        .toList(),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateBadge(_ScheduleDay day) {
    return Container(
      width: _s(46),
      padding: EdgeInsets.symmetric(vertical: _s(8)),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(_s(12)),
      ),
      child: Column(
        children: [
          Text(
            day.dayLabel.toUpperCase(),
            style: TextStyle(
              fontSize: _s(10),
              color: _primaryDark,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: _s(4)),
          Text(
            day.dayNumber.toString().padLeft(2, '0'),
            style: TextStyle(
              fontSize: _s(14),
              fontWeight: FontWeight.w800,
              color: _primaryDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReminderItem(_ScheduleItem item) {
    return Container(
      margin: EdgeInsets.only(bottom: _s(8)),
      padding: EdgeInsets.fromLTRB(_s(12), _s(10), _s(12), _s(10)),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(_s(12)),
      ),
      child: Row(
        children: [
          Text(
            item.time,
            style: TextStyle(
              fontSize: _s(12),
              fontWeight: FontWeight.w700,
              color: _primaryDark,
            ),
          ),
          SizedBox(width: _s(12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: TextStyle(
                    fontSize: _s(12),
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
                SizedBox(height: _s(2)),
                Text(
                  item.subtitle,
                  style: TextStyle(
                    fontSize: _s(10),
                    color: _textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: _s(4)),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: _s(8), vertical: _s(3)),
                  decoration: BoxDecoration(
                    color: item.isDone ? _primary.withValues(alpha: 0.12) : _background,
                    borderRadius: BorderRadius.circular(_s(999)),
                  ),
                  child: Text(
                    item.isDone ? 'Done' : 'Belum',
                    style: TextStyle(
                      fontSize: _s(9),
                      fontWeight: FontWeight.w700,
                      color: item.isDone ? _primaryDark : _textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (item.id != null) ...[
            SizedBox(width: _s(8)),
            GestureDetector(
              onTap: () => _confirmDeleteReminder(item),
              child: Padding(
                padding: EdgeInsets.all(_s(4)),
                child: Icon(
                  Icons.delete_outline,
                  size: _s(18),
                  color: const Color(0xFFD7625B),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmDeleteReminder(_ScheduleItem item) async {
    final String? reminderId = item.id;
    if (reminderId == null) return;

    final bool confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_s(16)),
            ),
            title: Text(
              'Hapus reminder?',
              style: TextStyle(
                fontSize: _s(16),
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
            content: Text(
              'Reminder "${item.title}" pukul ${item.time} akan dihapus.',
              style: TextStyle(fontSize: _s(13), color: _textMuted),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(
                  'Batal',
                  style: TextStyle(color: _textMuted, fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text(
                  'Hapus',
                  style: TextStyle(
                    color: Color(0xFFD7625B),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed) return;

    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await _reminderService.deleteReminder(
        uid: user.uid,
        reminderId: reminderId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reminder dihapus.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menghapus reminder.')),
      );
    }
  }

  List<_CalendarCell> _buildMonthCells(DateTime month) {
    final DateTime firstDay = DateTime(month.year, month.month, 1);
    final int daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final int leadingEmpty = firstDay.weekday % 7;
    final List<_CalendarCell> cells = [];

    for (int i = 0; i < leadingEmpty; i++) {
      cells.add(const _CalendarCell(day: 0));
    }
    for (int day = 1; day <= daysInMonth; day++) {
      cells.add(_CalendarCell(day: day));
    }
    while (cells.length % 7 != 0) {
      cells.add(const _CalendarCell(day: 0));
    }

    return cells;
  }

  String _monthLabel(DateTime date) {
    const List<String> months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[date.month - 1]} ${date.year}';
  }

  String _dateLabel(DateTime date) {
    const List<String> months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Map<int, List<MedicineReminder>> _buildDayCounts(
    List<MedicineReminder> reminders,
    DateTime month,
  ) {
    final Map<int, List<MedicineReminder>> counts = {};
    for (final reminder in reminders) {
      if (reminder.date.year != month.year || reminder.date.month != month.month) {
        continue;
      }
      counts.putIfAbsent(reminder.date.day, () => []).add(reminder);
    }
    return counts;
  }

  Widget _buildEventDots(List<MedicineReminder> reminders, bool isSelected) {
    if (reminders.isEmpty) return const SizedBox(height: 6);
    final List<MedicineReminder> shown = reminders.take(3).toList();

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(shown.length, (index) {
        final MedicineReminder reminder = shown[index];
        final bool done = reminder.doneAt != null;
        final Color fillColor = done ? _primary : _textMuted.withValues(alpha: 0.7);

        return Container(
          width: _s(4),
          height: _s(4),
          margin: EdgeInsets.symmetric(horizontal: _s(1.5)),
          decoration: BoxDecoration(
            color: fillColor,
            border: isSelected
                ? Border.all(color: Colors.white.withValues(alpha: 0.9), width: _s(0.6))
                : null,
            shape: BoxShape.circle,
          ),
        );
      }),
    );
  }

  DateTime _startOfDay(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  DateTime _startOfWeek(DateTime date) {
    final int weekday = date.weekday % 7;
    return _startOfDay(date.subtract(Duration(days: weekday)));
  }

  Future<void> _selectDate(DateTime month, int day) async {
    final DateTime selected = DateTime(month.year, month.month, day);
    if (_isSameDay(_selectedDate, selected)) return;
    setState(() => _selectedDate = selected);
  }

  List<_ScheduleDay> _buildWeekDays(
    List<MedicineReminder> reminders,
    DateTime selectedDate,
  ) {
    final DateTime weekStart = _startOfWeek(selectedDate);
    final Map<DateTime, List<MedicineReminder>> grouped = {};
    for (final reminder in reminders) {
      final DateTime day = _startOfDay(reminder.date);
      grouped.putIfAbsent(day, () => []).add(reminder);
    }

    return List.generate(7, (index) {
      final DateTime day = weekStart.add(Duration(days: index));
      final String label = _weekDayLabel(day.weekday);
      final List<MedicineReminder> dayReminders = grouped[day] ?? const [];
      final List<_ScheduleItem> items = dayReminders
          .map(
            (reminder) => _ScheduleItem(
              id: reminder.id,
              time: reminder.time,
              title: reminder.name,
              subtitle: '${reminder.doseLabel} - ${reminder.consumeLabel}',
              isDone: reminder.isDone,
            ),
          )
          .toList();

      return _ScheduleDay(
        dayLabel: label,
        dayNumber: day.day,
        reminders: items,
      );
    });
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

  double _s(double value) => value * _uiScale;
}

class _ScheduleDay {
  final String dayLabel;
  final int dayNumber;
  final List<_ScheduleItem> reminders;

  const _ScheduleDay({
    required this.dayLabel,
    required this.dayNumber,
    required this.reminders,
  });
}

class _ScheduleItem {
  final String? id;
  final String time;
  final String title;
  final String subtitle;
  final bool isDone;

  const _ScheduleItem({
    required this.id,
    required this.time,
    required this.title,
    required this.subtitle,
    required this.isDone,
  });
}

class _CalendarCell {
  final int day;

  const _CalendarCell({required this.day});
}
