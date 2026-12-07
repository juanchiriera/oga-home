import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:oga/design_system/design_system.dart';
import 'package:oga/features/expenses/expense_categories.dart';
import 'package:oga/features/expenses/expense_lifecycle.dart';
import 'package:oga/features/expenses/expense_money.dart';
import 'package:oga/features/expenses/expense_month_window.dart';
import 'package:oga/features/expenses/expenses_page.dart';
import 'package:flutter/material.dart';

/// Listado de movimientos con búsqueda, mes y categoría.
class ExpenseMovementsPage extends StatefulWidget {
  const ExpenseMovementsPage({
    super.key,
    required this.familyId,
    required this.host,
    this.initialMonthStart,
    this.initialCategoryKey,
    this.initialPaymentMethodId,
  });

  final String familyId;
  final ExpensesPageState host;
  final DateTime? initialMonthStart;
  final String? initialCategoryKey;
  final String? initialPaymentMethodId;

  @override
  State<ExpenseMovementsPage> createState() => _ExpenseMovementsPageState();
}

class _ExpenseMovementsPageState extends State<ExpenseMovementsPage> {
  late DateTime _monthStart;
  String? _categoryKey;
  String? _paymentMethodId;
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final initial = widget.initialMonthStart;
    _monthStart = DateTime(
      initial?.year ?? now.year,
      initial?.month ?? now.month,
      1,
    );
    _categoryKey = widget.initialCategoryKey;
    _paymentMethodId = widget.initialPaymentMethodId;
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

