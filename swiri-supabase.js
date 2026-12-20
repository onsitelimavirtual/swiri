// SDK auto-hospedado (assets/vendor/supabase-js-2.120.1.js, UMD) carregado
// antes dos modulos em index.html; expoe o global `supabase`.
const { createClient } = window.supabase;

// Single Supabase client shared by the main application and feature modules.
// Preserve the existing OAuth PKCE storage contract to avoid invalidating sessions.
export const SUPABASE_URL = "https://xacuawtdrdqjoyxmkykg.supabase.co";
export const SUPABASE_ANON_KEY = "sb_publishable_G_jbQLjCpqVYxSGT4LC7bw_9YBmjZWI";

export const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
  auth: {
    storageKey: "swiri-auth-v1",
    persistSession: true,
    autoRefreshToken: true,
    detectSessionInUrl: true,
    flowType: "pkce"
  }
});
