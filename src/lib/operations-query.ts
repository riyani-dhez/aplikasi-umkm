import { queryOptions, useSuspenseQuery } from '@tanstack/react-query';
import { getOperations, getWorkspace } from './operations.functions';
export const workspaceOptions = queryOptions({queryKey:['workspace'],queryFn:()=>getWorkspace(),staleTime:60_000});
export const operationsOptions = (tenantId:string) => queryOptions({queryKey:['operations',tenantId],queryFn:()=>getOperations({data:{tenantId}})});
export function useBusiness(){const {data}=useSuspenseQuery(workspaceOptions); if(!data.tenant) throw new Error('No business selected'); return {...data,tenant:data.tenant,tenantId:data.tenant.id};}
export function useOperations(){const {tenantId}=useBusiness();return useSuspenseQuery(operationsOptions(tenantId)).data;}
export async function loadOperations({queryClient}:{queryClient:import('@tanstack/react-query').QueryClient}){const w=await queryClient.ensureQueryData(workspaceOptions);if(w.tenant)await queryClient.ensureQueryData(operationsOptions(w.tenant.id));}
export function pageHead(title:string){const full=`${title} · UMKM Governance Platform`; const description=`${title} for your business. Integrated operations, profitability, and internal control for SMEs.`;return {meta:[{title:full},{name:'description',content:description},{property:'og:title',content:full},{property:'og:description',content:description},{property:'og:type',content:'website'},{name:'twitter:card',content:'summary_large_image'}]};}
