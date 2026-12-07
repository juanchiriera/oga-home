import 'package:oga/features/expenses/expense_installments.dart';

/// Id determinista: `scheduled_{templateId}_{YYYY-MM}`.
String scheduledExpenseId(String templateId, String periodKey) {
  return 'scheduled_${templateId}_$periodKey';
}

/// Día del mes clampado al último día válido (p. ej. 28 en feb).
int clampDayOfMonth(int year, int month, int dayOfMonth) {
  final last = DateTime(year, month + 1, 0).day;
  if (dayOfMonth < 1) {
    return 1;
  }
  if (dayOfMonth > last) {
    return last;
  }
  return dayOfMonth;
}

/// Fecha civil del cargo programado en [year]/[month].
DateTime scheduledOccurredAt(int year, int month, int dayOfMonth) {
  final day = clampDayOfMonth(year, month, dayOfMonth);
  return DateTime(year, month, day);
}

/// True si ya llegó el día del cargo en el período [periodKey] respecto de [now].
bool isScheduledDueDateReached({
  required DateTime now,
  required String periodKey,
  required int dayOfMonth,
}) {
  final parsed = parsePeriodKey(periodKey);
  if (parsed == null) {
    return false;
  }
  final due = scheduledOccurredAt(parsed.year, parsed.month, dayOfMonth);
  final today = DateTime(now.year, now.month, now.day);
  final dueDay = DateTime(due.year, due.month, due.day);
  return !today.isBefore(dueDay);
}

/// Recordatorio para cargar monto: plantilla activa, `amountPending`, día cumplido
/// y aún no hay gasto del período.
bool shouldRemindScheduledAmount({
  required DateTime now,
  required Map<String, dynamic> template,
  required String periodKey,
  required bool hasExpenseForPeriod,
}) {
  if (hasExpenseForPeriod) {
    return false;
  }
  if ((template['active'] as bool?) != true) {
    return false;
  }
  if ((template['type'] as String?) != 'fixed_monthly') {
    return false;
  }
  if ((template['amountPending'] as bool?) != true) {
    return false;
  }
  final dayRaw = template['dayOfMonth'];
  final dayOfMonth = dayRaw is int
      ? dayRaw
      : (dayRaw is num ? dayRaw.toInt() : null);
  if (dayOfMonth == null || dayOfMonth < 1 || dayOfMonth > 28) {
    return false;
  }
  final startPeriodKey = template['startPeriodKey'] as String?;
  if (startPeriodKey != null &&
      startPeriodKey.isNotEmpty &&
      periodKey.compareTo(startPeriodKey) < 0) {
    return false;
  }
  return isScheduledDueDateReached(
    now: now,
    periodKey: periodKey,
    dayOfMonth: dayOfMonth,
  );
}

/// True si el job/cliente puede materializar el gasto (monto conocido).
bool canMaterializeScheduledExpense(Map<String, dynamic> template) {
  if ((template['active'] as bool?) != true) {
    return false;
  }
  if ((template['type'] as String?) != 'fixed_monthly') {
    return false;
  }
  if ((template['amountPending'] as bool?) == true) {
    return false;
  }
  final amount = (template['amount'] as num?)?.toDouble();
  if (amount == null || amount <= 0) {
    return false;
  }
  final dayRaw = template['dayOfMonth'];
  final dayOfMonth = dayRaw is int
      ? dayRaw
      : (dayRaw is num ? dayRaw.toInt() : null);
  return dayOfMonth != null && dayOfMonth >= 1 && dayOfMonth <= 28;
}

String scheduledPlanTitle(Map<String, dynamic> template) {
  final merchant = (template['merchant'] as String?)?.trim();
  if (merchant != null && merchant.isNotEmpty) {
    return merchant;
  }
  final note = (template['note'] as String?)?.trim();
  if (note != null && note.isNotEmpty) {
    return note;
  }
  return 'Gasto programado';
}
