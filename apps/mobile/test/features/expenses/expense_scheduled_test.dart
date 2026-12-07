import 'package:oga/features/expenses/expense_scheduled.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('scheduledExpenseId', () {
    test('usa template y período', () {
      expect(
        scheduledExpenseId('abc', '2026-04'),
        'scheduled_abc_2026-04',
      );
    });
  });

  group('clampDayOfMonth', () {
    test('respeta días válidos y acota febrero', () {
      expect(clampDayOfMonth(2026, 1, 15), 15);
      expect(clampDayOfMonth(2026, 2, 28), 28);
      expect(clampDayOfMonth(2026, 2, 31), 28);
      expect(clampDayOfMonth(2026, 4, 31), 30);
    });
  });

  group('isScheduledDueDateReached', () {
    test('false antes del día; true el día y después', () {
      expect(
        isScheduledDueDateReached(
          now: DateTime(2026, 3, 9),
          periodKey: '2026-03',
          dayOfMonth: 10,
        ),
        isFalse,
      );
      expect(
        isScheduledDueDateReached(
          now: DateTime(2026, 3, 10),
          periodKey: '2026-03',
          dayOfMonth: 10,
        ),
        isTrue,
      );
      expect(
        isScheduledDueDateReached(
          now: DateTime(2026, 3, 20),
          periodKey: '2026-03',
          dayOfMonth: 10,
        ),
        isTrue,
      );
    });
  });

  group('shouldRemindScheduledAmount', () {
    final base = <String, dynamic>{
      'active': true,
      'type': 'fixed_monthly',
      'amountPending': true,
      'dayOfMonth': 5,
      'amount': 0,
    };

    test('recuerda cuando venció y no hay gasto', () {
      expect(
        shouldRemindScheduledAmount(
          now: DateTime(2026, 4, 5),
          template: base,
          periodKey: '2026-04',
          hasExpenseForPeriod: false,
        ),
        isTrue,
      );
    });

    test('no recuerda si ya hay gasto o monto conocido', () {
      expect(
        shouldRemindScheduledAmount(
          now: DateTime(2026, 4, 5),
          template: base,
          periodKey: '2026-04',
          hasExpenseForPeriod: true,
        ),
        isFalse,
      );
      expect(
        shouldRemindScheduledAmount(
          now: DateTime(2026, 4, 5),
          template: {...base, 'amountPending': false},
          periodKey: '2026-04',
          hasExpenseForPeriod: false,
        ),
        isFalse,
      );
    });

    test('respeta startPeriodKey', () {
      expect(
        shouldRemindScheduledAmount(
          now: DateTime(2026, 3, 10),
          template: {...base, 'startPeriodKey': '2026-04'},
          periodKey: '2026-03',
          hasExpenseForPeriod: false,
        ),
        isFalse,
      );
    });
  });

  group('canMaterializeScheduledExpense', () {
    test('solo con monto conocido y día fijo', () {
      expect(
        canMaterializeScheduledExpense({
          'active': true,
          'type': 'fixed_monthly',
          'amountPending': false,
          'amount': 1200,
          'dayOfMonth': 12,
        }),
        isTrue,
      );
      expect(
        canMaterializeScheduledExpense({
          'active': true,
          'type': 'fixed_monthly',
          'amountPending': true,
          'amount': 0,
          'dayOfMonth': 12,
        }),
        isFalse,
      );
    });
  });
}
