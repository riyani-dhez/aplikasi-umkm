
-- ===================== ENUMS =====================
CREATE TYPE public.app_role AS ENUM ('owner','manager','cashier','warehouse','accountant','auditor');
CREATE TYPE public.business_type AS ENUM ('trading','manufacturing','service','project');

-- ===================== CORE =====================
CREATE TABLE public.tenants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  business_type public.business_type NOT NULL,
  industry text,
  tax_number text,
  address text,
  phone text,
  currency text NOT NULL DEFAULT 'IDR',
  margin_threshold numeric NOT NULL DEFAULT 15,
  created_by uuid NOT NULL DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name text,
  phone text,
  current_tenant_id uuid REFERENCES public.tenants(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.user_roles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  role public.app_role NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, user_id)
);

CREATE TABLE public.doc_sequences (
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  prefix text NOT NULL,
  period text NOT NULL,
  last_value integer NOT NULL DEFAULT 0,
  PRIMARY KEY (tenant_id, prefix, period)
);

-- ===================== MASTER DATA =====================
CREATE TABLE public.categories (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  name text NOT NULL,
  description text,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, name)
);

CREATE TABLE public.products (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  code text NOT NULL,
  barcode text,
  name text NOT NULL,
  category_id uuid REFERENCES public.categories(id) ON DELETE SET NULL,
  unit text NOT NULL DEFAULT 'pcs',
  selling_price numeric(18,2) NOT NULL DEFAULT 0 CHECK (selling_price >= 0),
  cost_price numeric(18,2) NOT NULL DEFAULT 0 CHECK (cost_price >= 0),
  min_stock numeric(18,3) NOT NULL DEFAULT 0,
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active','inactive')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, code)
);
CREATE INDEX ON public.products (tenant_id, barcode);

CREATE TABLE public.customers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  name text NOT NULL,
  phone text,
  email text,
  loyalty_points integer NOT NULL DEFAULT 0,
  customer_group text NOT NULL DEFAULT 'General',
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.suppliers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  name text NOT NULL,
  phone text,
  email text,
  address text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.warehouses (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  name text NOT NULL,
  location text,
  is_default boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.employees (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  name text NOT NULL,
  position text,
  department text,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- ===================== INVENTORY =====================
CREATE TABLE public.product_stock (
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  product_id uuid NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
  warehouse_id uuid NOT NULL REFERENCES public.warehouses(id) ON DELETE CASCADE,
  quantity numeric(18,3) NOT NULL DEFAULT 0,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (product_id, warehouse_id)
);

CREATE TABLE public.stock_movements (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  product_id uuid NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
  warehouse_id uuid NOT NULL REFERENCES public.warehouses(id) ON DELETE CASCADE,
  movement_type text NOT NULL CHECK (movement_type IN ('in','out','adjustment','sale','purchase_receipt','transfer_in','transfer_out','opname')),
  quantity numeric(18,3) NOT NULL CHECK (quantity <> 0),
  unit_cost numeric(18,2),
  reference_type text,
  reference_id uuid,
  notes text,
  created_by uuid DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON public.stock_movements (tenant_id, product_id, created_at);

-- ===================== CASH =====================
CREATE TABLE public.cash_accounts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  name text NOT NULL,
  account_type text NOT NULL CHECK (account_type IN ('cash','bank','qris','ewallet')),
  balance numeric(18,2) NOT NULL DEFAULT 0,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.cash_transactions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  cash_account_id uuid NOT NULL REFERENCES public.cash_accounts(id) ON DELETE CASCADE,
  txn_type text NOT NULL CHECK (txn_type IN ('in','out')),
  amount numeric(18,2) NOT NULL CHECK (amount > 0),
  category text NOT NULL DEFAULT 'General',
  description text,
  reference_type text,
  reference_id uuid,
  txn_date timestamptz NOT NULL DEFAULT now(),
  created_by uuid DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON public.cash_transactions (tenant_id, txn_date);

-- ===================== SALES =====================
CREATE TABLE public.sales (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  invoice_no text NOT NULL,
  receipt_no text NOT NULL,
  customer_id uuid REFERENCES public.customers(id) ON DELETE SET NULL,
  warehouse_id uuid NOT NULL REFERENCES public.warehouses(id),
  subtotal numeric(18,2) NOT NULL DEFAULT 0,
  discount numeric(18,2) NOT NULL DEFAULT 0,
  tax_rate numeric(6,2) NOT NULL DEFAULT 0,
  tax numeric(18,2) NOT NULL DEFAULT 0,
  total numeric(18,2) NOT NULL DEFAULT 0,
  cost_total numeric(18,2) NOT NULL DEFAULT 0,
  payment_method text NOT NULL CHECK (payment_method IN ('cash','bank','qris','ewallet')),
  cash_account_id uuid REFERENCES public.cash_accounts(id),
  amount_paid numeric(18,2) NOT NULL DEFAULT 0,
  change_amount numeric(18,2) NOT NULL DEFAULT 0,
  notes text,
  status text NOT NULL DEFAULT 'completed',
  created_by uuid DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, invoice_no)
);
CREATE INDEX ON public.sales (tenant_id, created_at);

CREATE TABLE public.sale_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  sale_id uuid NOT NULL REFERENCES public.sales(id) ON DELETE CASCADE,
  product_id uuid NOT NULL REFERENCES public.products(id),
  product_name text NOT NULL,
  quantity numeric(18,3) NOT NULL CHECK (quantity > 0),
  unit_price numeric(18,2) NOT NULL,
  discount numeric(18,2) NOT NULL DEFAULT 0,
  cost_price numeric(18,2) NOT NULL DEFAULT 0,
  line_total numeric(18,2) NOT NULL
);

-- ===================== PURCHASING =====================
CREATE TABLE public.purchase_orders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  po_number text,
  supplier_id uuid NOT NULL REFERENCES public.suppliers(id),
  warehouse_id uuid NOT NULL REFERENCES public.warehouses(id),
  order_date date NOT NULL DEFAULT current_date,
  expected_date date,
  status text NOT NULL DEFAULT 'pending_approval' CHECK (status IN ('draft','pending_approval','approved','partially_received','received','cancelled')),
  total numeric(18,2) NOT NULL DEFAULT 0,
  notes text,
  approved_by uuid,
  approved_at timestamptz,
  created_by uuid DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, po_number)
);

