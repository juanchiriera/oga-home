import { describe, expect, it } from "vitest";

import {
  hasScheduledDayOfMonth,
  installmentExpenseDocId,
  installmentPlanIsFullyCovered,
  isTemplateGenerationDay,
  scheduledExpenseDocId,
  shouldDeferPeriodForStartKey,
} from "./generateRecurringExpenses.js";

describe("shouldDeferPeriodForStartKey", () => {
  it("no aplaza sin startPeriodKey", () => {
    expect(shouldDeferPeriodForStartKey("2026-03", null)).toBe(false);
    expect(shouldDeferPeriodForStartKey("2026-03", undefined)).toBe(false);
    expect(shouldDeferPeriodForStartKey("2026-03", "")).toBe(false);
  });

  it("ignora formato inválido", () => {
    expect(shouldDeferPeriodForStartKey("2026-03", "2026-3")).toBe(false);
    expect(shouldDeferPeriodForStartKey("2026-03", "bad")).toBe(false);
  });

  it("aplaza si el período es anterior al inicio", () => {
    expect(shouldDeferPeriodForStartKey("2026-03", "2026-04")).toBe(true);
    expect(shouldDeferPeriodForStartKey("2025-12", "2026-01")).toBe(true);
  });

  it("no aplaza en el mes de inicio o posterior", () => {
    expect(shouldDeferPeriodForStartKey("2026-04", "2026-04")).toBe(false);
    expect(shouldDeferPeriodForStartKey("2026-05", "2026-04")).toBe(false);
  });
});

describe("installmentExpenseDocId", () => {
  it("arma id determinista", () => {
    expect(installmentExpenseDocId("tpl1", "2026-04")).toBe(
      "installment_tpl1_2026-04",
    );
  });
});

describe("installmentPlanIsFullyCovered", () => {
  it("es true cuando hay al menos N gastos", () => {
    expect(installmentPlanIsFullyCovered(12, 12)).toBe(true);
    expect(installmentPlanIsFullyCovered(13, 12)).toBe(true);
    expect(installmentPlanIsFullyCovered(11, 12)).toBe(false);
    expect(installmentPlanIsFullyCovered(0, null)).toBe(false);
  });
});

describe("scheduledExpenseDocId", () => {
  it("arma id determinista", () => {
    expect(scheduledExpenseDocId("tpl1", "2026-04")).toBe("scheduled_tpl1_2026-04");
  });
});

describe("hasScheduledDayOfMonth / isTemplateGenerationDay", () => {
  it("valida rango 1–28", () => {
    expect(hasScheduledDayOfMonth(1)).toBe(true);
    expect(hasScheduledDayOfMonth(28)).toBe(true);
    expect(hasScheduledDayOfMonth(0)).toBe(false);
    expect(hasScheduledDayOfMonth(29)).toBe(false);
    expect(hasScheduledDayOfMonth(null)).toBe(false);
  });

  it("usa dayOfMonth cuando está seteado", () => {
    expect(isTemplateGenerationDay(2026, 3, 10, "month_start", 10)).toBe(true);
    expect(isTemplateGenerationDay(2026, 3, 1, "month_start", 10)).toBe(false);
  });

  it("cae a generationDay sin dayOfMonth", () => {
    expect(isTemplateGenerationDay(2026, 3, 1, "month_start", null)).toBe(true);
    expect(isTemplateGenerationDay(2026, 3, 31, "month_end", undefined)).toBe(true);
  });
});
