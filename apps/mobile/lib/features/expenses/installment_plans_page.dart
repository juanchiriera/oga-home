import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:oga/design_system/design_system.dart';
import 'package:oga/features/expenses/expense_categories.dart';
import 'package:oga/features/expenses/expense_installments.dart';
import 'package:oga/features/expenses/expense_money.dart';
import 'package:oga/features/expenses/expenses_page.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Listado de planes en cuotas con búsqueda.
class InstallmentPlansPage extends StatefulWidget {
  const InstallmentPlansPage({
    super.key,
    required this.familyId,
    required this.host,
    this.viewedMonthStart,
  });

  final String familyId;
  final ExpensesPageState host;
  final DateTime? viewedMonthStart;

  @override
  State<InstallmentPlansPage> createState() => _InstallmentPlansPageState();
}

class _InstallmentPlansPageState extends State<InstallmentPlansPage> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  bool _onlyActive = true;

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

  String _planTitle(Map<String, dynamic> t) {
    final merchant = t['merchant'] as String?;
    final note = t['note'] as String?;
    if (merchant != null && merchant.trim().isNotEmpty) {
      return merchant.trim();
    }
    if (note != null && note.trim().isNotEmpty) {
      return note.trim();
    }
    return 'Plan en cuotas';
  }

  bool _matches(Map<String, dynamic> t) {
    if (_onlyActive && (t['active'] as bool? ?? false) != true) {
      return false;
    }
    if (_searchQuery.isEmpty) {
      return true;
    }
    final haystacks = <String>[
      t['merchant'] as String? ?? '',
      t['note'] as String? ?? '',
      t['categoryKey'] as String? ?? '',
      t['startPeriodKey'] as String? ?? '',
    ];
    final categoryKey = t['categoryKey'] as String? ?? '';
    for (final c in kExpenseCategories) {
      if (c.key == categoryKey) {
        haystacks.add(c.label);
        break;
      }
    }
    return haystacks.any((s) => s.toLowerCase().contains(_searchQuery));
  }

  @override
  Widget build(BuildContext context) {
    final familyId = widget.familyId;
    final familyRef = FirebaseFirestore.instance
        .collection('families')
        .doc(familyId);
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final scheme = Theme.of(context).colorScheme;
    final hPad = kSanctuaryScreenPadding(context);
    final viewed = widget.viewedMonthStart;
    final viewedKey = viewed == null
        ? null
        : expensePeriodKey(viewed.year, viewed.month);

    return Scaffold(
      appBar: sanctuaryAppBar(
        context,
        title: 'Planes en cuotas',
        actions: [
          IconButton(
            tooltip: 'Nuevo plan',
            onPressed: () =>
                widget.host.createInstallmentPlan(context: context),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(hPad.left, 8, hPad.right, 0),
            child: SearchBar(
              controller: _searchController,
              hintText: 'Buscar comercio, nota, categoría…',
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
          SwitchListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: hPad.left),
            title: const Text('Solo planes activos'),
            value: _onlyActive,
            onChanged: (v) => setState(() => _onlyActive = v),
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
                      .collection('recurringTemplates')
                      .where('type', isEqualTo: 'installment')
                      .snapshots(),
                  builder: (context, tplSnap) {
                    if (tplSnap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (tplSnap.hasError) {
                      return const Center(
                        child: Text('No se pudieron cargar los planes.'),
                      );
                    }
                    final docs = (tplSnap.data?.docs ?? const [])
                        .where((d) => _matches(d.data()))
                        .toList();
                    docs.sort((a, b) {
                      final aActive = a.data()['active'] as bool? ?? false;
                      final bActive = b.data()['active'] as bool? ?? false;
                      if (aActive != bActive) {
                        return aActive ? -1 : 1;
                      }
                      return _planTitle(a.data()).toLowerCase().compareTo(
                        _planTitle(b.data()).toLowerCase(),
                      );
                    });

                    if (docs.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: EdgeInsets.all(hPad.left + 8),
                          child: Text(
                            _onlyActive
                                ? 'No hay planes activos.'
                                : 'No hay planes en cuotas.',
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
                        final t = doc.data();
                        final active = t['active'] as bool? ?? false;
                        final amount = (t['amount'] as num?)?.toDouble() ?? 0;
                        final total = t['totalInstallments'] as int?;
                        final currency = normalizeCurrency(
                          t['currency'] as String?,
                          fallback: baseCurrency,
                        );
                        final startParsed = parsePeriodKey(
                          t['startPeriodKey'] as String?,
                        );
                        final startLabel = startParsed == null
                            ? null
                            : ExpensesPageState.monthLabel(
                                DateTime(
                                  startParsed.year,
                                  startParsed.month,
                                  1,
                                ),
                              );
                        final summary = total == null
                            ? formatMoney(
                                amount,
                                currency,
                                Localizations.localeOf(context),
                              )
                            : '$total × ${formatMoney(amount, currency, Localizations.localeOf(context))}'
                                  '${startLabel != null ? ' · desde $startLabel' : ''}';

                        return StreamBuilder<
                          QuerySnapshot<Map<String, dynamic>>
                        >(
                          stream: viewedKey == null
                              ? null
                              : familyRef
                                    .collection('expenses')
                                    .where(
                                      'recurringTemplateId',
                                      isEqualTo: doc.id,
                                    )
                                    .where(
                                      'recurringPeriodKey',
                                      isEqualTo: viewedKey,
                                    )
                                    .limit(1)
                                    .snapshots(),
                          builder: (context, expSnap) {
                            int? viewedIndex;
                            final expDoc = expSnap.data?.docs.firstOrNull;
                            if (expDoc != null) {
                              viewedIndex =
                                  expDoc.data()['installmentIndex'] as int?;
                            }
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                _planTitle(t),
                                style: context.emphasizedTextTheme.titleMedium,
                              ),
                              subtitle: Text(
                                [
                                  summary,
                                  if (viewedIndex != null && total != null)
                                    'En ${ExpensesPageState.monthLabel(viewed!)}: cuota $viewedIndex/$total',
                                  if (!active) 'Inactivo',
                                ].join('\n'),
                              ),
                              trailing: active && uid != null
                                  ? TextButton(
                                      onPressed: () =>
                                          widget.host.stopInstallmentPlan(
                                            context: context,
                                            familyId: familyId,
                                            templateRef: doc.reference,
                                          ),
                                      child: const Text('Detener'),
                                    )
                                  : null,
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