CREATE TABLE public.purchase_order_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  po_id uuid NOT NULL REFERENCES public.purchase_orders(id) ON DELETE CASCADE,
  product_id uuid NOT NULL REFERENCES public.products(id),
  quantity numeric(18,3) NOT NULL CHECK (quantity > 0),
  unit_cost numeric(18,2) NOT NULL DEFAULT 0 CHECK (unit_cost >= 0),
  received_qty numeric(18,3) NOT NULL DEFAULT 0
);

CREATE TABLE public.goods_receipts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  gr_number text NOT NULL,
  po_id uuid NOT NULL REFERENCES public.purchase_orders(id) ON DELETE CASCADE,
  warehouse_id uuid NOT NULL REFERENCES public.warehouses(id),
  received_date timestamptz NOT NULL DEFAULT now(),
  notes text,
  created_by uuid DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.goods_receipt_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  gr_id uuid NOT NULL REFERENCES public.goods_receipts(id) ON DELETE CASCADE,
  po_item_id uuid NOT NULL REFERENCES public.purchase_order_items(id),
  product_id uuid NOT NULL REFERENCES public.products(id),
  quantity numeric(18,3) NOT NULL CHECK (quantity > 0),
  unit_cost numeric(18,2) NOT NULL DEFAULT 0
);

-- ===================== AUDIT =====================
CREATE TABLE public.audit_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  table_name text NOT NULL,
  record_id uuid,
  action text NOT NULL CHECK (action IN ('INSERT','UPDATE','DELETE')),
  old_data jsonb,
  new_data jsonb,
  user_id uuid,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON public.audit_logs (tenant_id, created_at DESC);

-- ===================== FUTURE MODULES (structures) =====================
CREATE TABLE public.chart_of_accounts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  code text NOT NULL,
  name text NOT NULL,
  account_class text NOT NULL CHECK (account_class IN ('asset','liability','equity','revenue','expense')),
  parent_id uuid REFERENCES public.chart_of_accounts(id) ON DELETE SET NULL,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, code)
);

CREATE TABLE public.journal_entries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  entry_no text NOT NULL,
  entry_date date NOT NULL DEFAULT current_date,
  description text,
  reference_type text,
  reference_id uuid,
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','posted','void')),
  created_by uuid DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.journal_lines (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  entry_id uuid NOT NULL REFERENCES public.journal_entries(id) ON DELETE CASCADE,
  account_id uuid NOT NULL REFERENCES public.chart_of_accounts(id),
  debit numeric(18,2) NOT NULL DEFAULT 0,
  credit numeric(18,2) NOT NULL DEFAULT 0,
  memo text
);

CREATE TABLE public.raw_materials (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  code text NOT NULL,
  name text NOT NULL,
  unit text NOT NULL DEFAULT 'kg',
  unit_cost numeric(18,2) NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, code)
);

CREATE TABLE public.bill_of_materials (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  product_id uuid NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
  material_id uuid NOT NULL REFERENCES public.raw_materials(id) ON DELETE CASCADE,
  quantity numeric(18,4) NOT NULL CHECK (quantity > 0)
);

