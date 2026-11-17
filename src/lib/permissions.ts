export type AppRole = "owner" | "manager" | "cashier" | "warehouse" | "accountant" | "sales" | "auditor";

export const ROLES: AppRole[] = ["owner", "manager", "cashier", "warehouse", "accountant", "sales", "auditor"];

export const ROLE_LABEL: Record<AppRole, string> = {
  owner: "Owner",
  manager: "Manager",
  cashier: "Cashier",
  warehouse: "Warehouse Staff",
  accountant: "Accountant",
  sales: "Sales",
  auditor: "Auditor",
};

export type Permission =
  | "master.write"
  | "customers.write"
  | "stock.write"
  | "cash.write"
  | "cash.accounts"
  | "pos"
  | "purchase.write"
  | "purchase.approve"
  | "purchase.receive"
  | "audit.read"
  | "users.manage"
  | "business.edit";

// Mirrors the database row-level rules; the database is the final authority.
const MATRIX: Record<Permission, AppRole[]> = {
  "master.write": ["owner", "manager", "warehouse"],
  "customers.write": ["owner", "manager", "cashier"],
  "stock.write": ["owner", "manager", "warehouse"],
  "cash.write": ["owner", "manager", "cashier", "accountant"],
  "cash.accounts": ["owner", "manager", "accountant"],
  pos: ["owner", "manager", "cashier"],
  "purchase.write": ["owner", "manager", "warehouse"],
  "purchase.approve": ["owner", "manager"],
  "purchase.receive": ["owner", "manager", "warehouse"],
  "audit.read": ["owner", "manager", "accountant", "auditor"],
  "users.manage": ["owner"],
  "business.edit": ["owner"],
};

export function can(role: AppRole | null | undefined, perm: Permission): boolean {
  if (!role) return false;
  return MATRIX[perm].includes(role);
}
