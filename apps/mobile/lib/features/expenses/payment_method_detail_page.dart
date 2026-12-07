import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:oga/design_system/design_system.dart';
import 'package:oga/features/expenses/expense_categories.dart';
import 'package:oga/features/expenses/expense_lifecycle.dart';
import 'package:oga/features/expenses/expense_money.dart';
import 'package:oga/features/expenses/expense_month_window.dart';
import 'package:oga/features/expenses/expense_movements_page.dart';
import 'package:oga/features/expenses/expenses_page.dart';
import 'package:flutter/material.dart';

/// Detalle y gestión de un método de pago.
class PaymentMethodDetailPage extends StatelessWidget {
  const PaymentMethodDetailPage({
    super.key,
    required this.familyId,
    required this.methodId,
    required this.host,
    this.viewedMonthStart,
  });

  final String familyId;
  final String methodId;
  final ExpensesPageState host;
  final DateTime? viewedMonthStart;

  @override
  Widget build(BuildContext context) {
    final familyRef = FirebaseFirestore.instance
        .collection('families')
        .doc(familyId);
    final methodRef = familyRef.collection('paymentMethods').doc(methodId);
    final monthStart = viewedMonthStart ??
        DateTime(DateTime.now().year, DateTime.now().month, 1);
    final monthWindow = expenseMonthWindowForMonth(
      monthStart.year,
      monthStart.month,
    );
    final scheme = Theme.of(context).colorScheme;

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: methodRef.snapshots(),
      builder: (context, methodSnap) {
        if (methodSnap.connectionState == ConnectionState.waiting &&
            !methodSnap.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final methodDoc = methodSnap.data;
        if (methodDoc == null || !methodDoc.exists) {
          return Scaffold(
            appBar: AppBar(title: const Text('Método')),
            body: const Center(child: Text('Este método ya no existe.')),
          );
        }
        final m = methodDoc.data()!;
        final t = m['type'] as String? ?? PaymentMethodTypes.other;
        final n = m['name'] as String? ?? '—';
        final lastFour = m['lastFour'] as String?;
        final isCard = t == PaymentMethodTypes.creditCard;

        return Scaffold(
          appBar: AppBar(
            title: Text(n),
            actions: [
              IconButton(
                tooltip: 'Editar',
                onPressed: () => host.upsertPaymentMethod(
                  context: context,
                  familyId: familyId,
                  methodId: methodId,
                  initialData: m,
                ),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Eliminar',
                onPressed: () async {
                  await host.deletePaymentMethod(context, familyId, methodId);
                  if (context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
          body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: familyRef.snapshots(),
            builder: (context, familySnap) {
              final baseCurrency = normalizeCurrency(
                familySnap.data?.data()?['baseCurrency'] as String?,
                fallback: 'ARS',
              );
              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: familyRef
                    .collection('expenses')
                    .where(
                      'occurredAt',
                      isGreaterThanOrEqualTo: Timestamp.fromDate(
                        monthWindow.startInclusive,
                      ),
                    )
                    .where(
                      'occurredAt',
                      isLessThan: Timestamp.fromDate(monthWindow.endExclusive),
                    )
                    .orderBy('occurredAt', descending: true)
                    .snapshots(),
                builder: (context, expSnap) {
                  final docs = (expSnap.data?.docs ?? const [])
                      .where((d) {
                        final data = d.data();
                        if (!ExpenseLifecycle.countsTowardEffectiveMonthly(
                          data,
                        )) {
                          return false;
                        }
                        return (data['paymentMethodId'] as String?) == methodId;
                      })
                      .toList();
                  final monthTotals = <String, double>{};
                  for (final doc in docs) {
                    final data = doc.data();
                    final amount = expenseAmount(data);
                    final currency = expenseCurrency(
                      data,
                      fallback: baseCurrency,
                    );
                    monthTotals[currency] =
                        (monthTotals[currency] ?? 0) + amount;
                  }

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    children: [
                      CozyCard(
                        color: isCard
                            ? scheme.primaryContainer.withValues(alpha: 0.35)
                            : scheme.surfaceContainer,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  isCard
                                      ? Icons.credit_card_rounded
                                      : Icons.payments_outlined,
                                  color: scheme.primary,
                                  size: 28,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    n,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              [
                                PaymentMethodTypes.label(t),
                                if (isCard &&
                                    lastFour != null &&
                                    lastFour.isNotEmpty)
                                  '****$lastFour',
                              ].join(' · '),
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Total de ${ExpensesPageState.monthLabel(monthStart)}',
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    color: scheme.secondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            const SizedBox(height: 6),
                            if (monthTotals.isEmpty)
                              Text(
                                'Sin movimientos',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              )
                            else
                              ...formatTotalsByCurrency(
                                monthTotals,
                                Localizations.localeOf(context),
                              ).map(
                                (line) => Text(
                                  line,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Movimientos del mes',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ExpenseMovementsPage(
                                    familyId: familyId,
                                    host: host,
                                    initialMonthStart: monthStart,
                                    initialPaymentMethodId: methodId,
                                  ),
                                ),
                              );
                            },
                            child: const Text('Ver todos'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (docs.isEmpty)
                        Text(
                          'No hay gastos con este método en el mes.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        )
                      else
                        ...docs.take(12).map((doc) {
                          final data = doc.data();
                          final amount =
                              (data['amount'] as num?)?.toDouble() ?? 0;
                          final currency = normalizeCurrency(
                            data['currency'] as String?,
                            fallback: baseCurrency,
                          );
                          final categoryKey =
                              data['categoryKey'] as String? ?? 'other';
                          final category = kExpenseCategories.firstWhere(
                            (c) => c.key == categoryKey,
                            orElse: () => kExpenseCategories.last,
                          );
                          final merchant = data['merchant'] as String?;
                          final occurredAt =
                              (data['occurredAt'] as Timestamp?)?.toDate();
                          final title =
                              merchant != null && merchant.trim().isNotEmpty
                              ? merchant.trim()
                              : category.label;
                          final when = occurredAt == null
                              ? ''
                              : '${occurredAt.day.toString().padLeft(2, '0')}/'
                                    '${occurredAt.month.toString().padLeft(2, '0')}';
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: CozyCard(
                              color: scheme.surfaceContainerLowest,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              child: ListTile(
                                dense: true,
                                title: Text(title),
                                subtitle: Text(
                                  '$when · ${category.label}',
                                ),
                                trailing: Text(
                                  formatMoney(
                                    amount,
                                    currency,
                                    Localizations.localeOf(context),
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                onTap: () => host.upsertExpense(
                                  context: context,
                                  familyId: familyId,
                                  expenseId: doc.id,
                                  initialData: data,
                                ),
                              ),
                            ),
                          );
                        }),
                    ],
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}