CREATE TABLE public.overhead_costs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  cost_type text NOT NULL,
  amount numeric(18,2) NOT NULL DEFAULT 0,
  period text NOT NULL,
  allocation_basis text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.approval_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  request_type text NOT NULL,
  reference_type text,
  reference_id uuid,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','approved','rejected')),
  requested_by uuid DEFAULT auth.uid(),
  decided_by uuid,
  decided_at timestamptz,
  notes text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.risk_alerts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  alert_type text NOT NULL,
  severity text NOT NULL DEFAULT 'medium' CHECK (severity IN ('low','medium','high','critical')),
  message text NOT NULL,
  reference_type text,
  reference_id uuid,
  resolved boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- ===================== GRANTS =====================
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['tenants','profiles','user_roles','doc_sequences','categories','products','customers','suppliers','warehouses','employees','product_stock','stock_movements','cash_accounts','cash_transactions','sales','sale_items','purchase_orders','purchase_order_items','goods_receipts','goods_receipt_items','audit_logs','chart_of_accounts','journal_entries','journal_lines','raw_materials','bill_of_materials','overhead_costs','approval_requests','risk_alerts']
  LOOP
    EXECUTE format('GRANT SELECT, INSERT, UPDATE, DELETE ON public.%I TO authenticated', t);
    EXECUTE format('GRANT ALL ON public.%I TO service_role', t);
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t);
  END LOOP;
END $$;

-- ===================== HELPER FUNCTIONS =====================
CREATE OR REPLACE FUNCTION public.is_tenant_member(_tenant uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (SELECT 1 FROM public.user_roles WHERE tenant_id = _tenant AND user_id = auth.uid())
$$;

CREATE OR REPLACE FUNCTION public.has_tenant_role(_tenant uuid, _roles public.app_role[])
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (SELECT 1 FROM public.user_roles WHERE tenant_id = _tenant AND user_id = auth.uid() AND role = ANY(_roles))
$$;

CREATE OR REPLACE FUNCTION public.next_doc_number(_tenant uuid, _prefix text)
RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _period text := to_char(now() AT TIME ZONE 'Asia/Jakarta', 'YYYYMMDD'); _v integer;
BEGIN
  INSERT INTO public.doc_sequences (tenant_id, prefix, period, last_value) VALUES (_tenant, _prefix, _period, 1)
  ON CONFLICT (tenant_id, prefix, period) DO UPDATE SET last_value = doc_sequences.last_value + 1
  RETURNING last_value INTO _v;
  RETURN _prefix || '-' || _period || '-' || lpad(_v::text, 4, '0');
END $$;
REVOKE EXECUTE ON FUNCTION public.next_doc_number(uuid, text) FROM PUBLIC, anon, authenticated;

-- ===================== POLICIES =====================
CREATE POLICY "Members view tenant" ON public.tenants FOR SELECT TO authenticated USING (public.is_tenant_member(id));
CREATE POLICY "Owners update tenant" ON public.tenants FOR UPDATE TO authenticated USING (public.has_tenant_role(id, ARRAY['owner']::public.app_role[])) WITH CHECK (public.has_tenant_role(id, ARRAY['owner']::public.app_role[]));

CREATE POLICY "Own profile select" ON public.profiles FOR SELECT TO authenticated USING (id = auth.uid());
CREATE POLICY "Own profile update" ON public.profiles FOR UPDATE TO authenticated USING (id = auth.uid()) WITH CHECK (id = auth.uid() AND (current_tenant_id IS NULL OR public.is_tenant_member(current_tenant_id)));
CREATE POLICY "Own profile insert" ON public.profiles FOR INSERT TO authenticated WITH CHECK (id = auth.uid());

CREATE POLICY "Members view roles" ON public.user_roles FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.is_tenant_member(tenant_id));

-- Read policies for all tenant-scoped tables
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['categories','products','customers','suppliers','warehouses','employees','product_stock','stock_movements','cash_accounts','cash_transactions','sales','sale_items','purchase_orders','purchase_order_items','goods_receipts','goods_receipt_items','chart_of_accounts','journal_entries','journal_lines','raw_materials','bill_of_materials','overhead_costs','approval_requests','risk_alerts']
  LOOP
    EXECUTE format('CREATE POLICY "Members read" ON public.%I FOR SELECT TO authenticated USING (public.is_tenant_member(tenant_id))', t);
  END LOOP;
END $$;

CREATE POLICY "Governance roles read audit" ON public.audit_logs FOR SELECT TO authenticated
  USING (public.has_tenant_role(tenant_id, ARRAY['owner','manager','accountant','auditor']::public.app_role[]));

