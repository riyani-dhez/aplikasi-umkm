import { queryOptions, useQuery } from "@tanstack/react-query";
import { supabase } from "@/integrations/supabase/client";
import type { AppRole } from "./permissions";
import type { Tables } from "@/integrations/supabase/types";

export type Workspace = {
  userId: string;
  email: string;
  profile: Tables<"profiles"> | null;
  tenant: Tables<"tenants"> | null;
  role: AppRole | null;
};

export const workspaceQuery = queryOptions({
  queryKey: ["workspace"],
  queryFn: async (): Promise<Workspace> => {
    const { data: u, error } = await supabase.auth.getUser();
    if (error || !u.user) throw new Error("Not signed in");
    const [{ data: profile }, { data: roles }] = await Promise.all([
      supabase.from("profiles").select("*").eq("id", u.user.id).maybeSingle(),
      supabase.from("user_roles").select("role, tenant_id, tenants(*)").eq("user_id", u.user.id),
    ]);
    const list = roles ?? [];
    const pick = list.find((r) => r.tenant_id === profile?.current_tenant_id) ?? list[0];
    return {
      userId: u.user.id,
      email: u.user.email ?? "",
      profile: profile ?? null,
      tenant: (pick?.tenants as Tables<"tenants"> | null) ?? null,
      role: (pick?.role as AppRole) ?? null,
    };
  },
  staleTime: 60_000,
});

export function useWorkspace() {
  return useQuery(workspaceQuery);
}

/** For pages inside the app shell: tenant is guaranteed. */
export function useTenant() {
  const { data } = useQuery(workspaceQuery);
  if (!data?.tenant) throw new Error("No business selected");
  return { ...data, tenant: data.tenant, tenantId: data.tenant.id };
}
