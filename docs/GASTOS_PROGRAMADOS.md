# Gastos programados (débito fijo mensual)

## Resumen funcional

Un **gasto programado** es un documento en `families/{familyId}/recurringTemplates` con `type: "fixed_monthly"`, `dayOfMonth` (1–28) y, opcionalmente, `amountPending: true`.

Casos típicos:

- Monto conocido (alquiler fijo): se materializa el gasto del mes cuando llega el día.
- Monto desconocido (expensas): la app muestra un recordatorio en **Gastos** e **Inicio** para cargar el valor; no se crea la línea hasta que el usuario lo ingresa.

El id del gasto es determinista: `scheduled_{templateId}_{YYYY-MM}`.

## Campos de la plantilla

| Campo | Uso |
|--------|-----|
| `active` | Si es `false`, no se generan más cargos ni recordatorios. |
| `amount` | Monto del cargo; puede ser `0` si `amountPending` es true. |
| `amountPending` | Si es `true`, no se materializa automáticamente; hay que cargar el monto. |
| `dayOfMonth` | Día civil 1–28 (en meses cortos se clamp al último día). |
| `generationDay` | `"month_start"` en altas nuevas (compatibilidad con reglas / job legado). |
| `startPeriodKey` | Primer mes `YYYY-MM` en el que aplica. |
| `categoryKey`, `paymentMethodId`, `currency`, `merchant`, `note` | Igual que un gasto manual. |
| `type` | `"fixed_monthly"`. |

## Reglas de negocio

1. **Recordatorio**: plantilla activa, `amountPending`, día del mes ya alcanzado en el período visto, y sin gasto no cancelado de ese `recurringTemplateId` + `recurringPeriodKey`.
2. **Materialización con monto conocido**: al abrir Gastos (y el job diario) crea el gasto del mes actual si el día ya llegó.
3. **Carga de monto**: crea el gasto del período con el valor ingresado; la plantilla sigue con `amountPending` para el mes siguiente (útil para expensas).
4. **Detener**: `active: false`; los gastos ya creados se mantienen.
5. **Job** `generateRecurringExpenses`: ignora `amountPending`; con `dayOfMonth` genera el día correspondiente usando id `scheduled_…`.

## Referencias de código

- Helpers: `apps/mobile/lib/features/expenses/expense_scheduled.dart`
- Alta, recordatorios, carga de monto: `expenses_page.dart`, `scheduled_plans_page.dart`, `home_dashboard_page.dart`
- Job: `functions/src/scheduled/generateRecurringExpenses.ts`
- Reglas: `firestore.rules` → `recurringTemplates` (`amountPending`, `dayOfMonth`)
