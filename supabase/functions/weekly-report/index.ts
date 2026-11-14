// نقطة الدخول: POST /functions/v1/weekly-report  (انظر contracts/edge_functions.md)
import { authenticate } from '../_shared/auth.ts';
import { createHandler } from './handler.ts';
import { supabaseReportStore } from './store.ts';

Deno.serve(createHandler({ authenticate, storeFor: supabaseReportStore }));
