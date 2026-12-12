import 'dart:async';

import 'package:oga/core/ads/admob_config.dart';
import 'package:oga/core/ads/inline_native_ad_card.dart';
import 'package:oga/core/flavor.dart';
import 'package:oga/core/entitlements_scope.dart';
import 'package:oga/core/monetization.dart';
import 'package:oga/core/revenuecat_config.dart';
import 'package:oga/core/user_account_snapshot.dart';
import 'package:oga/design_system/design_system.dart';
import 'package:oga/features/expenses/expense_categories.dart';
import 'package:oga/features/expenses/expense_installments.dart';
import 'package:oga/features/expenses/expense_lifecycle.dart';
import 'package:oga/features/expenses/expense_money.dart';
import 'package:oga/features/expenses/expense_month_window.dart';
import 'package:oga/features/expenses/expense_scheduled.dart';
import 'package:oga/features/expenses/expenses_page.dart';
import 'package:oga/l10n/l10n.dart';
import 'package:oga/features/notes/widgets/note_markdown_content.dart';
import 'package:oga/features/invite/family_invite_flow.dart';
import 'package:oga/features/recipes/recipe_draft.dart';
import 'package:oga/features/shell/main_shell.dart';
import 'package:oga/features/stock/stock_list_page.dart';
import 'package:oga/services/purchases_family_billing_sync.dart';
import 'package:oga/services/purchases_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:purchases_ui_flutter/purchases_ui_flutter.dart';

/// Resolves visible title from `families/{id}` document fields (`name`).
String familyDisplayNameFromFirestoreFields(
  Map<String, dynamic>? fields,
  String unnamedLabel,
) {
  final raw = (fields?['name'] as String?)?.trim();
  if (raw == null || raw.isEmpty) return unnamedLabel;
  return raw;
}

/// Home billing / RevenueCat upsell is only useful when monetization is live
/// and the account does not already have premium access.
@visibleForTesting
bool shouldShowHomeBillingUpsell({
  required bool billingLive,
  required bool hasPremiumAccess,
}) =>
    billingLive && !hasPremiumAccess;

class HomeDashboardPage extends StatefulWidget {
  const HomeDashboardPage({super.key, required this.flavor});

  final AppFlavor flavor;

  @override
  State<HomeDashboardPage> createState() => _HomeDashboardPageState();
}

class _HomeDashboardPageState extends State<HomeDashboardPage> {
  final _purchasesService = PurchasesService();
  _BillingUiState? _billingUi;
  String? _syncedPurchasesAppUserKey;

  @override
  void initState() {
    super.initState();
    if (MonetizationConfig.billingLive) {
      unawaited(_refreshBillingState());
    }
  }

  void _maybeResyncPurchases(String uid, String? familyId) {
    if (!MonetizationConfig.billingLive) {
      return;
    }
    final key = (familyId != null && familyId.isNotEmpty) ? familyId : uid;
    if (_syncedPurchasesAppUserKey == key) {
      return;
    }
    _syncedPurchasesAppUserKey = key;
    unawaited(
      syncPurchasesAppUserWithActiveFamily(uid).then((_) async {
        if (!mounted) {
          return;
        }
        await _refreshBillingState();
        if (!mounted) {
          return;
        }
        await MainShellEntitlementsScope.refresh(context);
      }),
    );
  }

  Future<_BillingUiState> _loadBillingState() async {
    if (!_purchasesService.isConfigured) {
      return const _BillingUiState.notConfigured();
    }
    try {
      final offerings = await _purchasesService.fetchOfferings();
      if (offerings == null || offerings.current == null) {
        return const _BillingUiState.empty();
      }
      final packageCount = offerings.current!.availablePackages.length;
      return _BillingUiState.available(packageCount: packageCount);
    } catch (_) {
      return const _BillingUiState.error();
    }
  }

  Future<void> _refreshBillingState() async {
    final next = await _loadBillingState();
    if (mounted) {
      setState(() {
        _billingUi = next;
      });
    }
  }

  String _greetingPrefix(BuildContext context) {
    final l10n = context.l10n;
    final h = DateTime.now().hour;
    if (h < 13) return l10n.homeGreetingMorning;
    if (h < 20) return l10n.homeGreetingAfternoon;
    return l10n.homeGreetingEvening;
  }

