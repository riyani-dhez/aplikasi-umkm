import { createFileRoute } from '@tanstack/react-router';
import { Dashboard } from '@/components/operations/dashboard';
import { pageHead, loadOperations } from '@/lib/operations-query';
import { LoadError, Missing } from '@/components/operations/shared';
export const Route=createFileRoute('/_authenticated/_workspace/dashboard')({head:()=>pageHead('Business overview'),loader:({context})=>loadOperations(context),errorComponent:LoadError,notFoundComponent:Missing,component:Dashboard});
