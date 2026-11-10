import { createFileRoute, redirect } from '@tanstack/react-router';
import { workspaceOptions } from '@/lib/operations-query';
import { AppShell } from '@/components/operations/shell';
import { LoadError, Missing } from '@/components/operations/shared';
export const Route=createFileRoute('/_authenticated/_workspace')({loader:async({context})=>{const w=await context.queryClient.ensureQueryData(workspaceOptions);if(!w.tenant)throw redirect({to:'/onboarding'});},component:AppShell,errorComponent:LoadError,notFoundComponent:Missing});
