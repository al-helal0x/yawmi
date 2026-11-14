// نقطة الدخول: POST /functions/v1/prayer-times  (انظر contracts/edge_functions.md)
import { authenticate } from '../_shared/auth.ts';
import { createHandler } from './handler.ts';
import { supabasePrayerStore } from './store.ts';

Deno.serve(createHandler({ authenticate, storeFor: supabasePrayerStore }));
