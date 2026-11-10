import { createServerFn } from '@tanstack/react-start';
import { requireSupabaseAuth } from '@/integrations/supabase/auth-middleware';
import { z } from 'zod';

export const getWorkspace = createServerFn({ method: 'GET' }).middleware([requireSupabaseAuth]).handler(async ({ context }) => {
  const [{ data: profile, error: pe }, { data: roles, error: re }] = await Promise.all([
    context.supabase.from('profiles').select('*').eq('id', context.userId).maybeSingle(),
    context.supabase.from('user_roles').select('*, tenants(*)').eq('user_id', context.userId).eq('status', 'active'),
  ]);
  if (pe || re) throw new Error(pe?.message ?? re?.message);
  const selected = roles?.find(r => r.tenant_id === profile?.current_tenant_id) ?? roles?.[0];
  return { userId: context.userId, email: String(context.claims.email ?? ''), profile, tenant: selected?.tenants ?? null, role: selected?.role ?? null, membership: selected ?? null };
});

export const getOperations = createServerFn({ method: 'GET' }).middleware([requireSupabaseAuth]).inputValidator(z.object({ tenantId: z.string().uuid() })).handler(async ({ data, context }) => {
  const s = context.supabase;
  const t = data.tenantId;
  const [products, categories, customers, suppliers, warehouses, stock, movements, accounts, cash, sales, items, orders, orderItems, receipts, roles, approvals] = await Promise.all([
    s.from('products').select('*').eq('tenant_id',t).order('name'), s.from('categories').select('*').eq('tenant_id',t).order('name'),
    s.from('customers').select('*').eq('tenant_id',t).order('name'), s.from('suppliers').select('*').eq('tenant_id',t).order('name'),
    s.from('warehouses').select('*').eq('tenant_id',t).order('is_default',{ascending:false}), s.from('product_stock').select('*').eq('tenant_id',t),
    s.from('stock_movements').select('*').eq('tenant_id',t).order('created_at',{ascending:false}), s.from('cash_accounts').select('*').eq('tenant_id',t).order('created_at'),
    s.from('cash_transactions').select('*').eq('tenant_id',t).order('created_at',{ascending:false}), s.from('sales').select('*').eq('tenant_id',t).order('created_at',{ascending:false}),
    s.from('sale_items').select('*').eq('tenant_id',t), s.from('purchase_orders').select('*').eq('tenant_id',t).order('created_at',{ascending:false}),
    s.from('purchase_order_items').select('*').eq('tenant_id',t), s.from('goods_receipts').select('*').eq('tenant_id',t).order('created_at',{ascending:false}),
    s.from('user_roles').select('*').eq('tenant_id',t), s.from('approval_requests').select('*').eq('tenant_id',t),
  ]);
  for (const result of [products,categories,customers,suppliers,warehouses,stock,movements,accounts,cash,sales,items,orders,orderItems,receipts,roles,approvals]) if (result.error) throw new Error(result.error.message);
  return { products:products.data ?? [], categories:categories.data ?? [], customers:customers.data ?? [], suppliers:suppliers.data ?? [], warehouses:warehouses.data ?? [], stock:stock.data ?? [], movements:movements.data ?? [], accounts:accounts.data ?? [], cash:cash.data ?? [], sales:sales.data ?? [], items:items.data ?? [], orders:orders.data ?? [], orderItems:orderItems.data ?? [], receipts:receipts.data ?? [], roles:roles.data ?? [], approvals:approvals.data ?? [] };
});
export const getAudit = createServerFn({method:'GET'}).middleware([requireSupabaseAuth]).inputValidator(z.object({tenantId:z.string().uuid()})).handler(async ({data,context}) => {
  const {data:rows,error}=await context.supabase.from('audit_logs').select('*').eq('tenant_id',data.tenantId).order('created_at',{ascending:false}).limit(300);
  if(error) throw new Error(error.message); return rows ?? [];
});
export type Operations = Awaited<ReturnType<typeof getOperations>>;
