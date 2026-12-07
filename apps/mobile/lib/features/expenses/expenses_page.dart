import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:oga/design_system/design_system.dart';
import 'package:oga/features/expenses/expense_categories.dart';
import 'package:oga/features/expenses/expense_import_flow.dart';
import 'package:oga/features/expenses/expense_installments.dart';
import 'package:oga/features/expenses/expense_lifecycle.dart';
import 'package:oga/features/expenses/expense_month_window.dart';
import 'package:oga/features/expenses/expense_money.dart';
import 'package:oga/features/expenses/expense_movements_page.dart';
import 'package:oga/features/expenses/expense_scheduled.dart';
import 'package:oga/features/expenses/installment_plans_page.dart';
import 'package:oga/features/expenses/payment_method_detail_page.dart';
import 'package:oga/features/expenses/payment_methods_page.dart';
import 'package:oga/features/expenses/scheduled_plans_page.dart';
import 'package:oga/features/profile/account_preferences.dart';
import 'package:oga/services/functions_region.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Lets the current frame finish layout and semantics after a route or sheet
/// closes, before Firestore streams rebuild large scrollables. Avoids rare
/// `!semantics.parentDataDirty` crashes when a dialog returns and listeners
/// update the tree in the same frame (e.g. gasto puntual → Guardar).
Future<void> _deferUntilAfterRouteTransitionFrames() async {
  await WidgetsBinding.instance.endOfFrame;
}

/// Diálogo para cargar el monto de un gasto programado con `amountPending`.
Future<void> fillScheduledExpenseAmountDialog({
  required BuildContext context,
  required String familyId,
  required DocumentReference<Map<String, dynamic>> templateRef,
  required Map<String, dynamic> template,
  required String periodKey,
}) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) {
    return;
  }

  final familyDoc = await FirebaseFirestore.instance
      .collection('families')
      .doc(familyId)
      .get();
  final baseCurrency = normalizeCurrency(
    familyDoc.data()?['baseCurrency'] as String?,
    fallback: 'ARS',
  );
  final userDoc = await FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .get();
  if (!context.mounted) {
    return;
  }
  final availableCurrencies = accountExpenseCurrenciesFromUserData(
    userDoc.data(),
    Localizations.localeOf(context),
    includeCurrency: template['currency'] as String?,
  );
  var selectedCurrency = normalizeCurrency(
    template['currency'] as String?,
    fallback: availableCurrencies.first,
  );
  if (!availableCurrencies.contains(selectedCurrency)) {
    selectedCurrency = availableCurrencies.first;
  }

  final amountController = TextEditingController();
  final title = scheduledPlanTitle(template);

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) {
        return AlertDialog(
          title: Text('Monto · $title'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Cargá el monto de ${ExpensesPageState.monthLabel(expensePeriodStart(periodKey))}.',
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountController,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Monto *',
                  helperText: 'Moneda del hogar: $baseCurrency',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey<String>('fill-sch-$selectedCurrency'),
                initialValue: selectedCurrency,
                decoration: const InputDecoration(labelText: 'Moneda *'),
                items: availableCurrencies
                    .map(
                      (c) => DropdownMenuItem<String>(
                        value: c,
                        child: Text(c),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    setLocal(() => selectedCurrency = v);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Guardar'),
            ),
          ],
        );
      },
    ),
  );
  if (ok != true || !context.mounted) {
    return;
  }

  final rawAmount = parseMoneyInput(
    amountController.text,
    Localizations.localeOf(context),
  );
  if (rawAmount == null || rawAmount <= 0) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ingresá un monto válido mayor a 0.')),
    );
    return;
  }

  final dayRaw = template['dayOfMonth'];
  final dayOfMonth = dayRaw is int
      ? dayRaw
      : (dayRaw is num ? dayRaw.toInt() : 1);
  final parsed = parsePeriodKey(periodKey);
  if (parsed == null) {
    return;
  }
  final occurredAt = scheduledOccurredAt(
    parsed.year,
    parsed.month,
    dayOfMonth,
  );

  final paymentMethodId = template['paymentMethodId'] as String? ?? '';
  String mType = PaymentMethodTypes.other;
  if (paymentMethodId.isNotEmpty) {
    final pm = await FirebaseFirestore.instance
        .collection('families')
        .doc(familyId)
        .collection('paymentMethods')
        .doc(paymentMethodId)
        .get();
    mType = pm.data()?['type'] as String? ?? PaymentMethodTypes.other;
  }
  final status = ExpenseLifecycle.statusForPaymentMethodType(mType);

  final expenseRef = FirebaseFirestore.instance
      .collection('families')
      .doc(familyId)
      .collection('expenses')
      .doc(scheduledExpenseId(templateRef.id, periodKey));

  final payload = <String, dynamic>{
    'amount': rawAmount,
    'currency': selectedCurrency,
    'categoryKey': template['categoryKey'] as String? ?? 'other',
    'occurredAt': Timestamp.fromDate(occurredAt),
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
    'createdBy': uid,
    'status': status,
    'recurringTemplateId': templateRef.id,
    'recurringPeriodKey': periodKey,
  };
  if (paymentMethodId.isNotEmpty) {
    payload['paymentMethodId'] = paymentMethodId;
  }
  final merchant = template['merchant'] as String?;
  if (merchant != null && merchant.trim().isNotEmpty) {
    payload['merchant'] = merchant.trim();
  }
  final note = template['note'] as String?;
  if (note != null && note.trim().isNotEmpty) {
    payload['note'] = note.trim();
  }

  await expenseRef.set(payload);

  if (!context.mounted) {
    return;
  }
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Monto cargado para $title.')),
  );
}

List<String> accountExpenseCurrenciesFromUserData(
  Map<String, dynamic>? userData,
  Locale locale, {
  String? includeCurrency,
}) {
  final rawCurrencyCodes = userData?['currencyCodes'];
  final configuredCurrencies = rawCurrencyCodes is Iterable
      ? rawCurrencyCodes
      : defaultCurrenciesForLocale(locale);
  return normalizeAccountCurrencies([
    ...configuredCurrencies,
    ?includeCurrency,
  ], fallbackLocale: locale);
}

class ExpensesPage extends StatefulWidget {
  const ExpensesPage({super.key, this.isActive = true});

  /// When false, the page is built but not the visible tab ([IndexedStack] in
  /// [MainShell]). Used to avoid refetching/listeners tied to "being on Gastos".
  final bool isActive;

  @override
  State<ExpensesPage> createState() => ExpensesPageState();
}

