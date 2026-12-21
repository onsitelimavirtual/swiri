// SDK auto-hospedado (assets/vendor/supabase-js-2.120.1.js, UMD) carregado
// antes dos modulos em index.html; expoe o global `supabase`.
const { createClient } = window.supabase;

// Single Supabase client shared by the main application and feature modules.
// Preserve the existing OAuth PKCE storage contract to avoid invalidating sessions.
// A pagina teste.html aponta para o projeto Supabase descartavel de teste;
// qualquer outra pagina continua em producao, sem mudanca de comportamento.
// A sessao de teste usa storageKey proprio para nao colidir com a de producao
// (mesma origem no GitHub Pages).
export const IS_TEST_ENV = window.location.pathname.endsWith("/teste.html");
export const SUPABASE_URL = IS_TEST_ENV
  ? "https://nbvachyvvxqzwcpodtia.supabase.co"
  : "https://xacuawtdrdqjoyxmkykg.supabase.co";
export const SUPABASE_ANON_KEY = IS_TEST_ENV
  ? "sb_publishable_7Yhh9c97R2pjDIMWoz58Dw_qJ-uh7wD"
  : "sb_publishable_G_jbQLjCpqVYxSGT4LC7bw_9YBmjZWI";

export const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
  auth: {
    storageKey: IS_TEST_ENV ? "swiri-auth-teste-v1" : "swiri-auth-v1",
    persistSession: true,
    autoRefreshToken: true,
    detectSessionInUrl: true,
    flowType: "pkce"
  }
});
