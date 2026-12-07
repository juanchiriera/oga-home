# Gastos en cuotas (planes y materialización)

## Resumen funcional

Un **plan en cuotas** es un documento en `families/{familyId}/recurringTemplates` con `type: "installment"`. Al crearlo desde la app, se escriben de inmediato **N gastos** en `expenses` (uno por mes), con id determinista `installment_{templateId}_{YYYY-MM}`.

Cada gasto lleva `installmentIndex`, `installmentTotal`, `recurringTemplateId` y `recurringPeriodKey` (YYYY-MM). `occurredAt` es el **día 1** del mes de la cuota, para que entre en el total de ese mes calendario.

Los totales mensuales (Gastos e Inicio) usan `occurredAt` e **incluyen** gastos con estado `pending_card_cycle` (tarjeta). Solo se excluyen `cancelled`.

## Campos del plan (plantilla)

| Campo | Uso |
|--------|-----|
| `active` | Si es `false`, el plan está detenido; las cuotas futuras se pueden borrar al detener. |
| `amount` | Monto **por cuota** (positivo). |
| `categoryKey`, `paymentMethodId`, `merchant`, `note` | Igual que un gasto manual; la nota de cuota se concatena con «Cuota i/N». |
| `type` | `"installment"`. |
| `generationDay` | Siempre `"month_start"` en altas nuevas (compatibilidad con reglas / job). |
| `totalInstallments` | Cantidad N de cuotas (≥ 2 en UI; ≥ 1 en reglas). |
| `currentInstallment` | Al crear el plan queda en **1** (las cuotas ya están materializadas). |
| `startPeriodKey` | `YYYY-MM` del primer mes con cuota. |
| `lastGeneratedPeriod` | Lo puede escribir el job legado tras una generación. |

## Reglas de negocio

1. **Mes de impacto**: el de `occurredAt` (día 1 de cada cuota). Efectivo, débito y tarjeta suman igual en el total del mes.
2. **Redondeo**: si el usuario ingresa **monto total**, el monto por cuota es `round(total / N, 2 centavos)`.
3. **Alta**: la app crea la plantilla y las N líneas; no hay que esperar al cron.
4. **Planes viejos**: al abrir Gastos, si un plan activo tiene menos de N gastos vinculados, se completan las líneas faltantes (mismo id; no duplica).
5. **Detener**: cualquier miembro del hogar puede poner `active: false`; se borran solo las cuotas con `recurringPeriodKey` **posterior** al mes calendario actual.
6. **Job** `generateRecurringExpenses`: si ya hay ≥ N gastos del plan, desactiva la plantilla y no genera. Si el período ya tiene línea (id determinista o `recurringPeriodKey`), no duplica. Sigue pudiendo generar para `fixed_monthly` o planes parciales legados.

## Referencias de código

- Helpers de períodos/ids: `apps/mobile/lib/features/expenses/expense_installments.dart`
- Alta, backfill, listado y baja: `apps/mobile/lib/features/expenses/expenses_page.dart`
- Totales mensuales: `expense_lifecycle.dart` (`countsTowardEffectiveMonthly`)
- Job: `functions/src/scheduled/generateRecurringExpenses.ts`
- Reglas: `firestore.rules` → `recurringTemplates` / `expenses`