class ExpensesPageState extends State<ExpensesPage> {
  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(body: Center(child: Text('Sin sesión')));
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: sanctuaryAppBar(
        context,
        actions: [
          TextButton.icon(
            onPressed: () => launchExpenseImportFlow(context),
            icon: const Icon(Icons.document_scanner_outlined, size: 20),
            label: const Text('Escanear ticket'),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.secondary,
            ),
          ),
        ],
      ),
      body: SanctuaryScrollUnderAppBarFade(
        child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .snapshots(),
          builder: (context, userSnap) {
            if (userSnap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (userSnap.hasError) {
              return _ErrorState(
                onRetry: () => setState(() {}),
                message: 'No se pudo cargar el hogar activo.',
              );
            }
            final familyId =
                userSnap.data?.data()?['activeFamilyId'] as String?;
            if (familyId == null || familyId.isEmpty) {
              return const Center(
                child: Text('Creá o elegí un hogar para registrar gastos.'),
              );
            }
            return _ExpensesContent(
              familyId: familyId,
              isActive: widget.isActive,
            );
          },
        ),
      ),
      floatingActionButton: Padding(
        padding: EdgeInsets.only(
          bottom: 72 + MediaQuery.paddingOf(context).bottom,
        ),
        child: FloatingActionButton.extended(
          onPressed: () => _pickExpenseCreationFlow(context),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Agregar gasto'),
        ),
      ),
    );
  }

  Future<void> _pickExpenseCreationFlow(BuildContext context) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: const Text('Gasto puntual'),
              onTap: () => Navigator.pop(ctx, 'single'),
            ),
            ListTile(
              leading: const Icon(Icons.event_repeat_outlined),
              title: const Text('Gasto programado'),
              subtitle: const Text(
                'Débito fijo mensual; podés cargar el monto cuando se sepa',
              ),
              onTap: () => Navigator.pop(ctx, 'scheduled'),
            ),
            ListTile(
              leading: const Icon(Icons.calendar_view_month_outlined),
              title: const Text('Plan en cuotas'),
              subtitle: const Text(
                'Se genera un gasto por mes hasta completar las cuotas',
              ),
              onTap: () => Navigator.pop(ctx, 'installment'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) {
      return;
    }
    if (choice == 'installment') {
      await _deferUntilAfterRouteTransitionFrames();
      if (!context.mounted) {
        return;
      }
      await createInstallmentPlan(context: context);
    } else if (choice == 'scheduled') {
      await _deferUntilAfterRouteTransitionFrames();
      if (!context.mounted) {
        return;
      }
      await createScheduledExpense(context: context);
    } else if (choice == 'single') {
      await _deferUntilAfterRouteTransitionFrames();
      if (!context.mounted) {
        return;
      }
      await upsertExpense(context: context);
    }
  }

  Future<void> createInstallmentPlan({required BuildContext context}) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return;
    }

    var familyId = '';
    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .get();
    familyId = userDoc.data()?['activeFamilyId'] as String? ?? '';
    if (familyId.isEmpty || !context.mounted) {
      return;
    }
    final lastUsedPaymentMethodId =
        userDoc.data()?['lastUsedPaymentMethodId'] as String?;
    final userData = userDoc.data();

    final pmCol = FirebaseFirestore.instance
        .collection('families')
        .doc(familyId)
        .collection('paymentMethods');
    final familyDoc = await FirebaseFirestore.instance
        .collection('families')
        .doc(familyId)
        .get();
    final baseCurrency = normalizeCurrency(
      familyDoc.data()?['baseCurrency'] as String?,
      fallback: 'ARS',
    );
    var methodDocs = _orderedPaymentMethodDocs(await pmCol.get());
    while (methodDocs.isEmpty) {
      if (!context.mounted) {
        return;
      }
      final add = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Métodos de pago'),
          content: const Text(
            'Para un plan en cuotas necesitás al menos un método de pago.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Agregar método'),
            ),
          ],
        ),
      );
      if (add != true) {
        return;
      }
      if (!context.mounted) {
        return;
      }
      await upsertPaymentMethod(
        context: context,
        familyId: familyId,
        methodId: null,
      );
      if (!context.mounted) {
        return;
      }
      methodDocs = _orderedPaymentMethodDocs(await pmCol.get());
    }

    if (!context.mounted) {
      return;
    }

    final installmentsController = TextEditingController(text: '12');
    final amountController = TextEditingController();
    final merchantController = TextEditingController();
    final noteController = TextEditingController();
    var useTotalAmount = false;
    var selectedCategory = kExpenseCategories.first.key;
    var firstMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
    final availableCurrencies = accountExpenseCurrenciesFromUserData(
      userData,
      Localizations.localeOf(context),
    );
    var selectedCurrency = availableCurrencies.first;
    final pmIds = methodDocs.map((d) => d.id).toSet();
    var selectedPaymentMethodId = _defaultPaymentMethodId(
      methodDocs,
      preferredId: lastUsedPaymentMethodId,
    )!;

    double round2(double x) => (x * 100).round() / 100;

    String previewLine() {
      final n = int.tryParse(installmentsController.text.trim());
      final raw = parseMoneyInput(
        amountController.text,
        Localizations.localeOf(context),
      );
      if (n == null || n < 2 || raw == null || raw <= 0) {
        return 'Indicá cuotas y monto para ver la vista previa.';
      }
      final per = useTotalAmount ? round2(raw / n) : round2(raw);
      final label = monthLabel(firstMonth);
      return '$n × ${formatMoney(per, selectedCurrency, Localizations.localeOf(context))} desde $label';
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          return AlertDialog(
            title: const Text('Plan en cuotas'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: installmentsController,
                    keyboardType: const TextInputType.numberWithOptions(
                      signed: false,
                    ),
                    onChanged: (_) => setLocal(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Cantidad de cuotas *',
                      hintText: 'Ej. 12',
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(
                        value: false,
                        label: Text('Monto por cuota'),
                      ),
                      ButtonSegment(value: true, label: Text('Monto total')),
                    ],
                    selected: {useTotalAmount},
                    onSelectionChanged: (Set<bool> s) {
                      if (s.isEmpty) {
                        return;
                      }
                      setLocal(() => useTotalAmount = s.first);
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setLocal(() {}),
                    decoration: InputDecoration(
                      labelText: useTotalAmount
                          ? 'Monto total *'
                          : 'Monto por cuota *',
                      helperText: 'Moneda del hogar: $baseCurrency',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey<String>('inst-currency-$selectedCurrency'),
                    initialValue: selectedCurrency,
                    decoration: const InputDecoration(labelText: 'Moneda *'),
                    items: availableCurrencies
                        .map(
                          (currency) => DropdownMenuItem<String>(
                            value: currency,
                            child: Text(currency),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setLocal(() => selectedCurrency = value);
                      }
                    },
                  ),
                  if (useTotalAmount)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'El monto por cuota se reparte en partes iguales '
                        'redondeando a 2 decimales; puede haber diferencia de '
                        'centavos con el total.',
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: merchantController,
                    decoration: const InputDecoration(
                      labelText: 'Comercio (opcional)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Nota (opcional)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey<String>('inst-cat-$selectedCategory'),
                    initialValue: selectedCategory,
                    decoration: const InputDecoration(labelText: 'Categoría *'),
                    items: kExpenseCategories
                        .map(
                          (c) => DropdownMenuItem<String>(
                            value: c.key,
                            child: Text(c.label),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setLocal(() => selectedCategory = v);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey<String>('inst-pm-$selectedPaymentMethodId'),
                    initialValue: selectedPaymentMethodId,
                    decoration: const InputDecoration(
                      labelText: 'Método de pago *',
                    ),
                    items: methodDocs.map((d) {
                      final m = d.data();
                      final t =
                          m['type'] as String? ?? PaymentMethodTypes.other;
                      final n = m['name'] as String? ?? '—';
                      return DropdownMenuItem<String>(
                        value: d.id,
                        child: Text('$n · ${PaymentMethodTypes.label(t)}'),
                      );
                    }).toList(),
                    onChanged: (v) {
                      if (v != null && pmIds.contains(v)) {
                        setLocal(() => selectedPaymentMethodId = v);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Primer mes con cuota *'),
                    subtitle: Text(monthLabel(firstMonth)),
                    trailing: const Icon(Icons.calendar_today_outlined),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: firstMonth,
                        firstDate: DateTime(
                          DateTime.now().year,
                          DateTime.now().month,
                          1,
                        ),
                        lastDate: DateTime(2100),
                        helpText: 'Mes del primer cargo',
                      );
                      if (picked != null) {
                        setLocal(
                          () => firstMonth = DateTime(
                            picked.year,
                            picked.month,
                            1,
                          ),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    previewLine(),
                    style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: Theme.of(ctx).colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Crear plan'),
              ),
            ],
          );
        },
      ),
    );

    if (ok != true || !context.mounted) {
      return;
    }
    await _deferUntilAfterRouteTransitionFrames();
    if (!context.mounted) {
      return;
    }

    final nRaw = int.tryParse(installmentsController.text.trim());
    if (nRaw == null || nRaw < 2 || nRaw > 240) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Indicá entre 2 y 240 cuotas.')),
      );
      return;
    }
    final n = nRaw;

    final rawAmount = parseMoneyInput(
      amountController.text,
      Localizations.localeOf(context),
    );
    if (rawAmount == null || rawAmount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresá un monto válido mayor a 0.')),
      );
      return;
    }

    final perCuota = useTotalAmount ? round2(rawAmount / n) : round2(rawAmount);
    if (perCuota <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El monto por cuota no es válido.')),
      );
      return;
    }

    final startPeriodKey = expensePeriodKey(firstMonth.year, firstMonth.month);
    final methodDoc = methodDocs.firstWhere(
      (d) => d.id == selectedPaymentMethodId,
    );
    final mType =
        methodDoc.data()['type'] as String? ?? PaymentMethodTypes.other;
    final lifeStatus = ExpenseLifecycle.statusForPaymentMethodType(mType);

    final now = FieldValue.serverTimestamp();
    final payload = <String, dynamic>{
      'active': true,
      'amount': perCuota,
      'currency': selectedCurrency,
      'categoryKey': selectedCategory,
      'type': 'installment',
      'generationDay': 'month_start',
      'totalInstallments': n,
      'currentInstallment': 1,
      'startPeriodKey': startPeriodKey,
      'createdAt': now,
      'updatedAt': now,
      'createdBy': uid,
      'paymentMethodId': selectedPaymentMethodId,
    };
    final mer = merchantController.text.trim();
    if (mer.isNotEmpty) {
      payload['merchant'] = mer;
    }
    final nt = noteController.text.trim();
    if (nt.isNotEmpty) {
      payload['note'] = nt;
    }

    final familyRef = FirebaseFirestore.instance
        .collection('families')
        .doc(familyId);
    final templateRef = familyRef.collection('recurringTemplates').doc();
    await templateRef.set(payload);
    await _materializeInstallmentExpenses(
      familyId: familyId,
      templateId: templateRef.id,
      amount: perCuota,
      currency: selectedCurrency,
      categoryKey: selectedCategory,
      paymentMethodId: selectedPaymentMethodId,
      status: lifeStatus,
      merchant: mer.isEmpty ? null : mer,
      note: nt.isEmpty ? null : nt,
      startPeriodKey: startPeriodKey,
      totalInstallments: n,
      createdBy: uid,
    );
    await _rememberLastUsedPaymentMethod(uid, selectedPaymentMethodId);

    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Plan creado: $n cuotas cargadas desde ${monthLabel(firstMonth)}.',
        ),
      ),
    );
  }

  Future<void> _materializeInstallmentExpenses({
    required String familyId,
    required String templateId,
    required double amount,
    required String currency,
    required String categoryKey,
    required String paymentMethodId,
    required String status,
    required String? merchant,
    required String? note,
    required String startPeriodKey,
    required int totalInstallments,
    required String createdBy,
  }) async {
    final start = parsePeriodKey(startPeriodKey);
    if (start == null) {
      return;
    }
    final periods = installmentPeriodKeys(
      startYear: start.year,
      startMonth: start.month,
      count: totalInstallments,
    );
    final expensesCol = FirebaseFirestore.instance
        .collection('families')
        .doc(familyId)
        .collection('expenses');
    final existingSnap = await expensesCol
        .where('recurringTemplateId', isEqualTo: templateId)
        .get();
    final coveredPeriods = <String>{};
    for (final doc in existingSnap.docs) {
      final key = doc.data()['recurringPeriodKey'] as String?;
      if (key != null && key.isNotEmpty) {
        coveredPeriods.add(key);
      }
      // También cubrir ids deterministas aunque falte el campo.
      for (final period in periods) {
        if (doc.id == installmentExpenseId(templateId, period)) {
          coveredPeriods.add(period);
        }
      }
    }

    final missing = <int>[];
    for (var i = 0; i < periods.length; i++) {
      if (!coveredPeriods.contains(periods[i])) {
        missing.add(i);
      }
    }
    if (missing.isEmpty) {
      return;
    }

    const chunk = 400;
    for (var offset = 0; offset < missing.length; offset += chunk) {
      final batch = FirebaseFirestore.instance.batch();
      final end = (offset + chunk).clamp(0, missing.length);
      for (var j = offset; j < end; j++) {
        final i = missing[j];
        final periodKey = periods[i];
        final index = i + 1;
        final ref = expensesCol.doc(installmentExpenseId(templateId, periodKey));
        final payload = <String, dynamic>{
          'amount': amount,
          'currency': currency,
          'categoryKey': categoryKey,
          'occurredAt': Timestamp.fromDate(expensePeriodStart(periodKey)),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'createdBy': createdBy,
          'paymentMethodId': paymentMethodId,
          'status': status,
          'recurringTemplateId': templateId,
          'recurringPeriodKey': periodKey,
          'installmentIndex': index,
          'installmentTotal': totalInstallments,
          'note': _installmentNote(note, index, totalInstallments),
        };
        if (merchant != null && merchant.isNotEmpty) {
          payload['merchant'] = merchant;
        }
        batch.set(ref, payload);
      }
      await batch.commit();
    }
  }

  String _installmentNote(String? base, int index, int total) {
    final suffix = 'Cuota $index/$total';
    if (base != null && base.trim().isNotEmpty) {
      return '${base.trim()} · $suffix';
    }
    return suffix;
  }

  static String monthLabel(DateTime monthStart) {
    const names = <String>[
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre',
    ];
    return '${names[monthStart.month - 1]} ${monthStart.year}';
  }

  Future<void> upsertExpense({
    required BuildContext context,
    String? familyId,
    String? expenseId,
    Map<String, dynamic>? initialData,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return;
    }

    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .get();
    final userData = userDoc.data();
    if (familyId == null || familyId.isEmpty) {
      familyId = userData?['activeFamilyId'] as String?;
      if (familyId == null || familyId.isEmpty || !context.mounted) {
        return;
      }
    }
    final lastUsedPaymentMethodId =
        userData?['lastUsedPaymentMethodId'] as String?;

    final pmCol = FirebaseFirestore.instance
        .collection('families')
        .doc(familyId)
        .collection('paymentMethods');
    final familyDoc = await FirebaseFirestore.instance
        .collection('families')
        .doc(familyId)
        .get();
    final baseCurrency = normalizeCurrency(
      familyDoc.data()?['baseCurrency'] as String?,
      fallback: 'ARS',
    );
    var methodDocs = _orderedPaymentMethodDocs(await pmCol.get());
    while (methodDocs.isEmpty) {
      if (!context.mounted) {
        return;
      }
      final add = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Métodos de pago'),
          content: const Text(
            'Para registrar un gasto necesitás al menos un método (por ejemplo, Efectivo o tu tarjeta).',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Agregar método'),
            ),
          ],
        ),
      );
      if (add != true) {
        return;
      }
      if (!context.mounted) {
        return;
      }
      await upsertPaymentMethod(
        context: context,
        familyId: familyId,
        methodId: null,
      );
      if (!context.mounted) {
        return;
      }
      methodDocs = _orderedPaymentMethodDocs(await pmCol.get());
    }

    if (!context.mounted) {
      return;
    }

    final amountController = TextEditingController(
      text: () {
        final initialAmt = (initialData?['amount'] as num?)?.toDouble();
        if (initialAmt == null || initialAmt <= 0) {
          return '';
        }
        return formatLocalizedAmount(
          initialAmt,
          Localizations.localeOf(context),
        );
      }(),
    );
    final merchantController = TextEditingController(
      text: initialData?['merchant'] as String? ?? '',
    );
    final noteController = TextEditingController(
      text: initialData?['note'] as String? ?? '',
    );
    final amountFocusNode = FocusNode();
    final merchantFocusNode = FocusNode();
    final noteFocusNode = FocusNode();
    var selectedCategory =
        (initialData?['categoryKey'] as String?) ??
        kExpenseCategories.first.key;
    var selectedDate =
        (initialData?['occurredAt'] as Timestamp?)?.toDate() ?? DateTime.now();
    final initialCurrency = initialData?['currency'] as String?;
    final availableCurrencies = accountExpenseCurrenciesFromUserData(
      userData,
      Localizations.localeOf(context),
      includeCurrency: initialCurrency,
    );
    var selectedCurrency = normalizeCurrency(
      initialCurrency,
      fallback: availableCurrencies.first,
    );

    final pmIds = methodDocs.map((d) => d.id).toSet();
    var selectedPaymentMethodId =
        (initialData?['paymentMethodId'] as String?) ?? '';
    if (selectedPaymentMethodId.isEmpty ||
        !pmIds.contains(selectedPaymentMethodId)) {
      selectedPaymentMethodId = _defaultPaymentMethodId(
        methodDocs,
        preferredId: lastUsedPaymentMethodId,
      )!;
    }
    var isSuggestingCategory = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          return AlertDialog(
            title: Text(expenseId == null ? 'Nuevo gasto' : 'Editar gasto'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ExpenseAmountCurrencyRow(
                    // AlertDialog measures content with IntrinsicWidth; do not use
                    // LayoutBuilder inside the row. Approximate dialog content width.
                    availableWidth: (MediaQuery.sizeOf(ctx).width - 80).clamp(
                      0.0,
                      560.0,
                    ),
                    amountController: amountController,
                    amountFocusNode: amountFocusNode,
                    amountTextInputAction: TextInputAction.next,
                    onAmountSubmitted: (_) =>
                        FocusScope.of(ctx).requestFocus(merchantFocusNode),
                    selectedCurrency: selectedCurrency,
                    baseCurrency: baseCurrency,
                    availableCurrencies: availableCurrencies,
                    onCurrencyChanged: (value) {
                      setLocal(() => selectedCurrency = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: merchantController,
                    focusNode: merchantFocusNode,
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) =>
                        FocusScope.of(ctx).requestFocus(noteFocusNode),
                    onTapOutside: (_) => FocusScope.of(ctx).unfocus(),
                    decoration: const InputDecoration(
                      labelText: 'Comercio (opcional)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteController,
                    focusNode: noteFocusNode,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => FocusScope.of(ctx).unfocus(),
                    onTapOutside: (_) => FocusScope.of(ctx).unfocus(),
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Nota (opcional)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey<String>('expense-cat-$selectedCategory'),
                    initialValue: selectedCategory,
                    decoration: const InputDecoration(labelText: 'Categoría *'),
                    items: kExpenseCategories
                        .map(
                          (c) => DropdownMenuItem<String>(
                            value: c.key,
                            child: Text(c.label),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setLocal(() => selectedCategory = value);
                      }
                    },
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: isSuggestingCategory
                          ? null
                          : () async {
                              final messenger = ScaffoldMessenger.of(context);
                              setLocal(() => isSuggestingCategory = true);
                              try {
                                final amount = parseMoneyInput(
                                  amountController.text,
                                  Localizations.localeOf(context),
                                );
                                final callable = craftrFunctions()
                                    .httpsCallable(
                                      'suggestManualExpenseCategory',
                                    );
                                final res = await callable
                                    .call<Map<String, dynamic>>(
                                      <String, dynamic>{
                                        'familyId': familyId,
                                        'merchant': merchantController.text
                                            .trim(),
                                        'note': noteController.text.trim(),
                                        if (amount != null && amount > 0)
                                          'amount': amount,
                                      },
                                    );
                                final data = res.data;
                                if (!context.mounted) {
                                  return;
                                }
                                final ck = data['categoryKey'] as String?;
                                final suggestedName =
                                    data['suggestedNewCategoryName'] as String?;
                                if (ck != null && ck.isNotEmpty) {
                                  setLocal(() => selectedCategory = ck);
                                  String? label;
                                  for (final c in kExpenseCategories) {
                                    if (c.key == ck) {
                                      label = c.label;
                                      break;
                                    }
                                  }
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        label != null
                                            ? 'Categoría sugerida: $label'
                                            : 'Categoría sugerida',
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                if (suggestedName != null &&
                                    suggestedName.trim().isNotEmpty) {
                                  final useOther = await showDialog<bool>(
                                    context: ctx,
                                    builder: (dCtx) => AlertDialog(
                                      title: const Text(
                                        'Categoría fuera del catálogo',
                                      ),
                                      content: Text(
                                        'La IA sugiere el nombre «$suggestedName» para este gasto. '
                                        'Las categorías personalizadas aún no están en la app. '
                                        '¿Querés usar «Otros» y agregar el texto a la nota, '
                                        'o elegir vos una categoría en el listado?',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(dCtx, false),
                                          child: const Text(
                                            'Elegir en listado',
                                          ),
                                        ),
                                        FilledButton(
                                          onPressed: () =>
                                              Navigator.pop(dCtx, true),
                                          child: const Text(
                                            'Usar Otros + nota',
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (!context.mounted) {
                                    return;
                                  }
                                  if (useOther == true) {
                                    setLocal(() {
                                      selectedCategory = 'other';
                                      final n = noteController.text.trim();
                                      final add = 'Sugerido: $suggestedName';
                                      noteController.text = n.isEmpty
                                          ? add
                                          : '$n — $add';
                                    });
                                    messenger.showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Categoría «Otros» con la sugerencia en la nota.',
                                        ),
                                      ),
                                    );
                                  }
                                  return;
                                }
                                messenger.showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'No se pudo proponer una categoría. '
                                      'Añadí comercio o nota e intentá de nuevo, '
                                      'o elegí la categoría manualmente.',
                                    ),
                                  ),
                                );
                              } on FirebaseFunctionsException catch (e) {
                                if (context.mounted) {
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        e.message ??
                                            'Error al sugerir categoría',
                                      ),
                                    ),
                                  );
                                }
                              } finally {
                                if (context.mounted) {
                                  setLocal(() {
                                    isSuggestingCategory = false;
                                  });
                                }
                              }
                            },
                      icon: isSuggestingCategory
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.auto_awesome_outlined, size: 18),
                      label: Text(
                        isSuggestingCategory
                            ? 'Sugiriendo…'
                            : 'Sugerir categoría (IA)',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey<String>(
                      'expense-pm-$selectedPaymentMethodId',
                    ),
                    initialValue: selectedPaymentMethodId,
                    decoration: const InputDecoration(
                      labelText: 'Método de pago *',
                    ),
                    items: methodDocs.map((d) {
                      final m = d.data();
                      final t =
                          m['type'] as String? ?? PaymentMethodTypes.other;
                      final n = m['name'] as String? ?? '—';
                      return DropdownMenuItem<String>(
                        value: d.id,
                        child: Text('$n · ${PaymentMethodTypes.label(t)}'),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setLocal(() => selectedPaymentMethodId = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Fecha *'),
                    subtitle: Text(_formatDate(selectedDate)),
                    trailing: const Icon(Icons.calendar_today_outlined),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        setLocal(() => selectedDate = picked);
                      }
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Guardar'),
              ),
            ],
          );
        },
      ),
    );
    amountFocusNode.dispose();
    merchantFocusNode.dispose();
    noteFocusNode.dispose();

    if (ok != true || !context.mounted) {
      return;
    }
    await _deferUntilAfterRouteTransitionFrames();
    if (!context.mounted) {
      return;
    }

    final amount = parseMoneyInput(
      amountController.text,
      Localizations.localeOf(context),
    );
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa un monto valido mayor a 0.')),
      );
      return;
    }
    final methodDoc = methodDocs.firstWhere(
      (d) => d.id == selectedPaymentMethodId,
    );
    final mType =
        methodDoc.data()['type'] as String? ?? PaymentMethodTypes.other;
    var lifeStatus = ExpenseLifecycle.statusForPaymentMethodType(mType);
    if (expenseId != null &&
        selectedPaymentMethodId ==
            (initialData?['paymentMethodId'] as String?) &&
        (initialData?['status'] as String?) == ExpenseLifecycle.confirmed) {
      lifeStatus = ExpenseLifecycle.confirmed;
    }

    final now = FieldValue.serverTimestamp();
    final payload = <String, dynamic>{
      'amount': amount,
      'currency': selectedCurrency,
      'categoryKey': selectedCategory,
      'occurredAt': Timestamp.fromDate(
        DateTime(selectedDate.year, selectedDate.month, selectedDate.day),
      ),
      'merchant': merchantController.text.trim(),
      'note': noteController.text.trim(),
      'updatedAt': now,
      'createdBy': uid,
      'paymentMethodId': selectedPaymentMethodId,
      'status': lifeStatus,
    };

    final collection = FirebaseFirestore.instance
        .collection('families')
        .doc(familyId)
        .collection('expenses');
    if (expenseId == null) {
      payload['createdAt'] = now;
      await collection.add(payload);
    } else {
      payload['fxRate'] = FieldValue.delete();
      payload['amountInBase'] = FieldValue.delete();
      await collection.doc(expenseId).update(payload);
    }
    await _rememberLastUsedPaymentMethod(uid, selectedPaymentMethodId);
  }

  Future<void> deleteExpense(
    BuildContext context,
    String familyId,
    String expenseId,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar gasto'),
        content: const Text('Esta accion no se puede deshacer.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    await FirebaseFirestore.instance
        .collection('families')
        .doc(familyId)
        .collection('expenses')
        .doc(expenseId)
        .delete();
  }

  /// Devuelve el id del método de pago a usar por defecto.
  ///
  /// Trello #98: priorizamos el último método usado por el usuario si sigue
  /// disponible. Si no, mantenemos el comportamiento previo: preferimos el
  /// primer "efectivo" y, en último caso, el primero de la lista ordenada.
  String? _defaultPaymentMethodId(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs, {
    String? preferredId,
  }) {
    if (docs.isEmpty) {
      return null;
    }
    if (preferredId != null && preferredId.isNotEmpty) {
      for (final d in docs) {
        if (d.id == preferredId) {
          return d.id;
        }
      }
    }
    for (final d in docs) {
      if ((d.data()['type'] as String?) == PaymentMethodTypes.cash) {
        return d.id;
      }
    }
    return docs.first.id;
  }

  /// Aplica el orden de presentación de Trello #98: efectivo/débito/banco
  /// arriba, tarjetas de crédito al final, desempate alfabético por nombre.
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _orderedPaymentMethodDocs(
    QuerySnapshot<Map<String, dynamic>> snap,
  ) {
    return sortPaymentMethods<QueryDocumentSnapshot<Map<String, dynamic>>>(
      snap.docs,
      typeOf: (d) => d.data()['type'] as String? ?? PaymentMethodTypes.other,
      nameOf: (d) => d.data()['name'] as String? ?? '',
    );
  }

  /// Persiste el último método de pago usado en `users/{uid}` para que la
  /// próxima carga lo proponga por defecto (Trello #98).
  Future<void> _rememberLastUsedPaymentMethod(
    String uid,
    String paymentMethodId,
  ) async {
    if (paymentMethodId.isEmpty) {
      return;
    }
    await FirebaseFirestore.instance.collection('users').doc(uid).set(
      <String, dynamic>{'lastUsedPaymentMethodId': paymentMethodId},
      SetOptions(merge: true),
    );
  }

  Future<void> upsertPaymentMethod({
    required BuildContext context,
    required String familyId,
    String? methodId,
    Map<String, dynamic>? initialData,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return;
    }

    final nameController = TextEditingController(
      text: initialData?['name'] as String? ?? '',
    );
    final lastFourController = TextEditingController(
      text: initialData?['lastFour'] as String? ?? '',
    );
    var selectedType =
        (initialData?['type'] as String?) ?? PaymentMethodTypes.cash;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          return AlertDialog(
            title: Text(
              methodId == null ? 'Nuevo método de pago' : 'Editar método',
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Nombre *',
                      hintText: 'Ej. Visa hogar, Efectivo billetera',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey<String>('pm-type-$selectedType'),
                    initialValue: selectedType,
                    decoration: const InputDecoration(labelText: 'Tipo *'),
                    items: PaymentMethodTypes.values
                        .map(
                          (t) => DropdownMenuItem<String>(
                            value: t,
                            child: Text(PaymentMethodTypes.label(t)),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setLocal(() => selectedType = value);
                      }
                    },
                  ),
                  if (selectedType == PaymentMethodTypes.creditCard) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: lastFourController,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      decoration: const InputDecoration(
                        labelText: 'Últimos 4 dígitos (opcional)',
                        counterText: '',
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Guardar'),
              ),
            ],
          );
        },
      ),
    );

    if (ok != true || !context.mounted) {
      return;
    }
    await _deferUntilAfterRouteTransitionFrames();
    if (!context.mounted) {
      return;
    }

    final name = nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresá un nombre para el método.')),
      );
      return;
    }

    final lastFour = lastFourController.text.trim();
    final now = FieldValue.serverTimestamp();
    final payload = <String, dynamic>{
      'name': name,
      'type': selectedType,
      'updatedAt': now,
    };
    if (lastFour.isNotEmpty) {
      payload['lastFour'] = lastFour;
    }

    final col = FirebaseFirestore.instance
        .collection('families')
        .doc(familyId)
        .collection('paymentMethods');
    if (methodId == null) {
      payload['createdAt'] = now;
      payload['createdBy'] = uid;
      await col.add(payload);
    } else {
      if (lastFour.isEmpty) {
        payload['lastFour'] = FieldValue.delete();
      }
      await col.doc(methodId).update(payload);
    }
  }

  Future<void> deletePaymentMethod(
    BuildContext context,
    String familyId,
    String methodId,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar método'),
        content: const Text(
          'Los gastos que lo usaban seguirán mostrando el método por ID.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    await FirebaseFirestore.instance
        .collection('families')
        .doc(familyId)
        .collection('paymentMethods')
        .doc(methodId)
        .delete();
  }

  /// Completa cuotas faltantes de planes activos (planes viejos o parciales).
  Future<void> _ensureInstallmentPlansMaterialized(String familyId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return;
    }
    final familyRef = FirebaseFirestore.instance
        .collection('families')
        .doc(familyId);
    final templates = await familyRef
        .collection('recurringTemplates')
        .where('type', isEqualTo: 'installment')
        .where('active', isEqualTo: true)
        .get();
    if (templates.docs.isEmpty) {
      return;
    }

    final pmSnap = await familyRef.collection('paymentMethods').get();
    final pmTypeById = <String, String>{
      for (final d in pmSnap.docs)
        d.id: d.data()['type'] as String? ?? PaymentMethodTypes.other,
    };

    for (final doc in templates.docs) {
      final t = doc.data();
      final total = t['totalInstallments'] as int?;
      final startPeriodKey = t['startPeriodKey'] as String?;
      final amount = (t['amount'] as num?)?.toDouble();
      if (total == null ||
          total < 1 ||
          startPeriodKey == null ||
          amount == null ||
          amount <= 0) {
        continue;
      }
      final paymentMethodId = t['paymentMethodId'] as String? ?? '';
      final mType = pmTypeById[paymentMethodId] ?? PaymentMethodTypes.other;
      await _materializeInstallmentExpenses(
        familyId: familyId,
        templateId: doc.id,
        amount: amount,
        currency: normalizeCurrency(
          t['currency'] as String?,
          fallback: 'ARS',
        ),
        categoryKey: t['categoryKey'] as String? ?? 'other',
        paymentMethodId: paymentMethodId,
        status: ExpenseLifecycle.statusForPaymentMethodType(mType),
        merchant: t['merchant'] as String?,
        note: t['note'] as String?,
        startPeriodKey: startPeriodKey,
        totalInstallments: total,
        createdBy: uid,
      );
    }
  }

  Future<void> stopInstallmentPlan({
    required BuildContext context,
    required String familyId,
    required DocumentReference<Map<String, dynamic>> templateRef,
  }) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancelar plan'),
        content: const Text(
          'Se detienen las cuotas futuras. Los gastos de este mes '
          'y anteriores se mantienen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Detener plan'),
          ),
        ],
      ),
    );
    if (go != true || !context.mounted) {
      return;
    }

    try {
      final now = DateTime.now();
      final currentKey = expensePeriodKey(now.year, now.month);
      final expenses = await FirebaseFirestore.instance
          .collection('families')
          .doc(familyId)
          .collection('expenses')
          .where('recurringTemplateId', isEqualTo: templateRef.id)
          .get();

      const chunk = 400;
      final toDelete = expenses.docs.where((d) {
        final key = d.data()['recurringPeriodKey'] as String? ?? '';
        return key.compareTo(currentKey) > 0;
      }).toList();

      for (var i = 0; i < toDelete.length; i += chunk) {
        final batch = FirebaseFirestore.instance.batch();
        final end = (i + chunk).clamp(0, toDelete.length);
        for (final doc in toDelete.sublist(i, end)) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }

      await templateRef.update({
        'active': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Plan detenido.')),
      );
    } catch (_) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo detener el plan. Probá de nuevo.'),
        ),
      );
    }
  }

  Future<void> createScheduledExpense({required BuildContext context}) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return;
    }

    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .get();
    final familyId = userDoc.data()?['activeFamilyId'] as String? ?? '';
    if (familyId.isEmpty || !context.mounted) {
      return;
    }
    final lastUsedPaymentMethodId =
        userDoc.data()?['lastUsedPaymentMethodId'] as String?;
    final userData = userDoc.data();

    final pmCol = FirebaseFirestore.instance
        .collection('families')
        .doc(familyId)
        .collection('paymentMethods');
    final familyDoc = await FirebaseFirestore.instance
        .collection('families')
        .doc(familyId)
        .get();
    final baseCurrency = normalizeCurrency(
      familyDoc.data()?['baseCurrency'] as String?,
      fallback: 'ARS',
    );
    var methodDocs = _orderedPaymentMethodDocs(await pmCol.get());
    while (methodDocs.isEmpty) {
      if (!context.mounted) {
        return;
      }
      final add = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Métodos de pago'),
          content: const Text(
            'Para un gasto programado necesitás al menos un método de pago.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Agregar método'),
            ),
          ],
        ),
      );
      if (add != true) {
        return;
      }
      if (!context.mounted) {
        return;
      }
      await upsertPaymentMethod(
        context: context,
        familyId: familyId,
        methodId: null,
      );
      if (!context.mounted) {
        return;
      }
      methodDocs = _orderedPaymentMethodDocs(await pmCol.get());
    }

    if (!context.mounted) {
      return;
    }

    final amountController = TextEditingController();
    final dayController = TextEditingController(
      text: '${DateTime.now().day.clamp(1, 28)}',
    );
    final merchantController = TextEditingController();
    final noteController = TextEditingController();
    var amountUnknown = false;
    var selectedCategory = kExpenseCategories.first.key;
    var startMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
    final availableCurrencies = accountExpenseCurrenciesFromUserData(
      userData,
      Localizations.localeOf(context),
    );
    var selectedCurrency = availableCurrencies.first;
    final pmIds = methodDocs.map((d) => d.id).toSet();
    var selectedPaymentMethodId = _defaultPaymentMethodId(
      methodDocs,
      preferredId: lastUsedPaymentMethodId,
    )!;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          return AlertDialog(
            title: const Text('Gasto programado'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: dayController,
                    keyboardType: const TextInputType.numberWithOptions(
                      signed: false,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Día del mes *',
                      hintText: '1–28',
                      helperText: 'Se repite cada mes en este día',
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Todavía no sé el monto'),
                    subtitle: const Text(
                      'Te vamos a recordar cargarlo cuando llegue el día',
                    ),
                    value: amountUnknown,
                    onChanged: (v) => setLocal(() => amountUnknown = v),
                  ),
                  if (!amountUnknown) ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Monto *',
                        helperText: 'Moneda del hogar: $baseCurrency',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      key: ValueKey<String>('sch-currency-$selectedCurrency'),
                      initialValue: selectedCurrency,
                      decoration: const InputDecoration(labelText: 'Moneda *'),
                      items: availableCurrencies
                          .map(
                            (currency) => DropdownMenuItem<String>(
                              value: currency,
                              child: Text(currency),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setLocal(() => selectedCurrency = value);
                        }
                      },
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: merchantController,
                    decoration: const InputDecoration(
                      labelText: 'Comercio / nombre (opcional)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Nota (opcional)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey<String>('sch-cat-$selectedCategory'),
                    initialValue: selectedCategory,
                    decoration: const InputDecoration(labelText: 'Categoría *'),
                    items: kExpenseCategories
                        .map(
                          (c) => DropdownMenuItem<String>(
                            value: c.key,
                            child: Text(c.label),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setLocal(() => selectedCategory = v);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey<String>('sch-pm-$selectedPaymentMethodId'),
                    initialValue: selectedPaymentMethodId,
                    decoration: const InputDecoration(
                      labelText: 'Método de pago *',
                    ),
                    items: methodDocs.map((d) {
                      final m = d.data();
                      final t =
                          m['type'] as String? ?? PaymentMethodTypes.other;
                      final n = m['name'] as String? ?? '—';
                      return DropdownMenuItem<String>(
                        value: d.id,
                        child: Text('$n · ${PaymentMethodTypes.label(t)}'),
                      );
                    }).toList(),
                    onChanged: (v) {
                      if (v != null && pmIds.contains(v)) {
                        setLocal(() => selectedPaymentMethodId = v);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Primer mes *'),
                    subtitle: Text(monthLabel(startMonth)),
                    trailing: const Icon(Icons.calendar_today_outlined),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: startMonth,
                        firstDate: DateTime(
                          DateTime.now().year,
                          DateTime.now().month,
                          1,
                        ),
                        lastDate: DateTime(2100),
                        helpText: 'Mes del primer cargo',
                      );
                      if (picked != null) {
                        setLocal(
                          () => startMonth = DateTime(
                            picked.year,
                            picked.month,
                            1,
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Programar'),
              ),
            ],
          );
        },
      ),
    );

    if (ok != true || !context.mounted) {
      return;
    }
    await _deferUntilAfterRouteTransitionFrames();
    if (!context.mounted) {
      return;
    }

    final day = int.tryParse(dayController.text.trim());
    if (day == null || day < 1 || day > 28) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Indicá un día entre 1 y 28.')),
      );
      return;
    }

    double amount = 0;
    if (!amountUnknown) {
      final rawAmount = parseMoneyInput(
        amountController.text,
        Localizations.localeOf(context),
      );
      if (rawAmount == null || rawAmount <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ingresá un monto válido mayor a 0.')),
        );
        return;
      }
      amount = rawAmount;
    }

    final startPeriodKey = expensePeriodKey(startMonth.year, startMonth.month);
    final methodDoc = methodDocs.firstWhere(
      (d) => d.id == selectedPaymentMethodId,
    );
    final mType =
        methodDoc.data()['type'] as String? ?? PaymentMethodTypes.other;
    final lifeStatus = ExpenseLifecycle.statusForPaymentMethodType(mType);

    final now = FieldValue.serverTimestamp();
    final payload = <String, dynamic>{
      'active': true,
      'amount': amount,
      'amountPending': amountUnknown,
      'dayOfMonth': day,
      'currency': selectedCurrency,
      'categoryKey': selectedCategory,
      'type': 'fixed_monthly',
      'generationDay': 'month_start',
      'startPeriodKey': startPeriodKey,
      'createdAt': now,
      'updatedAt': now,
      'createdBy': uid,
      'paymentMethodId': selectedPaymentMethodId,
    };
    final mer = merchantController.text.trim();
    if (mer.isNotEmpty) {
      payload['merchant'] = mer;
    }
    final nt = noteController.text.trim();
    if (nt.isNotEmpty) {
      payload['note'] = nt;
    }

    final familyRef = FirebaseFirestore.instance
        .collection('families')
        .doc(familyId);
    final templateRef = familyRef.collection('recurringTemplates').doc();
    await templateRef.set(payload);

    if (!amountUnknown) {
      await _materializeScheduledExpenseIfDue(
        familyId: familyId,
        templateId: templateRef.id,
        template: {
          ...payload,
          'amount': amount,
          'amountPending': false,
          'dayOfMonth': day,
          'currency': selectedCurrency,
          'categoryKey': selectedCategory,
          'paymentMethodId': selectedPaymentMethodId,
          'merchant': mer.isEmpty ? null : mer,
          'note': nt.isEmpty ? null : nt,
          'startPeriodKey': startPeriodKey,
          'active': true,
          'type': 'fixed_monthly',
        },
        status: lifeStatus,
        createdBy: uid,
        now: DateTime.now(),
      );
    }

    await _rememberLastUsedPaymentMethod(uid, selectedPaymentMethodId);

    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          amountUnknown
              ? 'Programado: te recordaremos cargar el monto el día $day.'
              : 'Gasto programado para el día $day de cada mes.',
        ),
      ),
    );
  }

  Future<void> fillScheduledExpenseAmount({
    required BuildContext context,
    required String familyId,
    required DocumentReference<Map<String, dynamic>> templateRef,
    required Map<String, dynamic> template,
    required String periodKey,
  }) {
    return fillScheduledExpenseAmountDialog(
      context: context,
      familyId: familyId,
      templateRef: templateRef,
      template: template,
      periodKey: periodKey,
    );
  }

  Future<void> stopScheduledExpense({
    required BuildContext context,
    required DocumentReference<Map<String, dynamic>> templateRef,
  }) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Detener programado'),
        content: const Text(
          'No se generarán más cargos. Los gastos ya cargados se mantienen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Detener'),
          ),
        ],
      ),
    );
    if (go != true || !context.mounted) {
      return;
    }
    try {
      await templateRef.update({
        'active': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gasto programado detenido.')),
      );
    } catch (_) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo detener. Probá de nuevo.'),
        ),
      );
    }
  }

  Future<void> _ensureScheduledExpensesMaterialized(String familyId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return;
    }
    final familyRef = FirebaseFirestore.instance
        .collection('families')
        .doc(familyId);
    final templates = await familyRef
        .collection('recurringTemplates')
        .where('type', isEqualTo: 'fixed_monthly')
        .where('active', isEqualTo: true)
        .get();
    if (templates.docs.isEmpty) {
      return;
    }

    final pmSnap = await familyRef.collection('paymentMethods').get();
    final pmTypeById = <String, String>{
      for (final d in pmSnap.docs)
        d.id: d.data()['type'] as String? ?? PaymentMethodTypes.other,
    };
    final now = DateTime.now();

    for (final doc in templates.docs) {
      final t = doc.data();
      if (!canMaterializeScheduledExpense(t)) {
        continue;
      }
      final paymentMethodId = t['paymentMethodId'] as String? ?? '';
      final mType = pmTypeById[paymentMethodId] ?? PaymentMethodTypes.other;
      await _materializeScheduledExpenseIfDue(
        familyId: familyId,
        templateId: doc.id,
        template: t,
        status: ExpenseLifecycle.statusForPaymentMethodType(mType),
        createdBy: uid,
        now: now,
      );
    }
  }

  Future<void> _materializeScheduledExpenseIfDue({
    required String familyId,
    required String templateId,
    required Map<String, dynamic> template,
    required String status,
    required String createdBy,
    required DateTime now,
  }) async {
    if (!canMaterializeScheduledExpense(template)) {
      return;
    }
    final dayRaw = template['dayOfMonth'];
    final dayOfMonth = dayRaw is int
        ? dayRaw
        : (dayRaw as num).toInt();
    final periodKey = expensePeriodKey(now.year, now.month);
    final startPeriodKey = template['startPeriodKey'] as String?;
    if (startPeriodKey != null &&
        startPeriodKey.isNotEmpty &&
        periodKey.compareTo(startPeriodKey) < 0) {
      return;
    }
    if (!isScheduledDueDateReached(
      now: now,
      periodKey: periodKey,
      dayOfMonth: dayOfMonth,
    )) {
      return;
    }

    final expensesCol = FirebaseFirestore.instance
        .collection('families')
        .doc(familyId)
        .collection('expenses');
    final deterministicRef = expensesCol.doc(
      scheduledExpenseId(templateId, periodKey),
    );
    final existing = await deterministicRef.get();
    if (existing.exists) {
      return;
    }
    final linked = await expensesCol
        .where('recurringTemplateId', isEqualTo: templateId)
        .where('recurringPeriodKey', isEqualTo: periodKey)
        .limit(1)
        .get();
    if (linked.docs.isNotEmpty) {
      return;
    }

    final amount = (template['amount'] as num).toDouble();
    final occurredAt = scheduledOccurredAt(now.year, now.month, dayOfMonth);
    final payload = <String, dynamic>{
      'amount': amount,
      'currency': normalizeCurrency(
        template['currency'] as String?,
        fallback: 'ARS',
      ),
      'categoryKey': template['categoryKey'] as String? ?? 'other',
      'occurredAt': Timestamp.fromDate(occurredAt),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'createdBy': createdBy,
      'status': status,
      'recurringTemplateId': templateId,
      'recurringPeriodKey': periodKey,
    };
    final paymentMethodId = template['paymentMethodId'] as String?;
    if (paymentMethodId != null && paymentMethodId.isNotEmpty) {
      payload['paymentMethodId'] = paymentMethodId;
    }
    final merchant = template['merchant'] as String?;
    if (merchant != null && merchant.trim().isNotEmpty) {
      payload['merchant'] = merchant.trim();
    }
    final note = template['note'] as String?;
    if (note != null && note.trim().isNotEmpty) {
      payload['note'] = note.trim();
    }
    await deterministicRef.set(payload);
    await FirebaseFirestore.instance
        .collection('families')
        .doc(familyId)
        .collection('recurringTemplates')
        .doc(templateId)
        .update({
          'lastGeneratedPeriod': periodKey,
          'updatedAt': FieldValue.serverTimestamp(),
        });
  }
}

