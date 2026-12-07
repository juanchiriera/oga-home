import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:oga/design_system/design_system.dart';
import 'package:oga/features/expenses/expense_money.dart';
import 'package:oga/features/expenses/expense_scheduled.dart';
import 'package:oga/features/expenses/expenses_page.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Listado de gastos programados (débito fijo mensual).
class ScheduledPlansPage extends StatefulWidget {
  const ScheduledPlansPage({
    super.key,
    required this.familyId,
    required this.host,
  });

  final String familyId;
  final ExpensesPageState host;

  @override
  State<ScheduledPlansPage> createState() => _ScheduledPlansPageState();
}

class _ScheduledPlansPageState extends State<ScheduledPlansPage> {
  bool _onlyActive = true;

  @override
  Widget build(BuildContext context) {
    final familyId = widget.familyId;
    final familyRef = FirebaseFirestore.instance
        .collection('families')
        .doc(familyId);
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gastos programados'),
        actions: [
          IconButton(
            tooltip: 'Nuevo programado',
            onPressed: () =>
                widget.host.createScheduledExpense(context: context),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            title: const Text('Solo activos'),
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
                      .where('type', isEqualTo: 'fixed_monthly')
                      .snapshots(),
                  builder: (context, tplSnap) {
                    if (tplSnap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (tplSnap.hasError) {
                      return const Center(
                        child: Text('No se pudieron cargar los programados.'),
                      );
                    }
                    final docs = (tplSnap.data?.docs ?? const [])
                        .where((d) {
                          final t = d.data();
                          // Solo los que tienen día fijo (gastos programados UI).
                          final day = t['dayOfMonth'];
                          if (day is! int && day is! num) {
                            return false;
                          }
                          if (_onlyActive &&
                              (t['active'] as bool? ?? false) != true) {
                            return false;
                          }
                          return true;
                        })
                        .toList();
                    docs.sort((a, b) {
                      final aActive = a.data()['active'] as bool? ?? false;
                      final bActive = b.data()['active'] as bool? ?? false;
                      if (aActive != bActive) {
                        return aActive ? -1 : 1;
                      }
                      return scheduledPlanTitle(a.data())
                          .toLowerCase()
                          .compareTo(
                            scheduledPlanTitle(b.data()).toLowerCase(),
                          );
                    });

                    if (docs.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            _onlyActive
                                ? 'No hay gastos programados activos.'
                                : 'No hay gastos programados.',
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(color: scheme.onSurfaceVariant),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      itemCount: docs.length,
                      itemBuilder: (context, index) {
                        final doc = docs[index];
                        final t = doc.data();
                        final active = t['active'] as bool? ?? false;
                        final amountPending =
                            t['amountPending'] as bool? ?? false;
                        final amount =
                            (t['amount'] as num?)?.toDouble() ?? 0;
                        final dayRaw = t['dayOfMonth'];
                        final day = dayRaw is int
                            ? dayRaw
                            : (dayRaw as num).toInt();
                        final currency = normalizeCurrency(
                          t['currency'] as String?,
                          fallback: baseCurrency,
                        );
                        final amountLabel = amountPending
                            ? 'Monto a cargar cada mes'
                            : formatMoney(
                                amount,
                                currency,
                                Localizations.localeOf(context),
                              );

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: CozyCard(
                            color: scheme.surfaceContainer,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 4,
                            ),
                            child: ListTile(
                              title: Text(
                                scheduledPlanTitle(t),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                [
                                  'Día $day · $amountLabel',
                                  if (!active) 'Inactivo',
                                ].join('\n'),
                              ),
                              trailing: active && uid != null
                                  ? TextButton(
                                      onPressed: () =>
                                          widget.host.stopScheduledExpense(
                                        context: context,
                                        templateRef: doc.reference,
                                      ),
                                      child: const Text('Detener'),
                                    )
                                  : null,
                            ),
                          ),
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