-- Full write policies (insert/update/delete) by role group
DO $$
DECLARE r record;
BEGIN
  FOR r IN SELECT * FROM (VALUES
    ('categories', 'owner,manager,warehouse'),
    ('products', 'owner,manager,warehouse'),
    ('warehouses', 'owner,manager,warehouse'),
    ('customers', 'owner,manager,cashier'),
    ('suppliers', 'owner,manager,warehouse'),
    ('employees', 'owner,manager'),
    ('cash_accounts', 'owner,manager,accountant'),
    ('purchase_orders', 'owner,manager,warehouse'),
    ('purchase_order_items', 'owner,manager,warehouse'),
    ('chart_of_accounts', 'owner,manager,accountant'),
    ('journal_entries', 'owner,manager,accountant'),
    ('journal_lines', 'owner,manager,accountant'),
    ('raw_materials', 'owner,manager,accountant'),
    ('bill_of_materials', 'owner,manager,accountant'),
    ('overhead_costs', 'owner,manager,accountant'),
    ('approval_requests', 'owner,manager'),
    ('risk_alerts', 'owner,manager,auditor')
  ) AS v(tbl, roles)
  LOOP
    EXECUTE format('CREATE POLICY "Role insert" ON public.%I FOR INSERT TO authenticated WITH CHECK (public.has_tenant_role(tenant_id, string_to_array(%L, '','')::public.app_role[]))', r.tbl, r.roles);
    EXECUTE format('CREATE POLICY "Role update" ON public.%I FOR UPDATE TO authenticated USING (public.has_tenant_role(tenant_id, string_to_array(%L, '','')::public.app_role[])) WITH CHECK (public.has_tenant_role(tenant_id, string_to_array(%L, '','')::public.app_role[]))', r.tbl, r.roles, r.roles);
    EXECUTE format('CREATE POLICY "Role delete" ON public.%I FOR DELETE TO authenticated USING (public.has_tenant_role(tenant_id, string_to_array(%L, '','')::public.app_role[]))', r.tbl, r.roles);
  END LOOP;
END $$;

-- Append-only ledgers
CREATE POLICY "Role insert" ON public.stock_movements FOR INSERT TO authenticated
  WITH CHECK (public.has_tenant_role(tenant_id, ARRAY['owner','manager','warehouse']::public.app_role[]) AND movement_type IN ('in','out','adjustment','opname'));
CREATE POLICY "Role insert" ON public.cash_transactions FOR INSERT TO authenticated
  WITH CHECK (public.has_tenant_role(tenant_id, ARRAY['owner','manager','cashier','accountant']::public.app_role[]));

-- ===================== TRIGGERS =====================
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name) VALUES (NEW.id, COALESCE(NEW.raw_user_meta_data->>'full_name', split_part(NEW.email, '@', 1)))
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END $$;
CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Stock ledger -> balance
CREATE OR REPLACE FUNCTION public.apply_stock_movement()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE id = NEW.product_id AND tenant_id = NEW.tenant_id)
     OR NOT EXISTS (SELECT 1 FROM public.warehouses WHERE id = NEW.warehouse_id AND tenant_id = NEW.tenant_id) THEN
    RAISE EXCEPTION 'Product or warehouse does not belong to this business';
  END IF;
  INSERT INTO public.product_stock (tenant_id, product_id, warehouse_id, quantity, updated_at)
  VALUES (NEW.tenant_id, NEW.product_id, NEW.warehouse_id, NEW.quantity, now())
  ON CONFLICT (product_id, warehouse_id) DO UPDATE SET quantity = product_stock.quantity + EXCLUDED.quantity, updated_at = now();
  RETURN NEW;
END $$;
CREATE TRIGGER trg_apply_stock AFTER INSERT ON public.stock_movements FOR EACH ROW EXECUTE FUNCTION public.apply_stock_movement();

-- Cash ledger -> balance
CREATE OR REPLACE FUNCTION public.apply_cash_transaction()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _bal numeric;
BEGIN
  SELECT balance INTO _bal FROM public.cash_accounts WHERE id = NEW.cash_account_id AND tenant_id = NEW.tenant_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Cash account does not belong to this business'; END IF;
  IF NEW.txn_type = 'out' AND _bal < NEW.amount THEN
    RAISE EXCEPTION 'Insufficient balance in cash account (available %)', _bal;
  END IF;
  UPDATE public.cash_accounts SET balance = balance + CASE WHEN NEW.txn_type = 'in' THEN NEW.amount ELSE -NEW.amount END
  WHERE id = NEW.cash_account_id;
  RETURN NEW;
END $$;
CREATE TRIGGER trg_apply_cash AFTER INSERT ON public.cash_transactions FOR EACH ROW EXECUTE FUNCTION public.apply_cash_transaction();

-- PO number + totals
CREATE OR REPLACE FUNCTION public.set_po_number()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NEW.po_number IS NULL OR NEW.po_number = '' THEN NEW.po_number := public.next_doc_number(NEW.tenant_id, 'PO'); END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trg_po_number BEFORE INSERT ON public.purchase_orders FOR EACH ROW EXECUTE FUNCTION public.set_po_number();

