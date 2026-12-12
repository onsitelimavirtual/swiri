import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const html = readFileSync(new URL("../index.html", import.meta.url), "utf8");

test("3.10.1 QA UI and persisted suite use the same release version", () => {
  assert.match(html, /QA e Homologação 3\.10\.1/);
  assert.match(html, /Executar QA Evidence-Driven 3\.10\.1/);
  assert.match(html, /SWIRI 3\.10\.1 — Homologação Evidence-Driven/);
  assert.match(html, /schema_version:"3\.10\.1"/);
  assert.match(html, /application_version:"3\.10\.1"/);
});

test("empty integration inventory is not approved as active", () => {
  assert.match(html, /integrations\.length>0&&inactiveIntegrations\.length===0\?true:null/);
  assert.match(html, /Nenhuma integração cadastrada/);
});

test("dependency graph requires evidence-backed edges", () => {
  assert.match(html, /Number\(v\.graph\?\.dependencies\|\|0\)>0&&Number\(v\.graph\?\.unverified_edges\|\|0\)===0/);
});

test("QA approval requires no failures and no blocked checks", () => {
  assert.match(html, /status:failed\?"failed":pending\?"blocked":"passed"/);
  assert.match(html, /zero falhas e zero bloqueios/);
});

test("history identifies each persisted run and retains distinct executions", () => {
  assert.match(html, /title=.*x\.id/);
  assert.match(html, /const seen=new Set\(\)/);
  assert.match(html, /started_at\|\|x\.created_at/);
});

test("QA does not claim that synthetic fixtures prove real detection effectiveness", () => {
  assert.match(html, /Fixtures sintéticas não substituem eventos positivos reais/);
  assert.match(html, /Isso valida lógica, não eficácia contra ataques/);
});

test("workspace selector distinguishes same-named workspaces", () => {
  assert.match(html, /String\(x\.id\)\.slice\(0,8\)/);
  assert.match(html, /title="'\+esc\(x\.id\)/);
});


test("UEBA 2.0 gates scoring on mature baseline and valid event timestamp", () => {
 const edge = readFileSync(new URL("../supabase/functions/swiri-intelligence/index.ts", import.meta.url), "utf8");
 const migration = readFileSync(new URL("../supabase/migrations/20261211140000_ueba_2_0_maturity.sql", import.meta.url), "utf8");
 assert.match(edge, /baseline\.maturity_status==="mature"/);
 assert.match(edge, /observedValid/);
 assert.match(edge, /14\*86400000/);
 assert.match(edge, /analysis_scope:"frequency_deviation_only"/);
 assert.match(edge, /actor_asserted_not_independently_verified|source_asserted_not_independently_verified/);
 assert.match(migration, /minimum_samples":100/);
 assert.match(migration, /minimum_span_days":7/);
 assert.match(migration, /minimum_active_days":5/);
 assert.match(migration, /minimum_active_10m_buckets":30/);
});

test("UEBA 2.0 keeps actor categories isolated and validates resource identifiers", () => {
 const edge = readFileSync(new URL("../supabase/functions/swiri-intelligence/index.ts", import.meta.url), "utf8");
 const migration = readFileSync(new URL("../supabase/migrations/20261211140000_ueba_2_0_maturity.sql", import.meta.url), "utf8");
 assert.match(edge, /actorType/);
 assert.match(edge, /actor_attribution/);
 assert.match(edge, /eventId\)\)\s*return reply/);
 assert.match(edge, /assetId\)\)\s*return reply/);
 assert.match(migration, /actor_type/);
 assert.match(migration, /swiri_behavior_profile_history/);
 assert.doesNotMatch(migration, /drop function if exists public\.swiri_refresh_behavior_profile/);
 assert.match(migration, /swiri_telemetry_ueba_lookup_idx/);
 assert.match(migration, /grant execute on function public\.swiri_refresh_behavior_profile\(uuid,text,text,text,text\) to service_role/);
});


test("UEBA 2.0 exposes bounded cross-source context without asserting verified identity", () => {
 const edge = readFileSync(new URL("../supabase/functions/swiri-intelligence/index.ts", import.meta.url), "utf8");
 assert.match(edge, /crossSourceContext/);
 assert.match(edge, /actor_string_match_only_not_verified/);
 assert.match(edge, /sample_window_truncated/);
});


test("cross-source context cannot join oversized or differently typed actor claims", () => {
 const edge = readFileSync(new URL("../supabase/functions/swiri-intelligence/index.ts", import.meta.url), "utf8");
 assert.match(edge, /actor\.length>320/);
 assert.match(edge, /kind===actorType/);
});
