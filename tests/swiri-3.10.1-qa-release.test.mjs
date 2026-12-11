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
