import 'package:flutter/material.dart';

import '../services/google_calendar_service.dart';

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
  final GoogleCalendarService _calendarService = GoogleCalendarService.instance;

  static const double _uiScale = 1.2;

  late DateTime _selectedDate;
  bool _isSignedIn = false;
  bool _isLoading = false;
  String? _errorMessage;
  List<_ScheduleDay> _days = const [];

  @override
  void initState() {
    super.initState();
    _selectedDate = _startOfDay(DateTime.now());
    _initializeCalendar();
  }

  Future<void> _initializeCalendar() async {
    setState(() => _isLoading = true);
    final bool signedIn = await _calendarService.signInSilently();
    setState(() => _isSignedIn = signedIn);
    if (signedIn) {
      await _loadWeekEvents();
    }
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final DateTime monthAnchor = DateTime(now.year, now.month, 1);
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildCalendarHeader(monthAnchor),
            SizedBox(height: _s(12)),
            _buildCalendarCard(monthAnchor),
            SizedBox(height: _s(18)),
            _buildMonthlyReminderHeader(),
            SizedBox(height: _s(12)),
            if (_isLoading) _buildLoadingCard(),
            if (!_isLoading && !_isSignedIn) _buildConnectCard(),
            if (!_isLoading && _isSignedIn)
              for (final day in _days) ...[
                _buildDayCard(day),
                SizedBox(height: _s(12)),
              ],
            if (!_isLoading && _isSignedIn && _days.isEmpty) _buildEmptyCard(),
          ],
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

  Widget _buildCalendarCard(DateTime month) {
    final List<String> weekLabels = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    final List<_CalendarCell> cells = _buildMonthCells(month);
    final int selectedDay = _selectedDate.day;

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
              mainAxisExtent: 34,
            ),
            itemBuilder: (context, index) {
              final _CalendarCell cell = cells[index];
              final bool isSelected = cell.day == selectedDay;
              final bool isActive = cell.day > 0;
              final Color textColor = isSelected
                  ? Colors.white
                  : isActive
                      ? _textDark
                      : _textMuted.withValues(alpha: 0.5);

              return Center(
                child: GestureDetector(
                  onTap: isActive ? () => _selectDate(month, cell.day) : null,
                  child: Container(
                    width: _s(30),
                    height: _s(30),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected ? _primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(_s(10)),
                    ),
                    child: Text(
                      cell.day > 0 ? cell.day.toString() : '',
                      style: TextStyle(
                        fontSize: _s(11),
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: textColor,
                      ),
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

  Widget _buildConnectCard() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(_s(14)),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Connect Google Calendar',
            style: TextStyle(
              fontSize: _s(14),
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          SizedBox(height: _s(6)),
          Text(
            'Sign in to show your real schedule from Google Calendar.',
            style: TextStyle(
              fontSize: _s(11),
              color: _textMuted,
            ),
          ),
          SizedBox(height: _s(12)),
          GestureDetector(
            onTap: _connectCalendar,
            child: Container(
              padding: EdgeInsets.symmetric(vertical: _s(10)),
              decoration: BoxDecoration(
                color: _primary,
                borderRadius: BorderRadius.circular(_s(12)),
              ),
              child: Center(
                child: Text(
                  'Connect Google Calendar',
                  style: TextStyle(
                    fontSize: _s(12),
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
          if (_errorMessage != null) ...[
            SizedBox(height: _s(8)),
            Text(
              _errorMessage!,
              style: TextStyle(
                fontSize: _s(10),
                color: Colors.redAccent,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLoadingCard() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(_s(14)),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(_s(16)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: _s(18),
            height: _s(18),
            child: const CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: _s(10)),
          Text(
            'Loading Google Calendar...',
            style: TextStyle(
              fontSize: _s(12),
              color: _textMuted,
            ),
          ),
        ],
      ),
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
              ],
            ),
          ),
        ],
      ),
    );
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

  DateTime _startOfDay(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  DateTime _startOfWeek(DateTime date) {
    final int weekday = date.weekday % 7;
    return _startOfDay(date.subtract(Duration(days: weekday)));
  }

  Future<void> _connectCalendar() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    final bool signedIn = await _calendarService.signInInteractive();
    if (!mounted) return;
    if (!signedIn) {
      setState(() {
        _isSignedIn = false;
        _isLoading = false;
        _errorMessage = 'Sign-in cancelled or failed.';
      });
      return;
    }
    setState(() => _isSignedIn = true);
    await _loadWeekEvents();
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _selectDate(DateTime month, int day) async {
    final DateTime selected = DateTime(month.year, month.month, day);
    if (_isSameDay(_selectedDate, selected)) return;
    setState(() => _selectedDate = selected);
    if (_isSignedIn) {
      await _loadWeekEvents();
    }
  }

  Future<void> _loadWeekEvents() async {
    setState(() => _isLoading = true);
    final DateTime weekStart = _startOfWeek(_selectedDate);
    final DateTime weekEnd = weekStart.add(const Duration(days: 7));
    try {
      final items = await _calendarService.listEventsForRange(weekStart, weekEnd);
      final Map<DateTime, List<_ScheduleItem>> grouped = {};
      for (final event in items) {
        grouped.putIfAbsent(event.date, () => []).add(
              _ScheduleItem(
                time: event.timeLabel,
                title: event.title,
                subtitle: event.subtitle,
              ),
            );
      }
      final List<_ScheduleDay> days = List.generate(7, (index) {
        final DateTime day = weekStart.add(Duration(days: index));
        final String label = _weekDayLabel(day.weekday);
        final List<_ScheduleItem> reminders = grouped[day] ?? const [];
        return _ScheduleDay(
          dayLabel: label,
          dayNumber: day.day,
          reminders: reminders,
        );
      });
      if (!mounted) return;
      setState(() {
        _days = days;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to load Google Calendar events.';
      });
    }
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
  final String time;
  final String title;
  final String subtitle;

  const _ScheduleItem({
    required this.time,
    required this.title,
    required this.subtitle,
  });
}

class _CalendarCell {
  final int day;

  const _CalendarCell({required this.day});
}
