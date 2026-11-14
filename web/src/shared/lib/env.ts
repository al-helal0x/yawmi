// OWNER: Manager
export const SUPABASE_URL = import.meta.env.VITE_SUPABASE_URL as string | undefined;
export const SUPABASE_ANON_KEY = import.meta.env.VITE_SUPABASE_ANON_KEY as string | undefined;
/** Demo mode = no Supabase configured. Data lives in memory (see useTable.ts); auth is bypassed. */
export const isDemo = !SUPABASE_URL || !SUPABASE_ANON_KEY;