CREATE OR REPLACE FUNCTION public.recalc_po_total()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _po uuid := COALESCE(NEW.po_id, OLD.po_id);
BEGIN
  UPDATE public.purchase_orders SET total = COALESCE((SELECT sum(quantity * unit_cost) FROM public.purchase_order_items WHERE po_id = _po), 0) WHERE id = _po;
  RETURN NULL;
END $$;
CREATE TRIGGER trg_po_total AFTER INSERT OR UPDATE OR DELETE ON public.purchase_order_items FOR EACH ROW EXECUTE FUNCTION public.recalc_po_total();

-- Only managers/owners can approve a PO
CREATE OR REPLACE FUNCTION public.guard_po_status()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NEW.status IS DISTINCT FROM OLD.status AND NEW.status = 'approved' AND OLD.status IN ('draft','pending_approval') THEN
    IF NOT public.has_tenant_role(NEW.tenant_id, ARRAY['owner','manager']::public.app_role[]) THEN
      RAISE EXCEPTION 'Only an owner or manager can approve purchase orders';
    END IF;
    IF OLD.created_by = auth.uid() AND NOT public.has_tenant_role(NEW.tenant_id, ARRAY['owner']::public.app_role[]) THEN
      RAISE EXCEPTION 'Segregation of duties: you cannot approve your own purchase order';
    END IF;
    NEW.approved_by := auth.uid();
    NEW.approved_at := now();
  END IF;
  IF NEW.status IS DISTINCT FROM OLD.status AND NEW.status IN ('partially_received','received') AND current_setting('app.gr', true) IS DISTINCT FROM '1' THEN
    RAISE EXCEPTION 'Receive status is set by goods receipts only';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trg_po_guard BEFORE UPDATE ON public.purchase_orders FOR EACH ROW EXECUTE FUNCTION public.guard_po_status();

-- updated_at
CREATE OR REPLACE FUNCTION public.touch_updated_at()
RETURNS trigger LANGUAGE plpgsql SET search_path = public AS $$
BEGIN NEW.updated_at := now(); RETURN NEW; END $$;
CREATE TRIGGER trg_touch_products BEFORE UPDATE ON public.products FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();
CREATE TRIGGER trg_touch_tenants BEFORE UPDATE ON public.tenants FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();
CREATE TRIGGER trg_touch_profiles BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();

-- Audit trail
CREATE OR REPLACE FUNCTION public.audit_trigger()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _row jsonb; _tenant uuid;
BEGIN
  _row := CASE WHEN TG_OP = 'DELETE' THEN to_jsonb(OLD) ELSE to_jsonb(NEW) END;
  _tenant := CASE WHEN TG_TABLE_NAME = 'tenants' THEN (_row->>'id')::uuid ELSE (_row->>'tenant_id')::uuid END;
  IF TG_OP = 'DELETE' AND TG_TABLE_NAME <> 'tenants' AND NOT EXISTS (SELECT 1 FROM public.tenants WHERE id = _tenant) THEN
    RETURN OLD;
  END IF;
  IF TG_OP = 'DELETE' AND TG_TABLE_NAME = 'tenants' THEN RETURN OLD; END IF;
  INSERT INTO public.audit_logs (tenant_id, table_name, record_id, action, old_data, new_data, user_id)
  VALUES (_tenant, TG_TABLE_NAME, (_row->>'id')::uuid, TG_OP,
    CASE WHEN TG_OP IN ('UPDATE','DELETE') THEN to_jsonb(OLD) END,
    CASE WHEN TG_OP IN ('INSERT','UPDATE') THEN to_jsonb(NEW) END,
    auth.uid());
  RETURN COALESCE(NEW, OLD);
END $$;

DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['tenants','user_roles','categories','products','customers','suppliers','warehouses','employees','stock_movements','cash_accounts','cash_transactions','sales','purchase_orders','purchase_order_items','goods_receipts','chart_of_accounts','journal_entries','approval_requests']
  LOOP
    EXECUTE format('CREATE TRIGGER trg_audit AFTER INSERT OR UPDATE OR DELETE ON public.%I FOR EACH ROW EXECUTE FUNCTION public.audit_trigger()', t);
  END LOOP;
END $$;

-- ===================== VIEW =====================
CREATE VIEW public.v_stock WITH (security_invoker = true) AS
SELECT ps.tenant_id, ps.product_id, ps.warehouse_id, ps.quantity, p.code, p.name AS product_name, p.unit, p.min_stock, p.cost_price, p.selling_price, p.category_id,
       w.name AS warehouse_name, (ps.quantity * p.cost_price) AS stock_value, ps.updated_at
FROM public.product_stock ps
JOIN public.products p ON p.id = ps.product_id
JOIN public.warehouses w ON w.id = ps.warehouse_id;
GRANT SELECT ON public.v_stock TO authenticated;

