import 'package:flutter/material.dart';

import '../models/medicine_reminder.dart';

const Color reminderCalendarDoneColor = Color(0xFF088395);
const Color reminderCalendarPendingColor = Color(0xFF6C7E84);

Color reminderCalendarDotColor(MedicineReminder reminder) {
  return reminder.isDone
      ? reminderCalendarDoneColor
      : reminderCalendarPendingColor.withValues(alpha: 0.7);
}