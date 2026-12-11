import { createClient } from "https://esm.sh/@supabase/supabase-js@2.95.0";

// Single ESM instance for OAuth PKCE, persistence and token refresh.
export const SUPABASE_URL = "https://xacuawtdrdqjoyxmkykg.supabase.co";
export const SUPABASE_ANON_KEY = "sb_publishable_G_jbQLjCpqVYxSGT4LC7bw_9YBmjZWI";
export const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
  auth: { storageKey: "swiri-auth-v1", persistSession: true, autoRefreshToken: true, detectSessionInUrl: true, flowType: "pkce" }
});
