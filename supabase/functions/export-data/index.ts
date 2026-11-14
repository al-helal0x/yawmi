// نقطة الدخول: GET /functions/v1/export-data  (انظر contracts/edge_functions.md)
import { authenticate } from '../_shared/auth.ts';
import { createHandler } from './handler.ts';
import { supabaseExportStore } from './store.ts';

Deno.serve(createHandler({ authenticate, storeFor: supabaseExportStore }));
