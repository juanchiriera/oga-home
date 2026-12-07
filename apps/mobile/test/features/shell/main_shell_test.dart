import 'package:flutter_test/flutter_test.dart';
import 'package:oga/features/shell/main_shell.dart';

void main() {
  group('MainShell.tabFromQuery', () {
    test('maps known tab aliases', () {
      expect(MainShell.tabFromQuery('stock'), 1);
      expect(MainShell.tabFromQuery('despensa'), 1);
      expect(MainShell.tabFromQuery('expenses'), 2);
      expect(MainShell.tabFromQuery('gastos'), 2);
      expect(MainShell.tabFromQuery('recipes'), 3);
      expect(MainShell.tabFromQuery('recetas'), 3);
      expect(MainShell.tabFromQuery('notes'), 4);
      expect(MainShell.tabFromQuery('notas'), 4);
      expect(MainShell.tabFromQuery('home'), 0);
      expect(MainShell.tabFromQuery(null), 0);
    });

    test('assistant query opens home tab', () {
      expect(MainShell.tabFromQuery('assistant'), 0);
      expect(MainShell.tabFromQuery('ia'), 0);
    });
  });

  group('MainShell.shouldOpenAssistantFromQuery', () {
    test('only assistant aliases open the sheet', () {
      expect(MainShell.shouldOpenAssistantFromQuery('assistant'), isTrue);
      expect(MainShell.shouldOpenAssistantFromQuery('ia'), isTrue);
      expect(MainShell.shouldOpenAssistantFromQuery('home'), isFalse);
      expect(MainShell.shouldOpenAssistantFromQuery('stock'), isFalse);
      expect(MainShell.shouldOpenAssistantFromQuery(null), isFalse);
    });
  });

  group('shell layout helpers', () {
    test('assistant FAB only on home when IA enabled', () {
      expect(
        shouldShowShellAssistantFab(iaEnabled: true, tabIndex: 0),
        isTrue,
      );
      expect(
        shouldShowShellAssistantFab(iaEnabled: true, tabIndex: 1),
        isFalse,
      );
      expect(
        shouldShowShellAssistantFab(iaEnabled: true, tabIndex: 2),
        isFalse,
      );
      expect(
        shouldShowShellAssistantFab(iaEnabled: false, tabIndex: 0),
        isFalse,
      );
    });

    test('navigation rail at expanded breakpoint', () {
      expect(shouldUseNavigationRail(839), isFalse);
      expect(shouldUseNavigationRail(840), isTrue);
      expect(shouldUseNavigationRail(1200), isTrue);
      expect(kMainShellExpandedBreakpoint, 840);
    });
  });
}
