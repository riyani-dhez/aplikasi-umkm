import { useQueryClient } from '@tanstack/react-query';
import { useRouter } from '@tanstack/react-router';
import { useState, type ReactNode } from 'react';
import { toast } from 'sonner';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Dialog, DialogContent, DialogTitle, DialogDescription } from '@/components/ui/dialog';
import { errMsg } from '@/lib/format';
export function Field({label,children}:{label:string;children:ReactNode}){return <label className="grid gap-2 text-sm font-medium">{label}{children}</label>;}
export function Choice({value,onChange,options,label}:{value:string;onChange:(v:string)=>void;options:{value:string;label:string}[];label?:string}){return <Select value={value || undefined} onValueChange={onChange}><SelectTrigger aria-label={label}><SelectValue placeholder="Select…"/></SelectTrigger><SelectContent>{options.map(o=><SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>)}</SelectContent></Select>;}
export function TextField({label,value,onChange,type='text',required=false,min}:{label:string;value:string;onChange:(v:string)=>void;type?:string;required?:boolean;min?:number}){return <Field label={label}><Input aria-label={label} type={type} value={value} onChange={e=>onChange(e.target.value)} required={required} min={min} step={type==='number'?'any':undefined}/></Field>;}
export function PageTitle({title,description,action}:{title:string;description:string;action?:ReactNode}){return <div className="mb-8 flex flex-wrap items-end justify-between gap-4"><div><h1 className="text-3xl font-bold">{title}</h1><p className="mt-2 text-sm text-muted-foreground">{description}</p></div>{action}</div>;}
export function Empty({title='No records yet'}:{title?:string}){return <div className="py-16 text-center text-sm text-muted-foreground">{title}</div>;}
export function Modal({title,open,onOpenChange,children}:{title:string;open:boolean;onOpenChange:(v:boolean)=>void;children:ReactNode}){return <Dialog open={open} onOpenChange={onOpenChange}><DialogContent className="max-h-[90dvh] overflow-y-auto"><DialogTitle>{title}</DialogTitle><DialogDescription className="sr-only">{title}</DialogDescription>{children}</DialogContent></Dialog>;}
export function useSave(){const q=useQueryClient();const [busy,setBusy]=useState(false);return {busy,run:async (fn:()=>PromiseLike<unknown>,done?:()=>void)=>{setBusy(true);try{await fn();await q.invalidateQueries({queryKey:['operations']});await q.invalidateQueries({queryKey:['workspace']});await q.invalidateQueries({queryKey:['audit']});await q.invalidateQueries({queryKey:['team']});toast.success('Saved successfully');done?.();}catch(e){toast.error(errMsg(e));}finally{setBusy(false);}}};}
export function check<T>({data,error}:{data:T;error:{message:string}|null}):T{if(error)throw new Error(error.message);return data;}
export function LoadError({error}:{error:unknown}){const router=useRouter();return <div className="p-10"><h1 className="text-xl">Unable to load records</h1><p className="my-4 text-sm text-muted-foreground">{errMsg(error)}</p><Button onClick={()=>router.invalidate()}>Try again</Button></div>;}
export const Missing=()=> <Empty title="Record not found"/>;
export function Ledger({headers,children}:{headers:string[];children:ReactNode}){return <div className="overflow-x-auto border-y bg-card"><table className="w-full whitespace-nowrap text-left text-sm"><thead className="bg-muted/50 text-xs text-muted-foreground"><tr>{headers.map(h=><th className="px-5 py-4 font-medium" key={h}>{h}</th>)}</tr></thead><tbody className="divide-y divide-border">{children}</tbody></table></div>;}
export function Cell({children}:{children:ReactNode}){return <td className="px-5 py-4">{children}</td>;}
export function Status({value}:{value:string}){return <span className={`inline-flex rounded px-2 py-1 text-xs font-medium ${['active','approved','received','completed','in'].includes(value)?'bg-success/10 text-primary':['inactive','out','cancelled'].includes(value)?'bg-muted text-muted-foreground':'bg-warning/15 text-warning-foreground'}`}>{value.replaceAll('_',' ')}</span>;}