class _ExpensesContent extends StatefulWidget {
  const _ExpensesContent({
    required this.familyId,
    required this.isActive,
  });

  final String familyId;
  final bool isActive;

  @override
  State<_ExpensesContent> createState() => _ExpensesContentState();
}

class _ExpensesContentState extends State<_ExpensesContent> {
  late DateTime _now;
  DateTime? _selectedMonthStart;
  Timer? _ticker;
  bool _backfillStarted = false;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    // Keep the month window in sync when month/timezone changes.
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _now = DateTime.now();
      });
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _runRecurringBackfillOnce();
    });
  }

  void _runRecurringBackfillOnce() {
    if (_backfillStarted || !widget.isActive) {
      return;
    }
    _backfillStarted = true;
    final state = context.findAncestorStateOfType<ExpensesPageState>();
    state?._ensureInstallmentPlansMaterialized(widget.familyId);
    state?._ensureScheduledExpensesMaterialized(widget.familyId);
  }

  @override
  void didUpdateWidget(covariant _ExpensesContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _backfillStarted = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _runRecurringBackfillOnce();
      });
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  DateTime get _currentMonthStart => DateTime(_now.year, _now.month, 1);

  DateTime get _viewedMonthStart => _selectedMonthStart ?? _currentMonthStart;

  bool get _isViewingCurrentMonth =>
      _viewedMonthStart.year == _currentMonthStart.year &&
      _viewedMonthStart.month == _currentMonthStart.month;

  void _shiftViewedMonth(int delta) {
    setState(() {
      final base = _viewedMonthStart;
      final moved = DateTime(base.year, base.month + delta, 1);
      _selectedMonthStart = _sameMonth(moved, _currentMonthStart)
          ? null
          : moved;
    });
  }

  Future<void> _pickViewedMonth(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _viewedMonthStart,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(2100, 12, 31),
      helpText: 'Elegí el mes a consultar',
    );
    if (picked == null || !mounted) {
      return;
    }
    final normalized = DateTime(picked.year, picked.month, 1);
    setState(() {
      _selectedMonthStart = _sameMonth(normalized, _currentMonthStart)
          ? null
          : normalized;
    });
  }

  bool _sameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  String _monthLabel(DateTime monthStart) {
    const names = <String>[
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre',
    ];
    return '${names[monthStart.month - 1]} ${monthStart.year}';
  }

  @override
  Widget build(BuildContext context) {
    final familyId = widget.familyId;
    final viewedMonthStart = _viewedMonthStart;
    final monthWindow = expenseMonthWindowForMonth(
      viewedMonthStart.year,
      viewedMonthStart.month,
    );
    final monthStartTs = Timestamp.fromDate(monthWindow.startInclusive);
    final monthEndTs = Timestamp.fromDate(monthWindow.endExclusive);
    final familyRef = FirebaseFirestore.instance
        .collection('families')
        .doc(familyId);
    final pmQuery = familyRef.collection('paymentMethods');
    final expensesQuery = familyRef
        .collection('expenses')
        .where('occurredAt', isGreaterThanOrEqualTo: monthStartTs)
        .where('occurredAt', isLessThan: monthEndTs)
        .orderBy('occurredAt', descending: true);

    if (!widget.isActive) {
      return const SizedBox.shrink();
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: familyRef.snapshots(),
      builder: (context, familySnap) {
        final baseCurrency = normalizeCurrency(
          familySnap.data?.data()?['baseCurrency'] as String?,
          fallback: 'ARS',
        );
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: pmQuery.snapshots(),
          builder: (context, pmSnap) {
            if (pmSnap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (pmSnap.hasError) {
              return _ErrorState(
                onRetry: () {},
                message: 'No se pudieron cargar los métodos de pago.',
              );
            }

            final pmDocs =
                sortPaymentMethods<QueryDocumentSnapshot<Map<String, dynamic>>>(
                  pmSnap.data?.docs ??
                      const <QueryDocumentSnapshot<Map<String, dynamic>>>[],
                  typeOf: (d) =>
                      d.data()['type'] as String? ?? PaymentMethodTypes.other,
                  nameOf: (d) => d.data()['name'] as String? ?? '',
                );
            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: expensesQuery.snapshots(),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return _ErrorState(
                    onRetry: () {},
                    message: 'No se pudieron cargar los gastos.',
                  );
                }

                final docs = snap.data?.docs ?? [];
                final monthlyDocs = docs.where((doc) {
                  final occurredAt = (doc.data()['occurredAt'] as Timestamp?)
                      ?.toDate();
                  return monthWindow.contains(occurredAt);
                }).toList();

                final monthlyEffectiveByCurrency = <String, double>{};
                final byCategoryCurrency = <String, Map<String, double>>{};
                final byPaymentMethodCurrency = <String, Map<String, double>>{};
                for (final doc in monthlyDocs) {
                  final data = doc.data();
                  if (!ExpenseLifecycle.countsTowardEffectiveMonthly(data)) {
                    continue;
                  }
                  final amount = expenseAmount(data);
                  final currency = expenseCurrency(
                    data,
                    fallback: baseCurrency,
                  );
                  final categoryKey = data['categoryKey'] as String? ?? 'other';
                  final categoryTotals = byCategoryCurrency.putIfAbsent(
                    categoryKey,
                    () => <String, double>{},
                  );
                  categoryTotals[currency] =
                      (categoryTotals[currency] ?? 0) + amount;
                  monthlyEffectiveByCurrency[currency] =
                      (monthlyEffectiveByCurrency[currency] ?? 0) + amount;
                  final pmId = data['paymentMethodId'] as String?;
                  if (pmId != null && pmId.isNotEmpty) {
                    final pmTotals = byPaymentMethodCurrency.putIfAbsent(
                      pmId,
                      () => <String, double>{},
                    );
                    pmTotals[currency] = (pmTotals[currency] ?? 0) + amount;
                  }
                }

                final scheme = Theme.of(context).colorScheme;
                final state = context
                    .findAncestorStateOfType<ExpensesPageState>();

                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    24,
                    MediaQuery.paddingOf(context).top +
                        kSanctuaryAppBarToolbarHeight +
                        8,
                    24,
                    sanctuaryScrollBottomPadding(context),
                  ),
                  children: [
                    Text(
                      'Gastos y finanzas',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Seguí el ritmo del mes y registrá cada movimiento.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Mes anterior',
                          onPressed: () => _shiftViewedMonth(-1),
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _pickViewedMonth(context),
                            icon: const Icon(Icons.calendar_month_outlined),
                            label: Text(_monthLabel(viewedMonthStart)),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Mes siguiente',
                          onPressed: () => _shiftViewedMonth(1),
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                    if (!_isViewingCurrentMonth)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: TextButton(
                          onPressed: () =>
                              setState(() => _selectedMonthStart = null),
                          child: const Text('Volver al mes actual'),
                        ),
                      ),
                    const SizedBox(height: 20),
                    CozyCard(
                      color: scheme.surfaceContainerLow,
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total de ${_monthLabel(viewedMonthStart)}',
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  color: scheme.secondary,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          const SizedBox(height: 8),
                          if (monthlyEffectiveByCurrency.isEmpty)
                            Text(
                              'Sin movimientos en ${_monthLabel(viewedMonthStart)}',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            )
                          else
                            ...formatTotalsByCurrency(
                              monthlyEffectiveByCurrency,
                              Localizations.localeOf(context),
                            ).map(
                              (line) => Text(
                                line,
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                          const SizedBox(height: 8),
                          Text(
                            'Suma todos los movimientos del mes (efectivo, débito y tarjeta).',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: familyRef
                          .collection('recurringTemplates')
                          .where('type', isEqualTo: 'fixed_monthly')
                          .where('active', isEqualTo: true)
                          .snapshots(),
                      builder: (context, schSnap) {
                        final periodKey = expensePeriodKey(
                          viewedMonthStart.year,
                          viewedMonthStart.month,
                        );
                        final coveredTemplateIds = <String>{};
                        for (final doc in monthlyDocs) {
                          final d = doc.data();
                          final tid = d['recurringTemplateId'] as String?;
                          final pk = d['recurringPeriodKey'] as String?;
                          if (tid != null &&
                              pk == periodKey &&
                              (d['status'] as String?) !=
                                  ExpenseLifecycle.cancelled) {
                            coveredTemplateIds.add(tid);
                          }
                        }
                        final due = (schSnap.data?.docs ?? const [])
                            .where(
                              (d) => shouldRemindScheduledAmount(
                                now: _now,
                                template: d.data(),
                                periodKey: periodKey,
                                hasExpenseForPeriod: coveredTemplateIds
                                    .contains(d.id),
                              ),
                            )
                            .toList();
                        if (due.isEmpty) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: CozyCard(
                            color: scheme.tertiaryContainer,
                            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  due.length == 1
                                      ? 'Cargá el monto de un gasto programado'
                                      : 'Cargá el monto de ${due.length} gastos programados',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Ya llegó el día del cargo en ${_monthLabel(viewedMonthStart)}.',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: scheme.onTertiaryContainer,
                                      ),
                                ),
                                const SizedBox(height: 8),
                                for (final d in due)
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    dense: true,
                                    title: Text(scheduledPlanTitle(d.data())),
                                    subtitle: Text(
                                      'Día ${d.data()['dayOfMonth']}',
                                    ),
                                    trailing: FilledButton(
                                      onPressed: state == null
                                          ? null
                                          : () => state
                                              .fillScheduledExpenseAmount(
                                            context: context,
                                            familyId: familyId,
                                            templateRef: d.reference,
                                            template: d.data(),
                                            periodKey: periodKey,
                                          ),
                                      child: const Text('Cargar'),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    CozyCard(
                      color: scheme.surfaceContainer,
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Por categoría',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: scheme.primary,
                                ),
                          ),
                          const SizedBox(height: 12),
                          if (byCategoryCurrency.isEmpty)
                            Text(
                              'Sin datos aún.',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            )
                          else
                            ...kExpenseCategories
                                .where(
                                  (c) => byCategoryCurrency.containsKey(c.key),
                                )
                                .map((c) {
                                  final accent = expenseCategoryAccent(
                                    scheme,
                                    c.colorIndex,
                                  );
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: state == null
                                          ? null
                                          : () {
                                              Navigator.of(context).push(
                                                MaterialPageRoute<void>(
                                                  builder: (_) =>
                                                      ExpenseMovementsPage(
                                                    familyId: familyId,
                                                    host: state,
                                                    initialMonthStart:
                                                        viewedMonthStart,
                                                    initialCategoryKey: c.key,
                                                  ),
                                                ),
                                              );
                                            },
                                      child: Row(
                                        children: [
                                          Icon(
                                            c.icon,
                                            color: accent,
                                            size: 22,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(child: Text(c.label)),
                                          Text(
                                            formatTotalsByCurrency(
                                              byCategoryCurrency[c.key] ??
                                                  const <String, double>{},
                                              Localizations.localeOf(context),
                                            ).join(' · '),
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleSmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                          const SizedBox(width: 4),
                                          Icon(
                                            Icons.chevron_right_rounded,
                                            size: 18,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    CozyCard(
                      color: scheme.surfaceContainer,
                      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: state == null
                                ? null
                                : () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => PaymentMethodsPage(
                                          familyId: familyId,
                                          host: state,
                                          viewedMonthStart: viewedMonthStart,
                                        ),
                                      ),
                                    );
                                  },
                            child: Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Métodos de pago',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color: scheme.primary,
                                          ),
                                    ),
                                  ),
                                  if (state != null)
                                    IconButton(
                                      tooltip: 'Agregar',
                                      onPressed: () =>
                                          state.upsertPaymentMethod(
                                            context: context,
                                            familyId: familyId,
                                            methodId: null,
                                          ),
                                      icon: const Icon(
                                        Icons.add_rounded,
                                        size: 22,
                                      ),
                                    ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (pmDocs.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Text(
                                'Todavía no cargaste métodos. Tocá + para agregar.',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                              ),
                            )
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final d in pmDocs)
                                  Builder(
                                    builder: (context) {
                                      final m = d.data();
                                      final t =
                                          m['type'] as String? ??
                                          PaymentMethodTypes.other;
                                      final n = m['name'] as String? ?? '—';
                                      final isCard =
                                          t == PaymentMethodTypes.creditCard;
                                      final monthTotals =
                                          byPaymentMethodCurrency[d.id];
                                      final amountLabel =
                                          monthTotals == null ||
                                              monthTotals.isEmpty
                                          ? null
                                          : formatTotalsByCurrency(
                                              monthTotals,
                                              Localizations.localeOf(context),
                                            ).join(' · ');
                                      return ActionChip(
                                        avatar: Icon(
                                          isCard
                                              ? Icons.credit_card_rounded
                                              : Icons.payments_outlined,
                                          size: 18,
                                        ),
                                        label: Text(
                                          amountLabel == null
                                              ? n
                                              : '$n · $amountLabel',
                                        ),
                                        onPressed: state == null
                                            ? null
                                            : () {
                                                Navigator.of(context).push(
                                                  MaterialPageRoute<void>(
                                                    builder: (_) =>
                                                        PaymentMethodDetailPage(
                                                      familyId: familyId,
                                                      methodId: d.id,
                                                      host: state,
                                                      viewedMonthStart:
                                                          viewedMonthStart,
                                                    ),
                                                  ),
                                                );
                                              },
                                      );
                                    },
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: familyRef
                          .collection('recurringTemplates')
                          .where('type', isEqualTo: 'fixed_monthly')
                          .snapshots(),
                      builder: (context, schSnap) {
                        final schDocs = (schSnap.data?.docs ?? const [])
                            .where((d) {
                              final day = d.data()['dayOfMonth'];
                              return day is int || day is num;
                            })
                            .toList();
                        final activeCount = schDocs
                            .where(
                              (d) => d.data()['active'] as bool? ?? false,
                            )
                            .length;
                        final subtitle = schDocs.isEmpty
                            ? 'Débito fijo o monto a cargar cada mes'
                            : activeCount == 0
                            ? '${schDocs.length} (ninguno activo)'
                            : '$activeCount activo${activeCount == 1 ? '' : 's'}'
                                  '${schDocs.length == activeCount ? '' : ' · ${schDocs.length} en total'}';
                        return CozyCard(
                          color: scheme.surfaceContainer,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: ListTile(
                            leading: Icon(
                              Icons.event_repeat_outlined,
                              color: scheme.primary,
                            ),
                            title: Text(
                              'Gastos programados',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            subtitle: Text(subtitle),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: state == null
                                ? null
                                : () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => ScheduledPlansPage(
                                          familyId: familyId,
                                          host: state,
                                        ),
                                      ),
                                    );
                                  },
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: familyRef
                          .collection('recurringTemplates')
                          .where('type', isEqualTo: 'installment')
                          .snapshots(),
                      builder: (context, tplSnap) {
                        final tplDocs = tplSnap.data?.docs ?? const [];
                        final activeCount = tplDocs
                            .where(
                              (d) => d.data()['active'] as bool? ?? false,
                            )
                            .length;
                        final subtitle = tplDocs.isEmpty
                            ? 'Creá un plan desde Agregar gasto'
                            : activeCount == 0
                            ? '${tplDocs.length} plan${tplDocs.length == 1 ? '' : 'es'} (ninguno activo)'
                            : '$activeCount activo${activeCount == 1 ? '' : 's'}'
                                  '${tplDocs.length == activeCount ? '' : ' · ${tplDocs.length} en total'}';
                        return CozyCard(
                          color: scheme.surfaceContainer,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: ListTile(
                            leading: Icon(
                              Icons.calendar_view_month_outlined,
                              color: scheme.primary,
                            ),
                            title: Text(
                              'Planes en cuotas',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            subtitle: Text(subtitle),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: state == null
                                ? null
                                : () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => InstallmentPlansPage(
                                          familyId: familyId,
                                          host: state,
                                          viewedMonthStart: viewedMonthStart,
                                        ),
                                      ),
                                    );
                                  },
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    Builder(
                      builder: (context) {
                        final movementCount = monthlyDocs
                            .where(
                              (d) =>
                                  (d.data()['status'] as String?) !=
                                  ExpenseLifecycle.cancelled,
                            )
                            .length;
                        return CozyCard(
                          color: scheme.surfaceContainer,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: ListTile(
                            leading: Icon(
                              Icons.receipt_long_outlined,
                              color: scheme.primary,
                            ),
                            title: Text(
                              'Movimientos',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            subtitle: Text(
                              movementCount == 0
                                  ? 'Sin gastos en ${_monthLabel(viewedMonthStart)}'
                                  : '$movementCount en ${_monthLabel(viewedMonthStart)} · buscar y filtrar',
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: state == null
                                ? null
                                : () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => ExpenseMovementsPage(
                                          familyId: familyId,
                                          host: state,
                                          initialMonthStart: viewedMonthStart,
                                        ),
                                      ),
                                    );
                                  },
                          ),
                        );
                      },
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry, required this.message});

  final VoidCallback onRetry;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          MediaQuery.paddingOf(context).top +
              kSanctuaryAppBarToolbarHeight +
              24,
          24,
          24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 44),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}

String _formatDate(DateTime value) {
  final dd = value.day.toString().padLeft(2, '0');
  final mm = value.month.toString().padLeft(2, '0');
  final yyyy = value.year.toString();
  return '$dd/$mm/$yyyy';
}

class ExpenseAmountCurrencyRow extends StatelessWidget {
  const ExpenseAmountCurrencyRow({
    super.key,
    this.availableWidth,
    required this.amountController,
    this.amountFocusNode,
    this.amountTextInputAction,
    this.onAmountSubmitted,
    required this.selectedCurrency,
    required this.baseCurrency,
    required this.availableCurrencies,
    required this.onCurrencyChanged,
  });

  /// When set (e.g. inside [AlertDialog]), used for responsive flex ratios.
  /// Avoids [LayoutBuilder], which cannot answer intrinsic sizing that dialogs
  /// use to size their content.
  final double? availableWidth;

  final TextEditingController amountController;
  final FocusNode? amountFocusNode;
  final TextInputAction? amountTextInputAction;
  final ValueChanged<String>? onAmountSubmitted;
  final String selectedCurrency;
  final String baseCurrency;
  final List<String> availableCurrencies;
  final ValueChanged<String> onCurrencyChanged;

  @override
  Widget build(BuildContext context) {
    final width = availableWidth ?? MediaQuery.sizeOf(context).width;
    final isCompact = width < 360;
    final amountFlex = isCompact ? 3 : 5;
    final currencyFlex = isCompact ? 2 : 3;
    return Row(
      key: const Key('expense-amount-currency-row'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: amountFlex,
          child: TextField(
            controller: amountController,
            focusNode: amountFocusNode,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: amountTextInputAction,
            onSubmitted: onAmountSubmitted,
            onTapOutside: (_) => FocusScope.of(context).unfocus(),
            decoration: const InputDecoration(labelText: 'Monto *'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: currencyFlex,
          child: DropdownButtonFormField<String>(
            key: ValueKey<String>('expense-currency-$selectedCurrency'),
            initialValue: selectedCurrency,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Moneda *',
              helperText: 'Base: $baseCurrency',
            ),
            items: availableCurrencies
                .map(
                  (currency) => DropdownMenuItem<String>(
                    value: currency,
                    child: Text(currency, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) {
                onCurrencyChanged(value);
              }
            },
          ),
        ),
      ],
    );
  }
}
