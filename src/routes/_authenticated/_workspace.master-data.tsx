import { createFileRoute } from '@tanstack/react-router';
import { z } from 'zod';
import { MasterData } from '@/components/operations/master-data';
import { pageHead, loadOperations } from '@/lib/operations-query';
import { LoadError, Missing } from '@/components/operations/shared';
const schema=z.object({tab:z.enum(['products','categories','customers','suppliers','warehouses']).default('products'),q:z.string().default('')});
export const Route=createFileRoute('/_authenticated/_workspace/master-data')({validateSearch:(s)=>schema.parse(s),head:()=>pageHead('Master data'),loader:({context})=>loadOperations(context),errorComponent:LoadError,notFoundComponent:Missing,component:MasterData});
