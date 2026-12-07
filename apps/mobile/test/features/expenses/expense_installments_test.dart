import 'package:oga/features/expenses/expense_installments.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('expensePeriodKey', () {
    test('formatea YYYY-MM con cero a la izquierda', () {
      expect(expensePeriodKey(2026, 3), '2026-03');
      expect(expensePeriodKey(2026, 12), '2026-12');
    });
  });

  group('installmentPeriodKeys', () {
    test('arma N períodos desde el mes de inicio', () {
      expect(
        installmentPeriodKeys(startYear: 2026, startMonth: 11, count: 3),
        ['2026-11', '2026-12', '2027-01'],
      );
    });

    test('devuelve lista vacía si count < 1', () {
      expect(
        installmentPeriodKeys(startYear: 2026, startMonth: 1, count: 0),
        isEmpty,
      );
    });
  });

  group('installmentExpenseId', () {
    test('usa template y período', () {
      expect(
        installmentExpenseId('abc', '2026-04'),
        'installment_abc_2026-04',
      );
    });
  });

  group('parsePeriodKey', () {
    test('parsea válido y rechaza inválido', () {
      expect(parsePeriodKey('2026-04'), (year: 2026, month: 4));
      expect(parsePeriodKey('2026-4'), isNull);
      expect(parsePeriodKey(null), isNull);
    });
  });

  group('expensePeriodStart', () {
    test('día 1 del mes', () {
      expect(expensePeriodStart('2026-07'), DateTime(2026, 7, 1));
    });
  });
}
