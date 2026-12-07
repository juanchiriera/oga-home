import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:oga/design_system/design_system.dart';
import 'package:oga/features/expenses/expense_lifecycle.dart';
import 'package:oga/features/expenses/expense_money.dart';
import 'package:oga/features/expenses/expense_month_window.dart';
import 'package:oga/features/expenses/expenses_page.dart';
import 'package:oga/features/expenses/payment_method_detail_page.dart';
import 'package:flutter/material.dart';

/// Listado para gestionar métodos de pago.
class PaymentMethodsPage extends StatefulWidget {
  const PaymentMethodsPage({
    super.key,
    required this.familyId,
    required this.host,
    this.viewedMonthStart,
  });

  final String familyId;
  final ExpensesPageState host;
  final DateTime? viewedMonthStart;

  @override
  State<PaymentMethodsPage> createState() => _PaymentMethodsPageState();
}

class _PaymentMethodsPageState extends State<PaymentMethodsPage> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      final next = _searchController.text.trim().toLowerCase();
      if (next != _searchQuery) {
        setState(() => _searchQuery = next);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matches(Map<String, dynamic> m) {
    if (_searchQuery.isEmpty) {
      return true;
    }
    final type = m['type'] as String? ?? PaymentMethodTypes.other;
    final haystacks = <String>[
      m['name'] as String? ?? '',
      m['lastFour'] as String? ?? '',
      PaymentMethodTypes.label(type),
      type,
    ];
    return haystacks.any((s) => s.toLowerCase().contains(_searchQuery));
  }

  @override
  Widget build(BuildContext context) {
    final familyId = widget.familyId;
    final familyRef = FirebaseFirestore.instance
        .collection('families')
        .doc(familyId);
    final scheme = Theme.of(context).colorScheme;
    final hPad = kSanctuaryScreenPadding(context);
    final monthStart =
        widget.viewedMonthStart ??
        DateTime(DateTime.now().year, DateTime.now().month, 1);
    final monthWindow = expenseMonthWindowForMonth(
      monthStart.year,
      monthStart.month,
    );

    return Scaffold(
      appBar: sanctuaryAppBar(
        context,
        title: 'Métodos de pago',
        actions: [
          IconButton(
            tooltip: 'Agregar método',
            onPressed: () => widget.host.upsertPaymentMethod(
              context: context,
              familyId: familyId,
              methodId: null,
            ),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(hPad.left, 8, hPad.right, 8),
            child: SearchBar(
              controller: _searchController,
              hintText: 'Buscar por nombre o tipo…',
              leading: const Icon(Icons.search_rounded),
              trailing: [
                if (_searchQuery.isNotEmpty)
                  IconButton(
                    tooltip: 'Limpiar',
                    onPressed: () => _searchController.clear(),
                    icon: const Icon(Icons.close_rounded),
                  ),
              ],
              onChanged: (_) {},
            ),
          ),
          Expanded(
            child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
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
                        isLessThan: Timestamp.fromDate(
                          monthWindow.endExclusive,
                        ),
                      )
                      .snapshots(),
                  builder: (context, expSnap) {
                    final byPm = <String, Map<String, double>>{};
                    for (final doc in expSnap.data?.docs ?? const []) {
                      final data = doc.data();
                      if (!ExpenseLifecycle.countsTowardEffectiveMonthly(
                        data,
                      )) {
                        continue;
                      }
                      final pmId = data['paymentMethodId'] as String?;
                      if (pmId == null || pmId.isEmpty) {
                        continue;
                      }
                      final amount = expenseAmount(data);
                      final currency = expenseCurrency(
                        data,
                        fallback: baseCurrency,
                      );
                      final totals = byPm.putIfAbsent(
                        pmId,
                        () => <String, double>{},
                      );
                      totals[currency] = (totals[currency] ?? 0) + amount;
                    }

                    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: familyRef
                          .collection('paymentMethods')
                          .snapshots(),
                      builder: (context, pmSnap) {
                        if (pmSnap.connectionState == ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        if (pmSnap.hasError) {
                          return const Center(
                            child: Text('No se pudieron cargar los métodos.'),
                          );
                        }
                        final docs = sortPaymentMethods(
                          (pmSnap.data?.docs ?? const []).where(
                            (d) => _matches(d.data()),
                          ),
                          typeOf: (d) =>
                              d.data()['type'] as String? ??
                              PaymentMethodTypes.other,
                          nameOf: (d) => d.data()['name'] as String? ?? '',
                        );

                        if (docs.isEmpty) {
                          return Center(
                            child: Padding(
                              padding: EdgeInsets.all(hPad.left + 8),
                              child: Text(
                                _searchQuery.isEmpty
                                    ? 'Todavía no hay métodos. Agregá uno con +.'
                                    : 'Ningún método coincide con la búsqueda.',
                                style: Theme.of(context).textTheme.bodyLarge
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          );
                        }

                        return ListView.separated(
                          padding: EdgeInsets.fromLTRB(
                            hPad.left,
                            0,
                            hPad.right,
                            24 + MediaQuery.paddingOf(context).bottom,
                          ),
                          itemCount: docs.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final doc = docs[index];
                            final m = doc.data();
                            final t =
                                m['type'] as String? ??
                                PaymentMethodTypes.other;
                            final n = m['name'] as String? ?? '—';
                            final lastFour = m['lastFour'] as String?;
                            final isCard = t == PaymentMethodTypes.creditCard;
                            final monthTotals = byPm[doc.id];
                            final monthLine =
                                monthTotals == null || monthTotals.isEmpty
                                ? 'Este mes: sin movimientos'
                                : 'Este mes: ${formatTotalsByCurrency(monthTotals, Localizations.localeOf(context)).join(' · ')}';

                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                isCard
                                    ? Icons.credit_card_rounded
                                    : Icons.payments_outlined,
                                color: scheme.primary,
                              ),
                              title: Text(
                                n,
                                style: context.emphasizedTextTheme.titleMedium,
                              ),
                              subtitle: Text(
                                [
                                  [
                                    PaymentMethodTypes.label(t),
                                    if (isCard &&
                                        lastFour != null &&
                                        lastFour.isNotEmpty)
                                      '· ****$lastFour',
                                  ].join(' '),
                                  monthLine,
                                ].join('\n'),
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => PaymentMethodDetailPage(
                                      familyId: familyId,
                                      methodId: doc.id,
                                      host: widget.host,
                                      viewedMonthStart: monthStart,
                                    ),
                                  ),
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
            ),
          ),
        ],
      ),
    );
  }
}
