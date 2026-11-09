import { describe, expect, it } from "vitest";
import { can } from "./permissions";

describe("role permissions", () => {
  it("only the owner manages users", () => {
    expect(can("owner", "users.manage")).toBe(true);
    expect(can("manager", "users.manage")).toBe(false);
  });
  it("cashiers can sell but not approve purchases", () => {
    expect(can("cashier", "pos")).toBe(true);
    expect(can("cashier", "purchase.approve")).toBe(false);
  });
  it("auditors are read-only but can read the audit trail", () => {
    expect(can("auditor", "audit.read")).toBe(true);
    expect(can("auditor", "stock.write")).toBe(false);
    expect(can("auditor", "pos")).toBe(false);
  });
  it("warehouse staff can receive goods but not sell", () => {
    expect(can("warehouse", "purchase.receive")).toBe(true);
    expect(can("warehouse", "pos")).toBe(false);
  });
});
