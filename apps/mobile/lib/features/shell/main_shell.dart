import 'package:oga/core/flavor.dart';
import 'package:oga/core/entitlements_scope.dart';
import 'package:oga/design_system/design_system.dart';
import 'package:oga/features/expenses/expenses_page.dart';
import 'package:oga/features/assistant/family_assistant_page.dart';
import 'package:oga/features/home/home_dashboard_page.dart';
import 'package:oga/features/notes/shared_notes_page.dart';
import 'package:oga/features/recipes/recipes_page.dart';
import 'package:oga/features/stock/stock_list_page.dart';
import 'package:oga/l10n/app_localizations.dart';
import 'package:oga/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// M3 expanded window width — navigation rail instead of bar.
@visibleForTesting
const double kMainShellExpandedBreakpoint = 840;

/// Whether the shell should show the assistant FAB (Home tab only).
@visibleForTesting
bool shouldShowShellAssistantFab({
  required bool iaEnabled,
  required int tabIndex,
}) =>
    iaEnabled && tabIndex == 0;

/// Whether layout width uses a navigation rail (never with a nav bar).
@visibleForTesting
bool shouldUseNavigationRail(double width) =>
    width >= kMainShellExpandedBreakpoint;

/// Navegación principal M3: barra o rail + asistente solo como FAB en Inicio.
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    this.initialTab = 0,
    this.openAssistantOnLaunch = false,
  });

  final int initialTab;
  final bool openAssistantOnLaunch;

  static int tabFromQuery(String? tab) {
    switch (tab?.toLowerCase()) {
      case 'despensa':
      case 'stock':
        return 1;
      case 'gastos':
      case 'expenses':
        return 2;
      case 'recetas':
      case 'recipes':
        return 3;
      case 'notas':
      case 'notes':
        return 4;
      case 'ia':
      case 'assistant':
        return 0;
      case 'inicio':
      case 'home':
      default:
        return 0;
    }
  }

  /// `?tab=assistant` o `?tab=ia` abre el asistente en un panel (junto con [openAssistantOnLaunch]).
  static bool shouldOpenAssistantFromQuery(String? tab) {
    final t = tab?.toLowerCase();
    return t == 'assistant' || t == 'ia';
  }

  @override
  State<MainShell> createState() => _MainShellState();
}

class MainShellController extends InheritedWidget {
  const MainShellController({
    super.key,
    required this.selectTab,
    required this.openAssistant,
    required super.child,
  });

  final void Function(int index) selectTab;

  /// Opens the assistant sheet. Null when the entitlement is off.
  final VoidCallback? openAssistant;

  static MainShellController? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<MainShellController>();
  }

  @override
  bool updateShouldNotify(MainShellController oldWidget) =>
      openAssistant != oldWidget.openAssistant;
}

