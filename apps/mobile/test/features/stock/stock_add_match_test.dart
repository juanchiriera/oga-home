import 'package:oga/features/stock/stock_list_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const items = [
    StockItemCandidate(id: '1', name: 'Leche', level: StockLevel.hay),
    StockItemCandidate(id: '2', name: 'Leche condensada', level: StockLevel.low),
    StockItemCandidate(id: '3', name: 'Pan', level: StockLevel.out),
    StockItemCandidate(id: '4', name: 'Aceite', level: StockLevel.hay),
  ];

  group('StockListPage.matchStockItems', () {
    test('query vacío no sugiere', () {
      expect(StockListPage.matchStockItems('', items), isEmpty);
      expect(StockListPage.matchStockItems('   ', items), isEmpty);
    });

    test('filtra por contains case-insensitive', () {
      final matches = StockListPage.matchStockItems('lec', items);
      expect(matches.map((m) => m.id), ['1', '2']);
    });

    test('incluye ítems ya en No hay', () {
      final matches = StockListPage.matchStockItems('pan', items);
      expect(matches, hasLength(1));
      expect(matches.first.id, '3');
      expect(matches.first.level, StockLevel.out);
    });

    test('respeta el límite', () {
      final many = List.generate(
        12,
        (i) => StockItemCandidate(
          id: '$i',
          name: 'Item $i leche',
          level: StockLevel.hay,
        ),
      );
      final matches = StockListPage.matchStockItems('leche', many, limit: 5);
      expect(matches, hasLength(5));
    });

    test('sin coincidencias devuelve vacío', () {
      expect(StockListPage.matchStockItems('xyz', items), isEmpty);
    });
  });

  group('StockListPage.canCreateFromSearch', () {
    test('query vacío no ofrece crear', () {
      expect(StockListPage.canCreateFromSearch('', items), isFalse);
      expect(StockListPage.canCreateFromSearch('   ', items), isFalse);
    });

    test('ofrece crear solo sin coincidencias', () {
      expect(StockListPage.canCreateFromSearch('xyz', items), isTrue);
      expect(StockListPage.canCreateFromSearch('lec', items), isFalse);
      expect(StockListPage.canCreateFromSearch('Pan', items), isFalse);
    });
  });
}
