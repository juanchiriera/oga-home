// Helpers puros para planes en cuotas (períodos YYYY-MM e ids de gasto).

String expensePeriodKey(int year, int month) {
  return '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}';
}

DateTime expensePeriodStart(String periodKey) {
  final parts = periodKey.split('-');
  final y = int.parse(parts[0]);
  final m = int.parse(parts[1]);
  return DateTime(y, m, 1);
}

/// Id determinista: `installment_{templateId}_{YYYY-MM}`.
String installmentExpenseId(String templateId, String periodKey) {
  return 'installment_${templateId}_$periodKey';
}

/// Lista de N períodos mensuales a partir de [startYear]/[startMonth] (1-based).
List<String> installmentPeriodKeys({
  required int startYear,
  required int startMonth,
  required int count,
}) {
  if (count < 1) {
    return const [];
  }
  final keys = <String>[];
  var y = startYear;
  var m = startMonth;
  for (var i = 0; i < count; i++) {
    keys.add(expensePeriodKey(y, m));
    m++;
    if (m > 12) {
      m = 1;
      y++;
    }
  }
  return keys;
}

/// Parsea `YYYY-MM`; null si el formato no es válido.
({int year, int month})? parsePeriodKey(String? raw) {
  if (raw == null) {
    return null;
  }
  final s = raw.trim();
  final m = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(s);
  if (m == null) {
    return null;
  }
  final year = int.parse(m.group(1)!);
  final month = int.parse(m.group(2)!);
  if (month < 1 || month > 12) {
    return null;
  }
  return (year: year, month: month);
}
