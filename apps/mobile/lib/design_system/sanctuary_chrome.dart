import 'dart:async';
import 'dart:math' as math;

import 'package:oga/design_system/motion.dart';
import 'package:oga/design_system/shape.dart';
import 'package:oga/design_system/theme.dart';
import 'package:flutter/material.dart';

/// Logo de marca (`assets/branding/app_logo.png`), alineado con la paleta del design system.
class AppBrandLogo extends StatelessWidget {
  const AppBrandLogo({super.key, this.height = 32});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/branding/app_logo.png',
      height: height,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.high,
      semanticLabel: 'Oga',
    );
  }
}

/// Horizontal screen padding: 16 dp compact (&lt;600), 24 dp medium+.
EdgeInsets kSanctuaryScreenPadding(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  final horizontal = width < 600 ? 16.0 : 24.0;
  return EdgeInsets.symmetric(horizontal: horizontal);
}

/// Debe coincidir con [sanctuaryAppBar] `toolbarHeight` (logo + page title).
const double kSanctuaryAppBarToolbarHeight = 92;

/// Brand mark height inside [sanctuaryAppBar].
const double kSanctuaryAppBarLogoHeight = 52;

/// Extra scroll padding so content clears the shell bottom nav + safe area.
double sanctuaryScrollBottomPadding(BuildContext context) =>
    108 + MediaQuery.paddingOf(context).bottom;

/// Extra FAB lift when the shell assistant FAB is also visible (stacked FABs).
///
/// Child tab scaffolds already sit above the shell [NavigationBar], so this
/// offset is only needed to clear a peer FAB — not the nav bar itself.
const double kSanctuaryFabBottomOffset = 72;

/// Default FAB lift above the shell chrome when no assistant FAB is stacked.
const double kSanctuaryFabCompactBottomOffset = 16;

/// Compact FAB lift when using a navigation rail (no bottom bar).
const double kSanctuaryFabRailBottomOffset = 16;

/// Bottom inset for FABs that keeps them above shell chrome / keyboard.
///
/// Pass [clearShellAssistantFab] when the shell is also showing its assistant
/// FAB so create FABs stack above it. Without a subscription (or when the
/// assistant FAB is hidden), omit that flag so the create FAB sits in the
/// lower slot instead of leaving a fixed empty gap.
double sanctuaryFabBottomInset(
  BuildContext context, {
  bool clearShellAssistantFab = false,
}) {
  final mediaQuery = MediaQuery.of(context);
  final double aboveChrome;
  if (mediaQuery.size.width >= 840) {
    aboveChrome = kSanctuaryFabRailBottomOffset;
  } else if (clearShellAssistantFab) {
    aboveChrome = kSanctuaryFabBottomOffset;
  } else {
    aboveChrome = kSanctuaryFabCompactBottomOffset;
  }
  return aboveChrome +
      math.max(mediaQuery.padding.bottom, mediaQuery.viewInsets.bottom);
}

/// Brand app bar: logo + page [title] (or tagline when title is the default).
///
/// Opaque `surfaceContainer` from [AppBarTheme] — no glass/blur.
PreferredSizeWidget sanctuaryAppBar(
  BuildContext context, {
  String title = 'Oga',
  Widget? leading,
  List<Widget>? actions,
  bool centerTitle = true,
}) {
  final scheme = Theme.of(context).colorScheme;
  final theme = Theme.of(context);
  final isBrandDefault = title.trim().isEmpty || title == 'Oga';
  final subtitle = isBrandDefault ? 'the housekeeper' : title;
  return AppBar(
    toolbarHeight: kSanctuaryAppBarToolbarHeight,
    leading: leading,
    automaticallyImplyLeading: leading == null,
    title: Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const AppBrandLogo(height: kSanctuaryAppBarLogoHeight),
        const SizedBox(height: 2),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          // Page titles use emphasized label; brand tagline stays italic baseline.
          style:
              (isBrandDefault
                      ? theme.textTheme.labelMedium
                      : context.emphasizedTextTheme.labelMedium)
                  ?.copyWith(
                    color: scheme.primary,
                    fontStyle: isBrandDefault
                        ? FontStyle.italic
                        : FontStyle.normal,
                    height: 1.1,
                  ),
        ),
      ],
    ),
    centerTitle: centerTitle,
    actions: actions,
  );
}

