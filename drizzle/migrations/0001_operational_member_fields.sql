ALTER TYPE public.app_role ADD VALUE IF NOT EXISTS 'sales';
ALTER TABLE public.user_roles ADD COLUMN employee_id text, ADD COLUMN position text, ADD COLUMN department text, ADD COLUMN branch text, ADD COLUMN status text NOT NULL DEFAULT 'active' CHECK (status IN ('active','inactive'));
CREATE OR REPLACE FUNCTION public.is_tenant_member(_tenant uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$ SELECT EXISTS (SELECT 1 FROM public.user_roles WHERE tenant_id = _tenant AND user_id = auth.uid() AND status = 'active') $$;
CREATE OR REPLACE FUNCTION public.has_tenant_role(_tenant uuid, _roles public.app_role[]) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$ SELECT EXISTS (SELECT 1 FROM public.user_roles WHERE tenant_id = _tenant AND user_id = auth.uid() AND status = 'active' AND role = ANY(_roles)) $$;
CREATE POLICY "Owner reads team profiles" ON public.profiles FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.user_roles ur WHERE ur.user_id = profiles.id AND public.has_tenant_role(ur.tenant_id, ARRAY['owner']::public.app_role[])));
CREATE OR REPLACE FUNCTION public.set_member_details(_tenant uuid, _user uuid, _details jsonb) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$ BEGIN
IF NOT public.has_tenant_role(_tenant, ARRAY['owner']::public.app_role[]) THEN RAISE EXCEPTION 'Only the owner can manage users'; END IF;
IF _user = auth.uid() AND _details->>'status' = 'inactive' THEN RAISE EXCEPTION 'You cannot deactivate yourself'; END IF;
UPDATE public.user_roles SET employee_id = _details->>'employee_id', position = _details->>'position', department = _details->>'department', branch = _details->>'branch', status = COALESCE(_details->>'status',status) WHERE tenant_id = _tenant AND user_id = _user;
UPDATE public.profiles SET full_name = COALESCE(_details->>'full_name',full_name), phone = COALESCE(_details->>'phone',phone) WHERE id = _user AND EXISTS (SELECT 1 FROM public.user_roles WHERE tenant_id = _tenant AND user_id = _user);
END $$;
REVOKE EXECUTE ON FUNCTION public.set_member_details(uuid,uuid,jsonb) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.set_member_details(uuid,uuid,jsonb) TO authenticated;
CREATE OR REPLACE FUNCTION public.stamp_transaction() RETURNS trigger LANGUAGE plpgsql SET search_path = public AS $$ BEGIN
IF TG_OP = 'INSERT' THEN NEW.created_by := auth.uid(); NEW.created_at := now(); ELSE NEW.created_by := OLD.created_by; NEW.created_at := OLD.created_at; END IF;
NEW.updated_by := auth.uid(); NEW.updated_at := now(); RETURN NEW; END $$;
DO $$ DECLARE t text; BEGIN FOREACH t IN ARRAY ARRAY['stock_movements','cash_transactions','sales','sale_items','purchase_orders','purchase_order_items','goods_receipts','goods_receipt_items','journal_entries','journal_lines','approval_requests'] LOOP
EXECUTE format('ALTER TABLE public.%I ADD COLUMN IF NOT EXISTS created_by uuid, ADD COLUMN IF NOT EXISTS updated_by uuid, ADD COLUMN IF NOT EXISTS approved_by uuid, ADD COLUMN IF NOT EXISTS approved_at timestamptz, ADD COLUMN IF NOT EXISTS created_at timestamptz NOT NULL DEFAULT now(), ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now()',t);
EXECUTE format('CREATE TRIGGER stamp_transaction BEFORE INSERT OR UPDATE ON public.%I FOR EACH ROW EXECUTE FUNCTION public.stamp_transaction()',t);
END LOOP; END $$;