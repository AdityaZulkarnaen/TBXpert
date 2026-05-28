import 'package:flutter/material.dart';

import '../models/medicine_reminder.dart';

class AddReminderScreen extends StatefulWidget {
  final DateTime selectedDate;

  const AddReminderScreen({super.key, required this.selectedDate});

  @override
  State<AddReminderScreen> createState() => _AddReminderScreenState();
}

class _AddReminderScreenState extends State<AddReminderScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _doseController =
      TextEditingController(text: '1');
  final TextEditingController _durationController =
      TextEditingController(text: '5');

  String _schedule = 'Everyday';
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);
  String _doseUnit = 'Tablet';
  String _consumeWhen = 'After Meal';
  int _timesPerDay = 3;
  String _durationUnit = 'Month';

  FixedExtentScrollController? _hourController;
  FixedExtentScrollController? _minuteController;

  static const Color _primary = Color(0xFF09637E);
  static const Color _background = Color(0xFFEBF4F6);
  static const Color _textDark = Color(0xFF0E2E36);
  static const Color _textMuted = Color(0xFF7C8A92);
  static const double _uiScale = 1.15;
  static const double _wheelScale = 1.25;

  @override
  void dispose() {
    _nameController.dispose();
    _doseController.dispose();
    _durationController.dispose();
    _hourController?.dispose();
    _minuteController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _ensureWheelControllers();
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(_s(20), _s(12), _s(20), _s(120)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: _buildScheduleChip('Everyday')),
                        SizedBox(width: _s(10)),
                        Expanded(child: _buildScheduleChip('Weekly')),
                        SizedBox(width: _s(10)),
                        Expanded(child: _buildScheduleChip('Monthly')),
                      ],
                    ),
                    SizedBox(height: _s(18)),
                    _buildTimeSelector(),
                    SizedBox(height: _s(20)),
                    _buildInputLabel('Medicine name'),
                    _buildTextField(
                        controller: _nameController, hintText: 'Paracetamol'),
                    SizedBox(height: _s(14)),
                    _buildInputLabel('Dose'),
                    Row(
                      children: [
                        Expanded(
                          child: _buildTextField(
                            controller: _doseController,
                            hintText: '1',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        SizedBox(width: _s(12)),
                        SizedBox(
                          width: _s(120),
                          child: _buildDropdown(
                            value: _doseUnit,
                            items: const ['Tablet', 'Capsule', 'ml'],
                            onChanged: (value) {
                              if (value == null) return;
                              setState(() => _doseUnit = value);
                            },
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: _s(8)),
                    _buildInputLabel('Consume when?'),
                    Row(
                      children: [
                        _buildConsumeOption('Before Meal'),
                        SizedBox(width: _s(12)),
                        _buildConsumeOption('After Meal'),
                      ],
                    ),
                    SizedBox(height: _s(8)),
                    _buildInputLabel('How many times a day?'),
                    Row(
                      children: [
                        Expanded(child: _buildRadioOption('1 times', 1)),
                        Expanded(child: _buildRadioOption('2 times', 2)),
                        Expanded(child: _buildRadioOption('3 times', 3)),
                      ],
                    ),
                    SizedBox(height: _s(14)),
                    _buildInputLabel('How long?'),
                    Row(
                      children: [
                        Expanded(
                          child: _buildTextField(
                            controller: _durationController,
                            hintText: '5',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        SizedBox(width: _s(12)),
                        SizedBox(
                          width: _s(120),
                          child: _buildDropdown(
                            value: _durationUnit,
                            items: const ['Day', 'Week', 'Month'],
                            onChanged: (value) {
                              if (value == null) return;
                              setState(() => _durationUnit = value);
                            },
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: _s(22)),
                    GestureDetector(
                      onTap: _saveReminder,
                      child: Container(
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(vertical: _s(14)),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF09637E), Color(0xFF088395)],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                          borderRadius: BorderRadius.circular(_s(28)),
                        ),
                        child: Text(
                          'Save reminder',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: _s(18),
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: EdgeInsets.fromLTRB(_s(20), _s(12), _s(20), _s(12)),
      decoration: const BoxDecoration(
        color: _background,
        border: Border(
          bottom: BorderSide(color: Color(0x1A0E2E36)),
        ),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: Container(
              width: _s(40),
              height: _s(40),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.chevron_left,
                color: _textDark,
                size: _s(24),
              ),
            ),
          ),
          SizedBox(width: _s(12)),
          Expanded(
            child: Text(
              'Add reminder',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: _s(24),
                fontWeight: FontWeight.w700,
                color: Color(0xFF09637E),
              ),
            ),
          ),
          SizedBox(width: _s(52)),
        ],
      ),
    );
  }

  Widget _buildScheduleChip(String label) {
    final bool active = _schedule == label;
    return GestureDetector(
      onTap: () => setState(() => _schedule = label),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: _s(8), vertical: _s(8)),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: active
              ? const LinearGradient(
                  colors: [Color(0xFF09637E), Color(0xFF088395)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                )
              : const LinearGradient(
                  colors: [Colors.white, Colors.white],
                ),
          borderRadius: BorderRadius.circular(_s(18)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: _s(16),
              fontWeight: FontWeight.w600,
              color: active ? Colors.white : _textDark,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTimeSelector() {
    final double wheelHeight = _ws(110);
    final double itemExtent = _ws(34);

    final List<String> hours = List.generate(24, (i) => _format2(i));
    final List<String> minutes = List.generate(60, (i) => _format2(i));

    return SizedBox(
      width: double.infinity,
      height: wheelHeight,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: Align(
              alignment: Alignment.center,
              child: Container(
                height: itemExtent + _ws(18),
                margin: EdgeInsets.symmetric(horizontal: _ws(32)),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF09637E), Color(0xFF088395)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius: BorderRadius.circular(_ws(26)),
                ),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: _ws(70),
                height: wheelHeight,
                child: ListWheelScrollView.useDelegate(
                  controller: _hourController!,
                  itemExtent: itemExtent,
                  physics: const FixedExtentScrollPhysics(),
                  onSelectedItemChanged: (value) {
                    setState(() =>
                        _time = TimeOfDay(hour: value, minute: _time.minute));
                  },
                  childDelegate: ListWheelChildLoopingListDelegate(
                    children: List.generate(hours.length, (index) {
                      final bool selected = index == _time.hour;
                      return Center(
                        child: Text(
                          hours[index],
                          style: TextStyle(
                            fontSize: selected ? _ws(22) : _ws(16),
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? Colors.white
                                : _textMuted.withValues(alpha: 0.85),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
              SizedBox(width: _ws(12)),
              Text(
                ':',
                style: TextStyle(
                  fontSize: _ws(22),
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              SizedBox(width: _ws(12)),
              SizedBox(
                width: _ws(70),
                height: wheelHeight,
                child: ListWheelScrollView.useDelegate(
                  controller: _minuteController!,
                  itemExtent: itemExtent,
                  physics: const FixedExtentScrollPhysics(),
                  onSelectedItemChanged: (value) {
                    setState(() =>
                        _time = TimeOfDay(hour: _time.hour, minute: value));
                  },
                  childDelegate: ListWheelChildLoopingListDelegate(
                    children: List.generate(minutes.length, (index) {
                      final bool selected = index == _time.minute;
                      return Center(
                        child: Text(
                          minutes[index],
                          style: TextStyle(
                            fontSize: selected ? _ws(22) : _ws(16),
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? Colors.white
                                : _textMuted.withValues(alpha: 0.85),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInputLabel(String text) {
    return Padding(
      padding: EdgeInsets.only(bottom: _s(6)),
      child: Text(
        text,
        style: TextStyle(
          fontSize: _s(12),
          fontWeight: FontWeight.w600,
          color: _textDark,
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(color: _textMuted),
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            EdgeInsets.symmetric(horizontal: _s(14), vertical: _s(12)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_s(14)),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildDropdown({
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      icon: Icon(Icons.keyboard_arrow_down_rounded, size: _s(22)),
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            EdgeInsets.symmetric(horizontal: _s(12), vertical: _s(12)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_s(14)),
          borderSide: BorderSide.none,
        ),
      ),
      items: items
          .map(
            (item) => DropdownMenuItem<String>(
              value: item,
              child: Text(item),
            ),
          )
          .toList(),
      onChanged: onChanged,
    );
  }

  Widget _buildConsumeOption(String label) {
    final bool selected = _consumeWhen == label;
    return Row(
      children: [
        Radio<String>(
          value: label,
          groupValue: _consumeWhen,
          activeColor: _primary,
          onChanged: (value) {
            if (value == null) return;
            setState(() => _consumeWhen = value);
          },
        ),
        Text(label, style: TextStyle(fontSize: _s(12), color: _textDark)),
      ],
    );
  }

  Widget _buildRadioOption(String label, int value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: _s(28),
          height: _s(28),
          child: Radio<int>(
            value: value,
            groupValue: _timesPerDay,
            activeColor: _primary,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
            onChanged: (next) {
              if (next == null) return;
              setState(() => _timesPerDay = next);
            },
          ),
        ),
        SizedBox(width: _s(4)),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: _s(12), color: _textDark),
          ),
        ),
      ],
    );
  }

  double _s(double value) => value * _uiScale;

  double _ws(double value) => value * _uiScale * _wheelScale;

  void _saveReminder() {
    final String name = _nameController.text.trim().isEmpty
        ? 'Medicine'
        : _nameController.text.trim();
    final String dose =
        _doseController.text.trim().isEmpty ? '1' : _doseController.text.trim();

    final int duration = int.tryParse(_durationController.text.trim()) ?? 1;
    final List<MedicineReminder> reminders = [];
    final DateTime startDate = widget.selectedDate;
    final DateTime endDate = _addDuration(startDate, duration, _durationUnit);

    DateTime date = startDate;
    while (date.isBefore(endDate) || _isSameDay(date, endDate)) {
      reminders.add(
        MedicineReminder(
          date: date,
          time: _formatTime(_time),
          name: name,
          dose: dose,
          doseUnit: _doseUnit,
          beforeMeal: _consumeWhen == 'Before Meal',
          afterMeal: _consumeWhen == 'After Meal',
          timesPerDay: _timesPerDay,
          doneAt: null,
        ),
      );
      date = _addScheduleStep(date, _schedule);
    }

    Navigator.of(context).pop(reminders);
  }

  String _formatTime(TimeOfDay time) {
    return '${_format2(time.hour)}:${_format2(time.minute)}';
  }

  String _format2(int value) {
    final int normalized =
        value < 0 ? value + (value.abs() ~/ 60 + 1) * 60 : value;
    final int mod = normalized % 60;
    return mod.toString().padLeft(2, '0');
  }

  void _ensureWheelControllers() {
    _hourController ??= FixedExtentScrollController(initialItem: _time.hour);
    _minuteController ??=
        FixedExtentScrollController(initialItem: _time.minute);
  }

  DateTime _addDuration(DateTime start, int value, String unit) {
    switch (unit) {
      case 'Week':
        return start.add(Duration(days: value * 7));
      case 'Month':
        return _addMonths(start, value);
      default:
        return start.add(Duration(days: value));
    }
  }

  DateTime _addScheduleStep(DateTime date, String schedule) {
    switch (schedule) {
      case 'Weekly':
        return date.add(const Duration(days: 7));
      case 'Monthly':
        return _addMonths(date, 1);
      default:
        return date.add(const Duration(days: 1));
    }
  }

  DateTime _addMonths(DateTime date, int months) {
    final int targetMonth = date.month - 1 + months;
    final int year = date.year + targetMonth ~/ 12;
    final int month = targetMonth % 12 + 1;
    final int day = date.day;
    final int lastDay = DateTime(year, month + 1, 0).day;
    final int clampedDay = day > lastDay ? lastDay : day;
    return DateTime(year, month, clampedDay);
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}
