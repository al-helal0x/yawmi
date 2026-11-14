// OWNER: Manager
import { createClient } from '@supabase/supabase-js';
import { SUPABASE_URL, SUPABASE_ANON_KEY } from './env';

export const supabase = createClient(SUPABASE_URL ?? 'http://localhost:54321', SUPABASE_ANON_KEY ?? 'demo-anon-key');