/// Formerly an app-bar assistant control on non-home tabs.
///
/// Assistant entry is Home-FAB only; this widget stays as a no-op so older
/// call sites compile until they are cleaned up.
class ShellAssistantAppBarButton extends StatelessWidget {
  const ShellAssistantAppBarButton({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _MainShellState extends State<MainShell> {
  late int _index;
  final List<int> _tabHistory = <int>[];
  final Map<int, ScrollPosition> _tabScrollPositions = <int, ScrollPosition>{};

  @override
  void initState() {
    super.initState();
    _index = widget.initialTab;
    if (widget.openAssistantOnLaunch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        final ent = MainShellEntitlementsScope.of(context);
        if (ent.allOn || ent.iaAssistantEnabled) {
          _openAssistantPanel(context);
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant MainShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      _index = widget.initialTab;
    }
  }

  void _openAssistantPanel(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: scheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return SizedBox(
          height: h * 0.92,
          child: FamilyAssistantPage(
            onClose: () => Navigator.of(sheetContext).pop(),
          ),
        );
      },
    );
  }

  void _selectTab(int nextIndex) {
    if (nextIndex == _index) {
      _scrollTabToTop(nextIndex);
      return;
    }
    setState(() {
      _tabHistory.add(_index);
      _index = nextIndex;
    });
  }

  void _scrollTabToTop(int tabIndex) {
    final position = _tabScrollPositions[tabIndex];
    if (position == null || !position.hasPixels || position.pixels <= 0) {
      return;
    }
    position.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _captureTabScroll(int tabIndex, Widget child) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.depth == 0 &&
            notification.metrics is ScrollPosition) {
          _tabScrollPositions[tabIndex] =
              notification.metrics as ScrollPosition;
        }
        return false;
      },
      child: child,
    );
  }

  List<NavigationDestination> _barDestinations(AppLocalizations l10n) {
    return [
      NavigationDestination(
        icon: const Icon(Icons.home_outlined),
        selectedIcon: const Icon(Icons.home),
        label: l10n.navHome,
      ),
      NavigationDestination(
        icon: const Icon(Icons.inventory_2_outlined),
        selectedIcon: const Icon(Icons.inventory_2),
        label: l10n.navStock,
      ),
      NavigationDestination(
        icon: const Icon(Icons.payments_outlined),
        selectedIcon: const Icon(Icons.payments),
        label: l10n.navExpenses,
      ),
      NavigationDestination(
        icon: const Icon(Icons.restaurant_menu_outlined),
        selectedIcon: const Icon(Icons.restaurant_menu),
        label: l10n.navRecipes,
      ),
      NavigationDestination(
        icon: const Icon(Icons.note_alt_outlined),
        selectedIcon: const Icon(Icons.note_alt),
        label: l10n.navNotes,
      ),
    ];
  }

  List<NavigationRailDestination> _railDestinations(AppLocalizations l10n) {
    return [
      NavigationRailDestination(
        icon: const Icon(Icons.home_outlined),
        selectedIcon: const Icon(Icons.home),
        label: Text(l10n.navHome),
      ),
      NavigationRailDestination(
        icon: const Icon(Icons.inventory_2_outlined),
        selectedIcon: const Icon(Icons.inventory_2),
        label: Text(l10n.navStock),
      ),
      NavigationRailDestination(
        icon: const Icon(Icons.payments_outlined),
        selectedIcon: const Icon(Icons.payments),
        label: Text(l10n.navExpenses),
      ),
      NavigationRailDestination(
        icon: const Icon(Icons.restaurant_menu_outlined),
        selectedIcon: const Icon(Icons.restaurant_menu),
        label: Text(l10n.navRecipes),
      ),
      NavigationRailDestination(
        icon: const Icon(Icons.note_alt_outlined),
        selectedIcon: const Icon(Icons.note_alt),
        label: Text(l10n.navNotes),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final entitlements = MainShellEntitlementsScope.of(context);
    final iaEnabled = entitlements.allOn || entitlements.iaAssistantEnabled;
    final flavor = AppFlavor.fromEnvironment();
    final selectedIndex = _index < 0 || _index >= 5 ? 0 : _index;
    final width = MediaQuery.sizeOf(context).width;
    final useRail = shouldUseNavigationRail(width);
    final showAssistantFab = shouldShowShellAssistantFab(
      iaEnabled: iaEnabled,
      tabIndex: selectedIndex,
    );
    final scheme = Theme.of(context).colorScheme;
    final emphasized = context.emphasizedTextTheme;
    final pages = <Widget>[
      _captureTabScroll(0, HomeDashboardPage(flavor: flavor)),
      _captureTabScroll(1, StockListPage(isActive: selectedIndex == 1)),
      _captureTabScroll(2, ExpensesPage(isActive: selectedIndex == 2)),
      _captureTabScroll(3, RecipesPage(isActive: selectedIndex == 3)),
      _captureTabScroll(4, SharedNotesPage(isActive: selectedIndex == 4)),
    ];

    final stack = IndexedStack(index: selectedIndex, children: pages);

    return MainShellController(
      selectTab: _selectTab,
      openAssistant: iaEnabled ? () => _openAssistantPanel(context) : null,
      child: SanctuaryFabLayout(
        // Create FABs only need the tall inset while the shell assistant FAB
        // is actually on screen; without subscription they keep the low slot.
        clearShellAssistantFab: showAssistantFab,
        child: PopScope(
          canPop: _tabHistory.isEmpty,
          onPopInvokedWithResult: (bool didPop, Object? result) {
            if (didPop) {
              return;
            }
            if (_tabHistory.isEmpty) {
              return;
            }
            setState(() {
              _index = _tabHistory.removeLast();
            });
          },
          child: Scaffold(
            body: useRail
                ? Row(
                    children: [
                      NavigationRail(
                        selectedIndex: selectedIndex,
                        onDestinationSelected: _selectTab,
                        labelType: NavigationRailLabelType.all,
                        minWidth: 96,
                        backgroundColor: scheme.surfaceContainer,
                        indicatorColor: scheme.secondaryContainer,
                        selectedIconTheme: IconThemeData(
                          color: scheme.onSecondaryContainer,
                        ),
                        unselectedIconTheme: IconThemeData(
                          color: scheme.onSurfaceVariant,
                        ),
                        selectedLabelTextStyle: emphasized.labelLarge?.copyWith(
                          color: scheme.secondary,
                          fontWeight: FontWeight.w700,
                        ),
                        unselectedLabelTextStyle: Theme.of(context)
                            .textTheme
                            .labelLarge
                            ?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                        destinations: _railDestinations(l10n),
                      ),
                      const VerticalDivider(width: 1, thickness: 1),
                      Expanded(child: stack),
                    ],
                  )
                : stack,
            floatingActionButton: showAssistantFab
                ? FloatingActionButton(
                    // Unique tag: IndexedStack keeps other tab FABs in the tree.
                    heroTag: 'shell_assistant_fab',
                    onPressed: () => _openAssistantPanel(context),
                    tooltip: l10n.assistantTooltip,
                    backgroundColor: scheme.tertiaryContainer,
                    foregroundColor: scheme.onTertiaryContainer,
                    child: const Icon(Icons.auto_awesome),
                  )
                : null,
            bottomNavigationBar: useRail
                ? null
                : NavigationBar(
                    selectedIndex: selectedIndex,
                    onDestinationSelected: _selectTab,
                    destinations: _barDestinations(l10n),
                  ),
          ),
        ),
      ),
    );
  }
}
