// OWNER: Manager
const kSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
const kSupabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

/// Demo mode = no Supabase configured: in-memory repos, auth bypassed.
const kIsDemo = kSupabaseUrl == '' || kSupabaseAnonKey == '';