  void _selectMainTabOrFallback({
    required BuildContext context,
    required int tabIndex,
    required String fallbackRoute,
  }) {
    final shellController = MainShellController.maybeOf(context);
    if (shellController != null) {
      shellController.selectTab(tabIndex);
      return;
    }
    context.go(fallbackRoute);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return Scaffold(body: Center(child: Text(l10n.homeNoSession)));
    }
    final user = FirebaseAuth.instance.currentUser!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final firstName = _firstName(user, l10n.homeFamilyFallbackName);

    final screenPad = kSanctuaryScreenPadding(context);
    final entitlements = MainShellEntitlementsScope.of(context);
    final showBillingUpsell = shouldShowHomeBillingUpsell(
      billingLive: MonetizationConfig.billingLive,
      hasPremiumAccess: entitlements.allOn,
    );

    return Scaffold(
      appBar: sanctuaryAppBar(
        context,
        title: l10n.navHome,
        leading: IconButton(
          tooltip: l10n.homeProfileTooltip,
          onPressed: () => context.push('/profile'),
          icon: CircleAvatar(
            radius: 16,
            backgroundColor: scheme.secondaryContainer,
            backgroundImage: user.photoURL != null && user.photoURL!.isNotEmpty
                ? NetworkImage(user.photoURL!)
                : null,
            child: user.photoURL == null || user.photoURL!.isEmpty
                ? Text(
                    firstName.isNotEmpty ? firstName[0].toUpperCase() : '?',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.onSecondaryContainer,
                    ),
                  )
                : null,
          ),
        ),
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .snapshots(),
        builder: (context, userSnap) {
          final account = userAccountDocViewFromSnapshot(userSnap);
          if (account.phase == UserAccountDocPhase.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (account.phase == UserAccountDocPhase.error) {
            return Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: screenPad.left),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.homeFamilySpaceTitle,
                      textAlign: TextAlign.center,
                      style: context.emphasizedTextTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.homeFamilySpaceDescription,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => setState(() {}),
                      child: Text(l10n.billingRetry),
                    ),
                  ],
                ),
              ),
            );
          }
          final familyId = account.activeFamilyId;
          final hasFamily = account.hasActiveFamily;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) {
              return;
            }
            _maybeResyncPurchases(uid, familyId);
          });
          return ListView(
            padding: EdgeInsets.fromLTRB(
              screenPad.left,
              16,
              screenPad.right,
              sanctuaryScrollBottomPadding(context),
            ),
            children: [
              // Content hero — not inside a card.
              Text(
                l10n.homeGreetingLine(_greetingPrefix(context), firstName),
                style: context.emphasizedTextTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                hasFamily
                    ? l10n.homeHeroSubtitleWithFamily
                    : l10n.homeHeroSubtitleWithoutFamily,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const InlineNativeAdCard(
                key: ValueKey('home-inline-ad'),
                placement: InlineAdPlacement.homeAfterGreeting,
              ),
              if (showBillingUpsell) ...[
                const SizedBox(height: 16),
                KeyedSubtree(
                  key: const ValueKey('home-billing-upsell'),
                  child: _billingUi == null
                      ? CozyCard(
                          child: Row(
                            children: [
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(l10n.homeLoadingSandboxPlans),
                              ),
                            ],
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _BillingStateCard(
                              state: _billingUi!,
                              onRetry: _refreshBillingState,
                            ),
                            if (RevenueCatConfig.isConfigured) ...[
                              const SizedBox(height: 8),
                              _RevenueCatUiActions(
                                onRevenueCatStateMayHaveChanged: () async {
                                  if (!mounted) {
                                    return;
                                  }
                                  await _refreshBillingState();
                                  if (!mounted) {
                                    return;
                                  }
                                  await MainShellEntitlementsScope.refresh(
                                    this.context,
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                ),
              ],
              const SizedBox(height: 8),
              if (!hasFamily)
                CozyCard.hero(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.homeFamilySpaceTitle,
                        style: context.emphasizedTextTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.homeFamilySpaceDescription,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => context.push('/create-family'),
                        child: Text(l10n.homeCreateFamily),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: () => promptAndOpenFamilyInvite(context),
                        child: Text(l10n.homeInvitations),
                      ),
                    ],
                  ),
                )
              else
                _HomeFamilyOverview(
                  familyId: familyId!,
                  onOpenStock: () => _selectMainTabOrFallback(
                    context: context,
                    tabIndex: 1,
                    fallbackRoute: '/app?tab=stock',
                  ),
                  onOpenExpenses: () => _selectMainTabOrFallback(
                    context: context,
                    tabIndex: 2,
                    fallbackRoute: '/app?tab=gastos',
                  ),
                  onOpenNotes: () => _selectMainTabOrFallback(
                    context: context,
                    tabIndex: 4,
                    fallbackRoute: '/app?tab=notas',
                  ),
                  onOpenRecipes: () => _selectMainTabOrFallback(
                    context: context,
                    tabIndex: 3,
                    fallbackRoute: '/app?tab=recetas',
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  static String _firstName(User user, String fallbackName) {
    final raw = user.displayName?.trim();
    if (raw != null && raw.isNotEmpty) {
      return raw.split(RegExp(r'\s+')).first;
    }
    final email = user.email;
    if (email != null && email.contains('@')) {
      return email.split('@').first;
    }
    return fallbackName;
  }
}

class _HomeFamilyOverview extends StatelessWidget {
  const _HomeFamilyOverview({
    required this.familyId,
    required this.onOpenStock,
    required this.onOpenExpenses,
    required this.onOpenNotes,
    required this.onOpenRecipes,
  });

  final String familyId;
  final VoidCallback onOpenStock;
  final VoidCallback onOpenExpenses;
  final VoidCallback onOpenNotes;
  final VoidCallback onOpenRecipes;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final familyRef = FirebaseFirestore.instance
        .collection('families')
        .doc(familyId);

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: familyRef.snapshots(),
      builder: (context, familySnap) {
        final familyDoc = familySnap.data;
        final householdLabel = !familySnap.hasData || familyDoc == null
            ? '\u2026'
            : (!familyDoc.exists
                  ? l10n.homeUnnamedItem
                  : familyDisplayNameFromFirestoreFields(
                      familyDoc.data(),
                      l10n.homeUnnamedItem,
                    ));
        final baseCurrency = normalizeCurrency(
          familySnap.data?.data()?['baseCurrency'] as String?,
          fallback: 'ARS',
        );
        final monthWindow = expenseMonthWindowForLocal(DateTime.now());
        final monthStartTs = Timestamp.fromDate(monthWindow.startInclusive);
        final monthEndTs = Timestamp.fromDate(monthWindow.endExclusive);
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: familyRef
              .collection('expenses')
              .where('occurredAt', isGreaterThanOrEqualTo: monthStartTs)
              .where('occurredAt', isLessThan: monthEndTs)
              .orderBy('occurredAt', descending: true)
              .snapshots(),
          builder: (context, expSnap) {
            final monthlyTotalByCurrency = <String, double>{};
            final byCategory = <String, Map<String, double>>{};
            if (expSnap.hasData) {
              for (final doc in expSnap.data!.docs) {
                final d = doc.data();
                if (!ExpenseLifecycle.countsTowardEffectiveMonthly(d)) {
                  continue;
                }
                final amount = expenseAmount(d);
                final currency = expenseCurrency(d, fallback: baseCurrency);
                final key = d['categoryKey'] as String? ?? 'other';
                final categoryTotals = byCategory.putIfAbsent(
                  key,
                  () => <String, double>{},
                );
                categoryTotals[currency] =
                    (categoryTotals[currency] ?? 0) + amount;
                monthlyTotalByCurrency[currency] =
                    (monthlyTotalByCurrency[currency] ?? 0) + amount;
              }
            }

            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: familyRef
                  .collection('stockItems')
                  .where('state', whereIn: ['out', 'low'])
                  .orderBy('name')
                  .limit(8)
                  .snapshots(includeMetadataChanges: true),
              builder: (context, stockSnap) {
                final stockDocs = stockSnap.data?.docs ?? const [];
                final alertCount = stockDocs.length;

                return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: familyRef
                      .collection('sharedNotes')
                      .orderBy('updatedAt', descending: true)
                      .limit(1)
                      .snapshots(),
                  builder: (context, notesSnap) {
                    final noteDoc = notesSnap.data?.docs.isNotEmpty == true
                        ? notesSnap.data!.docs.first
                        : null;

                    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: familyRef
                          .collection('recipes')
                          .orderBy('favorita', descending: true)
                          .orderBy('updatedAt', descending: true)
                          .limit(1)
                          .snapshots(includeMetadataChanges: true),
                      builder: (context, recSnap) {
                        final recDoc = recSnap.data?.docs.isNotEmpty == true
                            ? recSnap.data!.docs.first
                            : null;
                        RecipeDraft? featured;
                        if (recDoc != null) {
                          featured = RecipeDraft.fromFirestore(recDoc.data());
                        }

                        final topChips = kExpenseCategories
                            .where((c) => byCategory.containsKey(c.key))
                            .take(4)
                            .toList();

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              l10n.homeActiveHousehold,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: scheme.secondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            SelectableText(
                              householdLabel,
                              style: context.emphasizedTextTheme.titleSmall,
                            ),
                            const SizedBox(height: 16),
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: onOpenExpenses,
                              child: CozyCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                l10n.homeMonthlyRecognizedExpense,
                                                style: theme
                                                    .textTheme
                                                    .labelLarge
                                                    ?.copyWith(
                                                      color: scheme.secondary,
                                                    ),
                                              ),
                                              const SizedBox(height: 6),
                                              if (monthlyTotalByCurrency
                                                  .isEmpty)
                                                Text(
                                                  l10n.homeNoMonthlyMovements,
                                                  style: context
                                                      .emphasizedTextTheme
                                                      .titleMedium
                                                      ?.copyWith(
                                                        color: scheme.primary,
                                                      ),
                                                )
                                              else
                                                ...formatTotalsByCurrency(
                                                  monthlyTotalByCurrency,
                                                  Localizations.localeOf(
                                                    context,
                                                  ),
                                                ).map(
                                                  (line) => Text(
                                                    line,
                                                    style: context
                                                        .emphasizedTextTheme
                                                        .headlineSmall
                                                        ?.copyWith(
                                                          color: scheme.primary,
                                                        ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        FilledButton.tonalIcon(
                                          onPressed: onOpenExpenses,
                                          icon: const Icon(
                                            Icons.receipt_long_rounded,
                                            size: 20,
                                          ),
                                          label: Text(l10n.homeScan),
                                        ),
                                      ],
                                    ),
                                    if (topChips.isNotEmpty) ...[
                                      const SizedBox(height: 16),
                                      Text(
                                        l10n.homeCategoriesWithMovement,
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: topChips
                                            .map(
                                              (c) => Chip(
                                                label: Text(
                                                  '${c.label}: ${formatTotalsByCurrency(byCategory[c.key] ?? const <String, double>{}, Localizations.localeOf(context)).join(' · ')}',
                                                ),
                                              ),
                                            )
                                            .toList(),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                              stream: familyRef
                                  .collection('recurringTemplates')
                                  .where('type', isEqualTo: 'fixed_monthly')
                                  .where('active', isEqualTo: true)
                                  .snapshots(),
                              builder: (context, schSnap) {
                                final now = DateTime.now();
                                final periodKey = expensePeriodKey(
                                  now.year,
                                  now.month,
                                );
                                final covered = <String>{};
                                if (expSnap.hasData) {
                                  for (final doc in expSnap.data!.docs) {
                                    final d = doc.data();
                                    final tid =
                                        d['recurringTemplateId'] as String?;
                                    final pk =
                                        d['recurringPeriodKey'] as String?;
                                    if (tid != null &&
                                        pk == periodKey &&
                                        (d['status'] as String?) !=
                                            ExpenseLifecycle.cancelled) {
                                      covered.add(tid);
                                    }
                                  }
                                }
                                final due = (schSnap.data?.docs ?? const [])
                                    .where(
                                      (d) => shouldRemindScheduledAmount(
                                        now: now,
                                        template: d.data(),
                                        periodKey: periodKey,
                                        hasExpenseForPeriod: covered.contains(
                                          d.id,
                                        ),
                                      ),
                                    )
                                    .toList();
                                if (due.isEmpty) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: CozyCard(
                                    color: scheme.tertiaryContainer,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          l10n.homeScheduledAmountDueTitle(
                                            due.length,
                                          ),
                                          style: context
                                              .emphasizedTextTheme
                                              .titleSmall
                                              ?.copyWith(
                                                color:
                                                    scheme.onTertiaryContainer,
                                              ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          l10n.homeScheduledAmountDueBody,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color:
                                                    scheme.onTertiaryContainer,
                                              ),
                                        ),
                                        const SizedBox(height: 8),
                                        for (final d in due.take(3))
                                          ListTile(
                                            contentPadding: EdgeInsets.zero,
                                            dense: true,
                                            title: Text(
                                              scheduledPlanTitle(d.data()),
                                            ),
                                            trailing: FilledButton(
                                              onPressed: () =>
                                                  fillScheduledExpenseAmountDialog(
                                                context: context,
                                                familyId: familyId,
                                                templateRef: d.reference,
                                                template: d.data(),
                                                periodKey: periodKey,
                                              ),
                                              child: Text(
                                                l10n.homeScheduledAmountDueAction,
                                              ),
                                            ),
                                          ),
                                        if (due.length > 3)
                                          TextButton(
                                            onPressed: onOpenExpenses,
                                            child: Text(
                                              l10n.homeScheduledAmountDueSeeAll,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 8),
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: onOpenStock,
                              child: CozyCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            l10n.homeStockAlerts,
                                            style: context
                                                .emphasizedTextTheme
                                                .titleMedium,
                                          ),
                                        ),
                                        Icon(
                                          Icons.kitchen_outlined,
                                          color: scheme.secondary,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      alertCount == 0
                                          ? l10n.homeNoStockAlerts
                                          : l10n.homeStockAlertsToReview(
                                              alertCount,
                                              alertCount == 1 ? '' : 's',
                                            ),
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                    const SizedBox(height: 12),
                                    if (!stockSnap.hasData)
                                      const LinearProgressIndicator(
                                        minHeight: 3,
                                      )
                                    else if (stockDocs.isEmpty)
                                      Text(
                                        l10n.homeAllGoodForNow,
                                        style: theme.textTheme.bodyMedium,
                                      )
                                    else
                                      ...stockDocs.take(3).map((d) {
                                        final s = d.data();
                                        final name =
                                            s['name'] as String? ??
                                            l10n.homeUnnamedItem;
                                        final level = StockLevel.parse(
                                          s['state'] as String?,
                                        );
                                        final dotColor = level
                                            .indicatorDotColor(scheme);
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 8,
                                          ),
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 8,
                                                height: 8,
                                                decoration: BoxDecoration(
                                                  color: dotColor,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      name,
                                                      style: theme
                                                          .textTheme
                                                          .titleSmall,
                                                    ),
                                                    Text(
                                                      level.label,
                                                      style: theme
                                                          .textTheme
                                                          .labelSmall
                                                          ?.copyWith(
                                                            color: scheme
                                                                .onSurfaceVariant,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              IconButton(
                                                tooltip:
                                                    '${level.label} → ${level.nextInQuickCycle.label}',
                                                onPressed: () =>
                                                    StockListPage.cycleItemState(
                                                      familyId: familyId,
                                                      itemId: d.id,
                                                      current: level,
                                                    ),
                                                icon: Icon(
                                                  Icons.add_circle_outline,
                                                  color: scheme.primary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }),
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: TextButton(
                                        onPressed: onOpenStock,
                                        child: Text(l10n.homeViewFullPantry),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: onOpenNotes,
                              child: CozyCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.description_outlined,
                                          color: scheme.primary,
                                        ),
                                        const SizedBox(width: 10),
                                        Text(
                                          l10n.homeRecentNote,
                                          style: context
                                              .emphasizedTextTheme
                                              .titleMedium,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    if (noteDoc == null)
                                      Text(
                                        l10n.homeNoSharedNotesYet,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      )
                                    else ...[
                                      Text(
                                        noteDoc.data()['title'] as String? ??
                                            l10n.homeUntitledNote,
                                        style: context
                                            .emphasizedTextTheme
                                            .titleSmall,
                                      ),
                                      const SizedBox(height: 8),
                                      Builder(
                                        builder: (ctx) {
                                          final noteStyle = theme
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              );
                                          final fs = noteStyle?.fontSize ?? 12;
                                          final lh = noteStyle?.height ?? 1.45;
                                          return SizedBox(
                                            height: fs * lh * 4,
                                            child: ClipRect(
                                              child: Align(
                                                alignment: Alignment.topLeft,
                                                child: NoteMarkdownContent(
                                                  text:
                                                      noteDoc.data()['content']
                                                          as String? ??
                                                      '',
                                                  textStyle: noteStyle,
                                                  linkColor: scheme.primary,
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            if (featured != null) ...[
                              const SizedBox(height: 8),
                              InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: onOpenRecipes,
                                child: CozyCard(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Chip(
                                        label: Text(l10n.homeFeaturedRecipe),
                                        backgroundColor:
                                            scheme.tertiaryContainer,
                                        labelStyle: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: scheme.onTertiaryContainer,
                                            ),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        featured.titulo,
                                        style: context
                                            .emphasizedTextTheme
                                            .headlineSmall,
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.schedule_rounded,
                                            size: 18,
                                            color: scheme.secondary,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            l10n.homeMinutes(
                                              featured.tiempoMin,
                                            ),
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(
                                                  color: scheme.secondary,
                                                ),
                                          ),
                                          const SizedBox(width: 16),
                                          Icon(
                                            Icons.restaurant_menu_rounded,
                                            size: 18,
                                            color: scheme.secondary,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            l10n.homeServings(
                                              featured.porciones,
                                            ),
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(
                                                  color: scheme.secondary,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

/// Paywall y Customer Center de [purchases_ui_flutter] (requiere paywalls en el dashboard RC).
class _RevenueCatUiActions extends StatelessWidget {
  const _RevenueCatUiActions({required this.onRevenueCatStateMayHaveChanged});

  final Future<void> Function() onRevenueCatStateMayHaveChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return CozyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.revenueCatTitle,
            style: context.emphasizedTextTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          Text(
            l10n.revenueCatDescription,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.payment_rounded),
            label: Text(l10n.revenueCatOpenPaywallPayment),
            onPressed: () =>
                _presentPaywall(context, onRevenueCatStateMayHaveChanged),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: () => _presentCustomerCenter(
                context,
                onRevenueCatStateMayHaveChanged,
              ),
              child: Text(l10n.revenueCatCustomerCenter),
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> _presentPaywall(
    BuildContext context,
    Future<void> Function() onRevenueCatStateMayHaveChanged,
  ) async {
    try {
      await RevenueCatUI.presentPaywall();
      await onRevenueCatStateMayHaveChanged();
    } catch (e) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.revenueCatPaywallError('$e'))),
      );
    }
  }

  static Future<void> _presentCustomerCenter(
    BuildContext context,
    Future<void> Function() onRevenueCatStateMayHaveChanged,
  ) async {
    try {
      await RevenueCatUI.presentCustomerCenter();
      await onRevenueCatStateMayHaveChanged();
    } catch (e) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.revenueCatCustomerCenterError('$e')),
        ),
      );
    }
  }
}

class _BillingStateCard extends StatelessWidget {
  const _BillingStateCard({required this.state, required this.onRetry});

  final _BillingUiState state;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final title = switch (state.type) {
      _BillingUiStateType.available => l10n.billingAvailableTitle,
      _BillingUiStateType.notConfigured => l10n.billingNotConfiguredTitle,
      _BillingUiStateType.empty => l10n.billingEmptyTitle,
      _BillingUiStateType.error => l10n.billingErrorTitle,
    };
    final message = switch (state.type) {
      _BillingUiStateType.available => l10n.billingAvailableMessage(
        state.packageCount ?? 0,
      ),
      _BillingUiStateType.notConfigured => l10n.billingNotConfiguredMessage,
      _BillingUiStateType.empty => l10n.billingEmptyMessage,
      _BillingUiStateType.error => l10n.billingErrorMessage,
    };
    final ctaLabel = switch (state.type) {
      _BillingUiStateType.available => l10n.billingRefreshPlans,
      _BillingUiStateType.notConfigured ||
      _BillingUiStateType.error => l10n.billingRetry,
      _BillingUiStateType.empty => l10n.billingRefreshPlans,
    };
    final Color? fill = switch (state.type) {
      _BillingUiStateType.available => scheme.primaryContainer,
      _BillingUiStateType.error => scheme.errorContainer,
      _BillingUiStateType.notConfigured => null,
      _BillingUiStateType.empty => scheme.surfaceContainerHigh,
    };
    final Color? onFill = switch (state.type) {
      _BillingUiStateType.available => scheme.onPrimaryContainer,
      _BillingUiStateType.error => scheme.onErrorContainer,
      _BillingUiStateType.notConfigured ||
      _BillingUiStateType.empty => null,
    };
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: context.emphasizedTextTheme.titleMedium?.copyWith(
            color: onFill,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          message,
          style: theme.textTheme.bodyMedium?.copyWith(color: onFill),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonal(
            onPressed: onRetry,
            child: Text(ctaLabel),
          ),
        ),
      ],
    );
    if (state.type == _BillingUiStateType.empty) {
      return CozyCard.hero(color: fill, child: content);
    }
    return CozyCard(color: fill, child: content);
  }
}

enum _BillingUiStateType { available, notConfigured, empty, error }

class _BillingUiState {
  const _BillingUiState._({required this.type, this.packageCount});

  const _BillingUiState.available({required int packageCount})
    : this._(type: _BillingUiStateType.available, packageCount: packageCount);

  const _BillingUiState.notConfigured()
    : this._(type: _BillingUiStateType.notConfigured);

  const _BillingUiState.empty() : this._(type: _BillingUiStateType.empty);

  const _BillingUiState.error() : this._(type: _BillingUiStateType.error);

  final _BillingUiStateType type;
  final int? packageCount;
}
