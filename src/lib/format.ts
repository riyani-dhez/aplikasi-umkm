const idr = new Intl.NumberFormat("id-ID", { style: "currency", currency: "IDR", maximumFractionDigits: 0 });
const num = new Intl.NumberFormat("id-ID", { maximumFractionDigits: 3 });

export const rupiah = (v: number | string | null | undefined) => idr.format(Number(v ?? 0));
export const qty = (v: number | string | null | undefined) => num.format(Number(v ?? 0));
export const dateTime = (v: string | null | undefined) =>
  v ? new Date(v).toLocaleString("en-GB", { dateStyle: "medium", timeStyle: "short" }) : "—";
export const dateOnly = (v: string | null | undefined) =>
  v ? new Date(v).toLocaleDateString("en-GB", { dateStyle: "medium" }) : "—";

export function errMsg(e: unknown): string {
  if (e && typeof e === "object" && "message" in e) return String((e as { message: unknown }).message);
  return "Something went wrong";
}

export function startOfToday() {
  const d = new Date();
  d.setHours(0, 0, 0, 0);
  return d;
}
export function startOfMonth() {
  const d = new Date();
  return new Date(d.getFullYear(), d.getMonth(), 1);
}