  Future<void> _pickMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _monthStart,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(2100, 12, 31),
      helpText: 'Elegí el mes',
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _monthStart = DateTime(picked.year, picked.month, 1);
    });
  }

  void _shiftMonth(int delta) {
    setState(() {
      _monthStart = DateTime(_monthStart.year, _monthStart.month + delta, 1);
    });
  }

  bool _matchesSearch(
    Map<String, dynamic> data,
    Map<String, Map<String, dynamic>> pmById,
  ) {
    if (_searchQuery.isEmpty) {
      return true;
    }
    final haystacks = <String>[
      data['merchant'] as String? ?? '',
      data['note'] as String? ?? '',
      data['categoryKey'] as String? ?? '',
    ];
    final categoryKey = data['categoryKey'] as String? ?? 'other';
    for (final c in kExpenseCategories) {
      if (c.key == categoryKey) {
        haystacks.add(c.label);
        break;
      }
    }
    final pmId = data['paymentMethodId'] as String?;
    if (pmId != null && pmById.containsKey(pmId)) {
      haystacks.add(pmById[pmId]!['name'] as String? ?? '');
    }
    return haystacks.any((s) => s.toLowerCase().contains(_searchQuery));
  }

  @override
  Widget build(BuildContext context) {
    final familyId = widget.familyId;
    final monthWindow = expenseMonthWindowForMonth(
      _monthStart.year,
      _monthStart.month,
    );
    final monthStartTs = Timestamp.fromDate(monthWindow.startInclusive);
    final monthEndTs = Timestamp.fromDate(monthWindow.endExclusive);
    final familyRef = FirebaseFirestore.instance
        .collection('families')
        .doc(familyId);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Movimientos'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Buscar comercio, nota, categoría…',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchQuery.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Limpiar',
                        onPressed: () {
                          _searchController.clear();
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                isDense: true,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Mes anterior',
                  onPressed: () => _shiftMonth(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickMonth,
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: Text(ExpensesPageState.monthLabel(_monthStart)),
                  ),
                ),
                IconButton(
                  tooltip: 'Mes siguiente',
                  onPressed: () => _shiftMonth(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: DropdownButtonFormField<String?>(
              key: ValueKey<String>('mov-cat-${_categoryKey ?? 'all'}'),
              initialValue: _categoryKey,
              decoration: const InputDecoration(
                labelText: 'Categoría',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Todas'),
                ),
                ...kExpenseCategories.map(
                  (c) => DropdownMenuItem<String?>(
                    value: c.key,
                    child: Text(c.label),
                  ),
                ),
              ],
              onChanged: (value) => setState(() => _categoryKey = value),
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
                  stream: familyRef.collection('paymentMethods').snapshots(),
                  builder: (context, pmSnap) {
                    final pmDocs = sortPaymentMethods(
                      pmSnap.data?.docs ??
                          const <QueryDocumentSnapshot<Map<String, dynamic>>>[],
                      typeOf: (d) =>
                          d.data()['type'] as String? ??
                          PaymentMethodTypes.other,
                      nameOf: (d) => d.data()['name'] as String? ?? '',
                    );
                    final pmById = <String, Map<String, dynamic>>{
                      for (final d in pmDocs) d.id: d.data(),
                    };
                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                          child: DropdownButtonFormField<String?>(
                            key: ValueKey<String>(
                              'mov-pm-${_paymentMethodId ?? 'all'}',
                            ),
                            initialValue:
                                pmById.containsKey(_paymentMethodId)
                                ? _paymentMethodId
                                : null,
                            decoration: const InputDecoration(
                              labelText: 'Método de pago',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('Todos'),
                              ),
                              ...pmDocs.map((d) {
                                final m = d.data();
                                final name = m['name'] as String? ?? '—';
                                final type = PaymentMethodTypes.label(
                                  m['type'] as String? ??
                                      PaymentMethodTypes.other,
                                );
                                return DropdownMenuItem<String?>(
                                  value: d.id,
                                  child: Text('$name · $type'),
                                );
                              }),
                            ],
                            onChanged: (value) =>
                                setState(() => _paymentMethodId = value),
                          ),
                        ),
                        Expanded(
                          child: StreamBuilder<
                            QuerySnapshot<Map<String, dynamic>>
                          >(
                            stream: familyRef
                                .collection('expenses')
                                .where(
                                  'occurredAt',
                                  isGreaterThanOrEqualTo: monthStartTs,
                                )
                                .where(
                                  'occurredAt',
                                  isLessThan: monthEndTs,
                                )
                                .orderBy('occurredAt', descending: true)
                                .snapshots(),
                            builder: (context, snap) {
                              if (snap.connectionState ==
                                  ConnectionState.waiting) {
                                return const Center(
                                  child: CircularProgressIndicator(),
                                );
                              }
                              if (snap.hasError) {
                                return const Center(
                                  child: Text(
                                    'No se pudieron cargar los gastos.',
                                  ),
                                );
                              }
                              final filtered = (snap.data?.docs ?? const [])
                                  .where((doc) {
                                    final data = doc.data();
                                    if ((data['status'] as String?) ==
                                        ExpenseLifecycle.cancelled) {
                                      return false;
                                    }
                                    final categoryKey =
                                        data['categoryKey'] as String? ??
                                        'other';
                                    if (_categoryKey != null &&
                                        categoryKey != _categoryKey) {
                                      return false;
                                    }
                                    if (_paymentMethodId != null &&
                                        (data['paymentMethodId'] as String?) !=
                                            _paymentMethodId) {
                                      return false;
                                    }
                                    return _matchesSearch(data, pmById);
                                  })
                                  .toList();

                        if (filtered.isEmpty) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                'Sin movimientos con estos filtros.',
                                style: Theme.of(context).textTheme.bodyLarge
                                    ?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          );
                        }

                        return ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                          itemCount: filtered.length + 1,
                          itemBuilder: (context, index) {
                            if (index == 0) {
                              return Padding(
                                padding: const EdgeInsets.only(
                                  bottom: 10,
                                  top: 4,
                                ),
                                child: Text(
                                  '${filtered.length} movimiento'
                                  '${filtered.length == 1 ? '' : 's'}',
                                  style: Theme.of(context).textTheme.labelLarge
                                      ?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                ),
                              );
                            }
                            final doc = filtered[index - 1];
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
                            final accent = expenseCategoryAccent(
                              scheme,
                              category.colorIndex,
                            );
                            final merchant = data['merchant'] as String?;
                            final note = data['note'] as String?;
                            final occurredAt =
                                (data['occurredAt'] as Timestamp?)?.toDate();
                            final pmId = data['paymentMethodId'] as String?;
                            String pmLine = '';
                            if (pmId != null && pmById.containsKey(pmId)) {
                              final pm = pmById[pmId]!;
                              final pn = pm['name'] as String? ?? '—';
                              final pt = PaymentMethodTypes.label(
                                pm['type'] as String? ??
                                    PaymentMethodTypes.other,
                              );
                              pmLine = '\n$pn ($pt)';
                            } else if (pmId != null) {
                              pmLine = '\nMétodo desconocido';
                            }

                            final sub = StringBuffer()
                              ..write(
                                '${category.label} • ${_formatExpenseDate(occurredAt ?? DateTime.now())}',
                              )
                              ..write(
                                ' • ${formatMoney(amount, currency, Localizations.localeOf(context))}',
                              );
                            final iIdx = data['installmentIndex'] as int?;
                            final iTot = data['installmentTotal'] as int?;
                            if (iIdx != null && iTot != null) {
                              sub.write(' · Cuota $iIdx/$iTot');
                            }
                            sub.write(pmLine);
                            if (note != null && note.trim().isNotEmpty) {
                              sub.write('\n${note.trim()}');
                            }

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: CozyCard(
                                color: scheme.surfaceContainerLowest,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 4,
                                ),
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: accent.withValues(
                                      alpha: 0.14,
                                    ),
                                    child: Icon(category.icon, color: accent),
                                  ),
                                  title: Text(
                                    merchant != null &&
                                            merchant.trim().isNotEmpty
                                        ? merchant.trim()
                                        : category.label,
                                  ),
                                  subtitle: Text(sub.toString()),
                                  isThreeLine:
                                      sub.toString().split('\n').length >= 3,
                                  trailing: PopupMenuButton<String>(
                                    onSelected: (action) async {
                                      if (action == 'edit') {
                                        await widget.host.upsertExpense(
                                          context: context,
                                          familyId: familyId,
                                          expenseId: doc.id,
                                          initialData: data,
                                        );
                                      } else if (action == 'delete') {
                                        await widget.host.deleteExpense(
                                          context,
                                          familyId,
                                          doc.id,
                                        );
                                      }
                                    },
                                    itemBuilder: (context) => const [
                                      PopupMenuItem(
                                        value: 'edit',
                                        child: Text('Editar'),
                                      ),
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Eliminar'),
                                      ),
                                    ],
                                  ),
                                  onTap: () async {
                                    await widget.host.upsertExpense(
                                      context: context,
                                      familyId: familyId,
                                      expenseId: doc.id,
                                      initialData: data,
                                    );
                                  },
                                ),
                              ),
                            );
                          },
                        );
                            },
                          ),
                        ),
                      ],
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

String _formatExpenseDate(DateTime value) {
  final dd = value.day.toString().padLeft(2, '0');
  final mm = value.month.toString().padLeft(2, '0');
  final yyyy = value.year.toString();
  return '$dd/$mm/$yyyy';
}