/// Publishes whether create FABs must clear a shell assistant FAB.
///
/// Provided by [MainShell]; [SanctuaryCreateFab] reads it so tab pages do not
/// hard-code subscription / entitlement layout.
class SanctuaryFabLayout extends InheritedWidget {
  const SanctuaryFabLayout({
    super.key,
    required this.clearShellAssistantFab,
    required super.child,
  });

  final bool clearShellAssistantFab;

  static bool clearShellAssistantFabOf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<SanctuaryFabLayout>()
            ?.clearShellAssistantFab ??
        false;
  }

  @override
  bool updateShouldNotify(SanctuaryFabLayout oldWidget) =>
      clearShellAssistantFab != oldWidget.clearShellAssistantFab;
}

/// Duration for create-FAB entrance (Expressive fast spatial web fallback).
@visibleForTesting
const Duration kSanctuaryFabEntranceDuration = M3Motion.fastSpatialDuration;

/// Shared create FAB for shell tabs (stock / expenses / recipes / notes).
///
/// Extended M3 FAB: `primaryContainer` / `onPrimaryContainer`, CornerLarge
/// (16), emphasized title medium.
/// Uses the same scale + fade entrance as the shell assistant FAB when the
/// hosting tab becomes active. Bottom inset grows only while the shell
/// assistant FAB is visible so accounts without that entitlement keep the
/// create FAB in the lower slot.
class SanctuaryCreateFab extends StatefulWidget {
  const SanctuaryCreateFab({
    super.key,
    required this.heroTag,
    required this.label,
    required this.onPressed,
    this.icon = Icons.add_rounded,
    this.clearShellAssistantFab,
    this.isActive = true,
  });

  /// Unique tag — required because [IndexedStack] keeps sibling FABs mounted.
  final Object heroTag;
  final String label;
  final VoidCallback onPressed;
  final IconData icon;

  /// Override for tests; defaults to [SanctuaryFabLayout.clearShellAssistantFabOf].
  final bool? clearShellAssistantFab;

  /// When false (inactive IndexedStack tab), the FAB stays collapsed; becoming
  /// true replays the Material-style entrance animation.
  final bool isActive;

  @override
  State<SanctuaryCreateFab> createState() => _SanctuaryCreateFabState();
}

