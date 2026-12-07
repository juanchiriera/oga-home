import 'package:oga/design_system/sanctuary_chrome.dart';
import 'package:oga/design_system/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<SanctuaryBottomDestination> sampleDestinations() {
    return const [
      SanctuaryBottomDestination(
        icon: Icons.home_outlined,
        selectedIcon: Icons.home,
        label: 'Inicio',
      ),
      SanctuaryBottomDestination(
        icon: Icons.receipt_long_outlined,
        selectedIcon: Icons.receipt_long,
        label: 'Gastos',
      ),
      SanctuaryBottomDestination(
        icon: Icons.person_outline,
        selectedIcon: Icons.person,
        label: 'Perfil',
      ),
    ];
  }

  testWidgets('uses minimum 48dp touch target for each destination', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: craftrLightTheme(),
        home: Scaffold(
          bottomNavigationBar: SanctuaryBottomNav(
            currentIndex: 0,
            onSelect: (_) {},
            destinations: sampleDestinations(),
          ),
        ),
      ),
    );

    final constrainedBoxes = tester.widgetList<ConstrainedBox>(
      find.byType(ConstrainedBox),
    );

    final touchTargets = constrainedBoxes
        .map((box) => box.constraints)
        .where((constraints) => constraints.minHeight >= 48)
        .toList(growable: false);

    expect(touchTargets.length, greaterThanOrEqualTo(3));
    for (final constraints in touchTargets.take(3)) {
      expect(constraints.minHeight, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('exposes button semantics and selected state', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: craftrLightTheme(),
        home: Scaffold(
          bottomNavigationBar: SanctuaryBottomNav(
            currentIndex: 1,
            onSelect: (_) {},
            destinations: sampleDestinations(),
          ),
        ),
      ),
    );

    final semanticsWidgets = tester.widgetList<Semantics>(
      find.byType(Semantics),
    );

    expect(
      semanticsWidgets.any(
        (widget) =>
            widget.properties.label == 'Gastos' &&
            widget.properties.button == true &&
            widget.properties.selected == true,
      ),
      isTrue,
    );
    expect(
      semanticsWidgets.any(
        (widget) =>
            widget.properties.label == 'Inicio' &&
            widget.properties.button == true &&
            widget.properties.selected != true,
      ),
      isTrue,
    );
  });

  testWidgets('fab inset stays compact when assistant FAB is hidden', (
    tester,
  ) async {
    late double inset;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            padding: EdgeInsets.only(bottom: 12),
            viewInsets: EdgeInsets.zero,
          ),
          child: Builder(
            builder: (context) {
              inset = sanctuaryFabBottomInset(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(inset, kSanctuaryFabCompactBottomOffset + 12);
  });

  testWidgets('fab inset clears shell assistant FAB when requested', (
    tester,
  ) async {
    late double inset;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            padding: EdgeInsets.only(bottom: 12),
            viewInsets: EdgeInsets.zero,
          ),
          child: Builder(
            builder: (context) {
              inset = sanctuaryFabBottomInset(
                context,
                clearShellAssistantFab: true,
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(inset, kSanctuaryFabBottomOffset + 12);
  });

  testWidgets('fab inset rises above keyboard when it is open', (tester) async {
    late double inset;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            padding: EdgeInsets.only(bottom: 12),
            viewInsets: EdgeInsets.only(bottom: 240),
          ),
          child: Builder(
            builder: (context) {
              inset = sanctuaryFabBottomInset(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(inset, kSanctuaryFabCompactBottomOffset + 240);
  });

  testWidgets('SanctuaryCreateFab follows SanctuaryFabLayout inset', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: craftrLightTheme(),
        home: MediaQuery(
          data: const MediaQueryData(size: Size(390, 844)),
          child: SanctuaryFabLayout(
            clearShellAssistantFab: false,
            child: Scaffold(
              floatingActionButton: SanctuaryCreateFab(
                heroTag: 'test_create',
                label: 'Agregar',
                onPressed: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SanctuaryCreateFab), findsOneWidget);
    expect(find.text('Agregar'), findsOneWidget);
    expect(
      tester
          .widgetList<Padding>(find.byType(Padding))
          .any(
            (padding) => padding.padding == const EdgeInsets.only(bottom: 16),
          ),
      isTrue,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: craftrLightTheme(),
        home: MediaQuery(
          data: const MediaQueryData(size: Size(390, 844)),
          child: SanctuaryFabLayout(
            clearShellAssistantFab: true,
            child: Scaffold(
              floatingActionButton: SanctuaryCreateFab(
                heroTag: 'test_create_stacked',
                label: 'Agregar',
                onPressed: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester
          .widgetList<Padding>(find.byType(Padding))
          .any(
            (padding) => padding.padding == const EdgeInsets.only(bottom: 72),
          ),
      isTrue,
    );
  });

  testWidgets('SanctuaryCreateFab replays entrance when becoming active', (
    tester,
  ) async {
    final isActive = ValueNotifier<bool>(false);

    await tester.pumpWidget(
      MaterialApp(
        theme: craftrLightTheme(),
        home: MediaQuery(
          data: const MediaQueryData(size: Size(390, 844)),
          child: ValueListenableBuilder<bool>(
            valueListenable: isActive,
            builder: (context, active, _) {
              return Scaffold(
                floatingActionButton: SanctuaryCreateFab(
                  heroTag: 'test_entrance',
                  label: 'Agregar',
                  isActive: active,
                  onPressed: () {},
                ),
              );
            },
          ),
        ),
      ),
    );

    final fadeFinder = find.descendant(
      of: find.byType(SanctuaryCreateFab),
      matching: find.byType(FadeTransition),
    );
    expect(tester.widget<FadeTransition>(fadeFinder).opacity.value, 0);

    isActive.value = true;
    await tester.pump();
    await tester.pump(kSanctuaryFabEntranceDuration);
    await tester.pumpAndSettle();

    expect(tester.widget<FadeTransition>(fadeFinder).opacity.value, 1);
  });

  testWidgets('screen padding is 16dp compact and 24dp medium+', (
    tester,
  ) async {
    late EdgeInsets compact;
    late EdgeInsets medium;
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            MediaQuery(
              data: const MediaQueryData(size: Size(390, 844)),
              child: Builder(
                builder: (context) {
                  compact = kSanctuaryScreenPadding(context);
                  return const SizedBox.shrink();
                },
              ),
            ),
            MediaQuery(
              data: const MediaQueryData(size: Size(800, 1024)),
              child: Builder(
                builder: (context) {
                  medium = kSanctuaryScreenPadding(context);
                  return const SizedBox.shrink();
                },
              ),
            ),
          ],
        ),
      ),
    );

    expect(compact.horizontal, 32);
    expect(medium.horizontal, 48);
  });

  testWidgets('sanctuaryAppBar shows brand logo and page title', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: craftrLightTheme(),
        home: Builder(
          builder: (context) {
            return Scaffold(
              appBar: sanctuaryAppBar(context, title: 'Despensa y stock'),
              body: const SizedBox.shrink(),
            );
          },
        ),
      ),
    );

    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.toolbarHeight, kSanctuaryAppBarToolbarHeight);
    expect(kSanctuaryAppBarToolbarHeight, 92);
    expect(find.byType(AppBrandLogo), findsOneWidget);
    expect(find.text('Despensa y stock'), findsOneWidget);
  });
}