-- ===================== RPCs =====================
CREATE OR REPLACE FUNCTION public.create_business(_name text, _type public.business_type, _industry text, _tax_number text, _address text, _phone text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _t uuid; _uid uuid := auth.uid();
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'Not signed in'; END IF;
  IF coalesce(trim(_name), '') = '' THEN RAISE EXCEPTION 'Business name is required'; END IF;
  INSERT INTO public.tenants (name, business_type, industry, tax_number, address, phone, created_by)
  VALUES (trim(_name), _type, _industry, _tax_number, _address, _phone, _uid) RETURNING id INTO _t;
  INSERT INTO public.user_roles (tenant_id, user_id, role) VALUES (_t, _uid, 'owner');
  INSERT INTO public.warehouses (tenant_id, name, location, is_default) VALUES (_t, 'Main Warehouse', _address, true);
  INSERT INTO public.cash_accounts (tenant_id, name, account_type) VALUES
    (_t, 'Cash Register', 'cash'), (_t, 'Bank Account', 'bank'), (_t, 'QRIS', 'qris'), (_t, 'E-Wallet', 'ewallet');
  INSERT INTO public.categories (tenant_id, name) VALUES (_t, 'General');
  INSERT INTO public.chart_of_accounts (tenant_id, code, name, account_class) VALUES
    (_t,'1100','Cash & Bank','asset'),(_t,'1200','Accounts Receivable','asset'),(_t,'1300','Inventory','asset'),
    (_t,'2100','Accounts Payable','liability'),(_t,'3100','Owner Equity','equity'),
    (_t,'4100','Sales Revenue','revenue'),(_t,'5100','Cost of Goods Sold','expense'),(_t,'6100','Operating Expenses','expense');
  INSERT INTO public.profiles (id, current_tenant_id) VALUES (_uid, _t)
  ON CONFLICT (id) DO UPDATE SET current_tenant_id = _t;
  RETURN _t;
END $$;
REVOKE EXECUTE ON FUNCTION public.create_business(text, public.business_type, text, text, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_business(text, public.business_type, text, text, text, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.create_sale(_tenant uuid, _payload jsonb)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  _sale uuid; _item jsonb; _p record; _qty numeric; _price numeric; _idisc numeric; _line numeric;
  _subtotal numeric := 0; _cost numeric := 0; _discount numeric := COALESCE((_payload->>'discount')::numeric, 0);
  _tax_rate numeric := COALESCE((_payload->>'tax_rate')::numeric, 0); _tax numeric; _total numeric;
  _method text := _payload->>'payment_method'; _wh uuid := NULLIF(_payload->>'warehouse_id','')::uuid;
  _acct uuid; _paid numeric; _inv text; _rcp text;
BEGIN
  IF NOT public.has_tenant_role(_tenant, ARRAY['owner','manager','cashier']::public.app_role[]) THEN
    RAISE EXCEPTION 'You are not allowed to record sales';
  END IF;
  IF jsonb_array_length(COALESCE(_payload->'items','[]'::jsonb)) = 0 THEN RAISE EXCEPTION 'Cart is empty'; END IF;
  IF _method NOT IN ('cash','bank','qris','ewallet') THEN RAISE EXCEPTION 'Invalid payment method'; END IF;
  IF _discount < 0 OR _tax_rate < 0 OR _tax_rate > 100 THEN RAISE EXCEPTION 'Invalid discount or tax'; END IF;
  IF _wh IS NULL THEN SELECT id INTO _wh FROM public.warehouses WHERE tenant_id = _tenant ORDER BY is_default DESC, created_at LIMIT 1; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.warehouses WHERE id = _wh AND tenant_id = _tenant) THEN RAISE EXCEPTION 'Invalid warehouse'; END IF;
  SELECT id INTO _acct FROM public.cash_accounts WHERE tenant_id = _tenant AND account_type = _method AND is_active ORDER BY created_at LIMIT 1;
  IF _acct IS NULL THEN RAISE EXCEPTION 'No active cash account for this payment method'; END IF;

  _inv := public.next_doc_number(_tenant, 'INV');
  _rcp := public.next_doc_number(_tenant, 'RCP');
  INSERT INTO public.sales (tenant_id, invoice_no, receipt_no, customer_id, warehouse_id, payment_method, cash_account_id, notes, discount, tax_rate)
  VALUES (_tenant, _inv, _rcp, NULLIF(_payload->>'customer_id','')::uuid, _wh, _method, _acct, _payload->>'notes', _discount, _tax_rate)
  RETURNING id INTO _sale;

  FOR _item IN SELECT * FROM jsonb_array_elements(_payload->'items') LOOP
    SELECT id, name, selling_price, cost_price INTO _p FROM public.products
      WHERE id = (_item->>'product_id')::uuid AND tenant_id = _tenant AND status = 'active';
    IF NOT FOUND THEN RAISE EXCEPTION 'Product not found or inactive'; END IF;
    _qty := (_item->>'quantity')::numeric;
    IF _qty IS NULL OR _qty <= 0 THEN RAISE EXCEPTION 'Invalid quantity'; END IF;
    _price := _p.selling_price;
    _idisc := GREATEST(COALESCE((_item->>'discount')::numeric, 0), 0);
    _line := _qty * _price - _idisc;
    IF _line < 0 THEN RAISE EXCEPTION 'Item discount exceeds line amount'; END IF;
    _subtotal := _subtotal + _line;
    _cost := _cost + _qty * _p.cost_price;
    INSERT INTO public.sale_items (tenant_id, sale_id, product_id, product_name, quantity, unit_price, discount, cost_price, line_total)
    VALUES (_tenant, _sale, _p.id, _p.name, _qty, _price, _idisc, _p.cost_price, _line);
    INSERT INTO public.stock_movements (tenant_id, product_id, warehouse_id, movement_type, quantity, unit_cost, reference_type, reference_id, notes)
    VALUES (_tenant, _p.id, _wh, 'sale', -_qty, _p.cost_price, 'sale', _sale, _inv);
  END LOOP;

  IF _discount > _subtotal THEN RAISE EXCEPTION 'Discount exceeds subtotal'; END IF;
  _tax := round((_subtotal - _discount) * _tax_rate / 100, 0);
  _total := _subtotal - _discount + _tax;
  _paid := COALESCE((_payload->>'amount_paid')::numeric, _total);
  IF _paid < _total THEN RAISE EXCEPTION 'Amount paid is less than total'; END IF;

  UPDATE public.sales SET subtotal = _subtotal, tax = _tax, total = _total, cost_total = _cost,
    amount_paid = _paid, change_amount = _paid - _total WHERE id = _sale;

  IF _total > 0 THEN
    INSERT INTO public.cash_transactions (tenant_id, cash_account_id, txn_type, amount, category, description, reference_type, reference_id)
    VALUES (_tenant, _acct, 'in', _total, 'Sales', 'POS sale ' || _inv, 'sale', _sale);
  END IF;

  IF NULLIF(_payload->>'customer_id','') IS NOT NULL THEN
    UPDATE public.customers SET loyalty_points = loyalty_points + floor(_total / 10000)::int
    WHERE id = (_payload->>'customer_id')::uuid AND tenant_id = _tenant;
  END IF;
  RETURN _sale;
END $$;
REVOKE EXECUTE ON FUNCTION public.create_sale(uuid, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_sale(uuid, jsonb) TO authenticated;

CREATE OR REPLACE FUNCTION public.receive_goods(_po uuid, _items jsonb, _notes text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _o record; _gr uuid; _it jsonb; _pi record; _qty numeric; _onhand numeric; _all_done boolean;
BEGIN
  SELECT * INTO _o FROM public.purchase_orders WHERE id = _po FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Purchase order not found'; END IF;
  IF NOT public.has_tenant_role(_o.tenant_id, ARRAY['owner','manager','warehouse']::public.app_role[]) THEN
    RAISE EXCEPTION 'You are not allowed to receive goods';
  END IF;
  IF _o.status NOT IN ('approved','partially_received') THEN RAISE EXCEPTION 'Purchase order must be approved before receiving'; END IF;

  INSERT INTO public.goods_receipts (tenant_id, gr_number, po_id, warehouse_id, notes)
  VALUES (_o.tenant_id, public.next_doc_number(_o.tenant_id, 'GR'), _po, _o.warehouse_id, _notes) RETURNING id INTO _gr;

  FOR _it IN SELECT * FROM jsonb_array_elements(_items) LOOP
    _qty := COALESCE((_it->>'quantity')::numeric, 0);
    CONTINUE WHEN _qty <= 0;
    SELECT * INTO _pi FROM public.purchase_order_items WHERE id = (_it->>'po_item_id')::uuid AND po_id = _po FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'PO line not found'; END IF;
    IF _pi.received_qty + _qty > _pi.quantity THEN RAISE EXCEPTION 'Received quantity exceeds ordered quantity'; END IF;
    INSERT INTO public.goods_receipt_items (tenant_id, gr_id, po_item_id, product_id, quantity, unit_cost)
    VALUES (_o.tenant_id, _gr, _pi.id, _pi.product_id, _qty, _pi.unit_cost);
    UPDATE public.purchase_order_items SET received_qty = received_qty + _qty WHERE id = _pi.id;
    -- moving average cost
    SELECT COALESCE(sum(quantity), 0) INTO _onhand FROM public.product_stock WHERE product_id = _pi.product_id;
    UPDATE public.products SET cost_price = CASE WHEN GREATEST(_onhand,0) + _qty > 0
      THEN round((GREATEST(_onhand,0) * cost_price + _qty * _pi.unit_cost) / (GREATEST(_onhand,0) + _qty), 2) ELSE _pi.unit_cost END
      WHERE id = _pi.product_id;
    INSERT INTO public.stock_movements (tenant_id, product_id, warehouse_id, movement_type, quantity, unit_cost, reference_type, reference_id, notes)
    VALUES (_o.tenant_id, _pi.product_id, _o.warehouse_id, 'purchase_receipt', _qty, _pi.unit_cost, 'goods_receipt', _gr, _o.po_number);
  END LOOP;

  IF NOT EXISTS (SELECT 1 FROM public.goods_receipt_items WHERE gr_id = _gr) THEN RAISE EXCEPTION 'Enter at least one received quantity'; END IF;

  SELECT bool_and(received_qty >= quantity) INTO _all_done FROM public.purchase_order_items WHERE po_id = _po;
  PERFORM set_config('app.gr', '1', true);
  UPDATE public.purchase_orders SET status = CASE WHEN _all_done THEN 'received' ELSE 'partially_received' END WHERE id = _po;
  PERFORM set_config('app.gr', '0', true);
  RETURN _gr;
END $$;
REVOKE EXECUTE ON FUNCTION public.receive_goods(uuid, jsonb, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.receive_goods(uuid, jsonb, text) TO authenticated;

-- Team management
CREATE OR REPLACE FUNCTION public.list_team_members(_tenant uuid)
RETURNS TABLE (user_id uuid, email text, full_name text, role public.app_role, joined_at timestamptz)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT ur.user_id, u.email::text, p.full_name, ur.role, ur.created_at
  FROM public.user_roles ur
  JOIN auth.users u ON u.id = ur.user_id
  LEFT JOIN public.profiles p ON p.id = ur.user_id
  WHERE ur.tenant_id = _tenant AND public.is_tenant_member(_tenant)
  ORDER BY ur.created_at
$$;
REVOKE EXECUTE ON FUNCTION public.list_team_members(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.list_team_members(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.add_team_member(_tenant uuid, _email text, _role public.app_role)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _uid uuid;
BEGIN
  IF NOT public.has_tenant_role(_tenant, ARRAY['owner']::public.app_role[]) THEN RAISE EXCEPTION 'Only the owner can manage users'; END IF;
  SELECT id INTO _uid FROM auth.users WHERE lower(email) = lower(trim(_email));
  IF _uid IS NULL THEN RAISE EXCEPTION 'No account found for this email. Ask them to register first.'; END IF;
  INSERT INTO public.user_roles (tenant_id, user_id, role) VALUES (_tenant, _uid, _role)
  ON CONFLICT (tenant_id, user_id) DO UPDATE SET role = EXCLUDED.role;
  UPDATE public.profiles SET current_tenant_id = _tenant WHERE id = _uid AND current_tenant_id IS NULL;
END $$;
REVOKE EXECUTE ON FUNCTION public.add_team_member(uuid, text, public.app_role) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.add_team_member(uuid, text, public.app_role) TO authenticated;

CREATE OR REPLACE FUNCTION public.set_member_role(_tenant uuid, _user uuid, _role public.app_role)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT public.has_tenant_role(_tenant, ARRAY['owner']::public.app_role[]) THEN RAISE EXCEPTION 'Only the owner can manage users'; END IF;
  IF _user = auth.uid() AND _role <> 'owner' AND (SELECT count(*) FROM public.user_roles WHERE tenant_id = _tenant AND role = 'owner') <= 1 THEN
    RAISE EXCEPTION 'A business must keep at least one owner';
  END IF;
  UPDATE public.user_roles SET role = _role WHERE tenant_id = _tenant AND user_id = _user;
END $$;
REVOKE EXECUTE ON FUNCTION public.set_member_role(uuid, uuid, public.app_role) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_member_role(uuid, uuid, public.app_role) TO authenticated;

CREATE OR REPLACE FUNCTION public.remove_team_member(_tenant uuid, _user uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT public.has_tenant_role(_tenant, ARRAY['owner']::public.app_role[]) THEN RAISE EXCEPTION 'Only the owner can manage users'; END IF;
  IF _user = auth.uid() THEN RAISE EXCEPTION 'You cannot remove yourself'; END IF;
  DELETE FROM public.user_roles WHERE tenant_id = _tenant AND user_id = _user;
  UPDATE public.profiles SET current_tenant_id = NULL WHERE id = _user AND current_tenant_id = _tenant;
END $$;
REVOKE EXECUTE ON FUNCTION public.remove_team_member(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.remove_team_member(uuid, uuid) TO authenticated;

REVOKE EXECUTE ON FUNCTION public.is_tenant_member(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_tenant_member(uuid) TO authenticated;
REVOKE EXECUTE ON FUNCTION public.has_tenant_role(uuid, public.app_role[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.has_tenant_role(uuid, public.app_role[]) TO authenticated;