class _SanctuaryCreateFabState extends State<SanctuaryCreateFab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: kSanctuaryFabEntranceDuration,
      value: widget.isActive ? 1 : 0,
    );
    // Spatial spring for scale; effects spring for opacity (no overshoot).
    _scale = CurvedAnimation(parent: _controller, curve: M3Motion.fastSpatial);
    _opacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 150 / 350, curve: M3Motion.fastEffects),
    );
  }

  @override
  void didUpdateWidget(covariant SanctuaryCreateFab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive == oldWidget.isActive) {
      return;
    }
    if (widget.isActive) {
      _controller.forward(from: 0);
    } else {
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Extended FAB default pair: primary container / on primary container.
    final onFab = scheme.onPrimaryContainer;
    final clearAssistant =
        widget.clearShellAssistantFab ??
        SanctuaryFabLayout.clearShellAssistantFabOf(context);
    return FadeTransition(
      opacity: _opacity,
      child: ScaleTransition(
        scale: _scale,
        alignment: Alignment.center,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: sanctuaryFabBottomInset(
              context,
              clearShellAssistantFab: clearAssistant,
            ),
          ),
          child: FloatingActionButton.extended(
            heroTag: widget.heroTag,
            onPressed: widget.onPressed,
            backgroundColor: scheme.primaryContainer,
            foregroundColor: onFab,
            icon: Icon(widget.icon, color: onFab),
            label: Text(
              widget.label,
              // Small extended FAB label is emphasized title medium.
              style: context.emphasizedTextTheme.titleMedium?.copyWith(
                color: onFab,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opaque bottom destination strip (tests / legacy). Prefer shell [NavigationBar].
///
/// No backdrop blur — M3 uses solid `surfaceContainer`.
class SanctuaryBottomNav extends StatelessWidget {
  const SanctuaryBottomNav({
    super.key,
    required this.currentIndex,
    required this.onSelect,
    required this.destinations,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;
  final List<SanctuaryBottomDestination> destinations;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Material(
      color: scheme.surfaceContainer,
      elevation: 3,
      shadowColor: scheme.shadow.withValues(alpha: 0.18),
      child: Padding(
        padding: EdgeInsets.fromLTRB(8, 8, 8, 8 + bottomInset),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(destinations.length, (i) {
            final d = destinations[i];
            final selected = i == currentIndex;
            return Expanded(
              child: Semantics(
                button: true,
                selected: selected,
                label: d.label,
                onTapHint: 'Abrir ${d.label}',
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: kMinInteractiveDimension,
                  ),
                  child: InkWell(
                    borderRadius: M3Shape.all(M3Shape.large),
                    onTap: () => onSelect(i),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: M3Motion.fastEffectsDuration,
                          curve: M3Motion.fastEffects,
                          width: 56,
                          height: 32,
                          decoration: ShapeDecoration(
                            color: selected
                                ? scheme.secondaryContainer
                                : Colors.transparent,
                            // Active indicator is CornerFull (pill), 56×32.
                            shape: const StadiumBorder(),
                          ),
                          child: Icon(
                            selected ? d.selectedIcon : d.icon,
                            size: 24,
                            color: selected
                                ? scheme.onSecondaryContainer
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          d.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              (selected
                                      ? context.emphasizedTextTheme.labelMedium
                                      : Theme.of(context).textTheme.labelMedium)
                                  ?.copyWith(
                                    color: selected
                                        ? scheme.secondary
                                        : scheme.onSurfaceVariant,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

/// Full-screen form or confirmation. Replaces an [AlertDialog] when the
/// content needs the whole page to stay readable.
class SanctuaryFormPage extends StatelessWidget {
  const SanctuaryFormPage({
    super.key,
    this.title,
    required this.content,
    this.actions = const <Widget>[],
    this.canPop = true,
    this.centerContent = false,
  });

  final Widget? title;
  final Widget content;
  final List<Widget> actions;
  final bool canPop;

  /// Centers short status content (for example an import in progress).
  final bool centerContent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width < 600 ? 16.0 : 24.0;
    final padding = EdgeInsets.fromLTRB(horizontal, 16, horizontal, 24);
    final Widget body = centerContent
        ? Center(
            child: Padding(padding: padding, child: content),
          )
        : content is ScrollView
        ? Padding(padding: padding, child: content)
        : ListView(padding: padding, children: [content]);

    return PopScope(
      canPop: canPop,
      child: Scaffold(
        appBar: AppBar(
          // Small app bar (64dp). The brand bar is 92dp and hides the title
          // under the logo, which fights reading a form.
          toolbarHeight: 64,
          automaticallyImplyLeading: canPop,
          title: title,
        ),
        body: SafeArea(top: false, child: body),
        bottomNavigationBar: actions.isEmpty
            ? null
            : Material(
                color: scheme.surfaceContainer,
                elevation: 3,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontal,
                      12,
                      horizontal,
                      12,
                    ),
                    child: OverflowBar(
                      alignment: MainAxisAlignment.end,
                      spacing: 8,
                      overflowAlignment: OverflowBarAlignment.end,
                      children: actions,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

/// Pushes [builder] on the root navigator, the same stack the old dialogs used.
/// Import progress is closed with that navigator, so forms have to live there too.
///
/// The returned future completes after the route has left the tree, so callers
/// can dispose focus nodes without touching a page that is still exiting.
Future<T?> pushSanctuaryForm<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = MaterialPageRoute<T>(builder: builder);
  final result = await navigator.push<T>(route);
  final animation = route.animation;
  if (animation != null && animation.status != AnimationStatus.dismissed) {
    final done = Completer<void>();
    void onStatus(AnimationStatus status) {
      if (status == AnimationStatus.dismissed && !done.isCompleted) {
        animation.removeStatusListener(onStatus);
        done.complete();
      }
    }

    animation.addStatusListener(onStatus);
    if (animation.status == AnimationStatus.dismissed && !done.isCompleted) {
      animation.removeStatusListener(onStatus);
      done.complete();
    }
    await done.future;
  }
  await WidgetsBinding.instance.endOfFrame;
  return result;
}

class SanctuaryBottomDestination {
  const SanctuaryBottomDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}
