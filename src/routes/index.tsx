import { createFileRoute } from '@tanstack/react-router';
import { AuthPage } from '@/components/operations/auth';
import { pageHead } from '@/lib/operations-query';
export const Route=createFileRoute('/')({head:()=>pageHead('Welcome'),component:AuthPage});
