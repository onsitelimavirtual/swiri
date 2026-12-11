import assert from "node:assert/strict";

const required = ["SUPABASE_URL","SUPABASE_ANON_KEY","SWIRI_USER_A_JWT","SWIRI_USER_A_WORKSPACE","SWIRI_USER_B_JWT","SWIRI_USER_B_WORKSPACE"];
for (const key of required) {
  if (!process.env[key]) {
    console.error(`Missing required environment variable: ${key}`);
    process.exit(2);
  }
}
const base = (process.env.SUPABASE_URL.endsWith("/") ? process.env.SUPABASE_URL.slice(0,-1) : process.env.SUPABASE_URL);
const anon = process.env.SUPABASE_ANON_KEY;
const accounts = [
  {name:"A",jwt:process.env.SWIRI_USER_A_JWT,own:process.env.SWIRI_USER_A_WORKSPACE,foreign:process.env.SWIRI_USER_B_WORKSPACE},
  {name:"B",jwt:process.env.SWIRI_USER_B_JWT,own:process.env.SWIRI_USER_B_WORKSPACE,foreign:process.env.SWIRI_USER_A_WORKSPACE}
];
const scopedTables = [
  "swiri_assets","swiri_audit_events","swiri_behavior_observations","swiri_behavior_profiles",
  "swiri_collector_sync_receipts","swiri_correction_proposals","swiri_correlation_cases",
  "swiri_correlation_evidence","swiri_detections","swiri_evidence_records","swiri_incidents",
  "swiri_integrations","swiri_playbook_runs","swiri_playbooks","swiri_qa_runs",
  "swiri_telemetry_events","swiri_workspace_members"
];
async function select(account,table,workspaceId) {
  const url = table === "swiri_workspaces"
    ? `${base}/rest/v1/${table}?select=id&id=eq.${workspaceId}`
    : `${base}/rest/v1/${table}?select=workspace_id&workspace_id=eq.${workspaceId}&limit=1`;
  const response = await fetch(url,{headers:{apikey:anon,Authorization:`Bearer ${account.jwt}`,Accept:"application/json"}});
  assert.equal(response.status,200,`${account.name} SELECT ${table} should return 200, got ${response.status}`);
  const rows = await response.json();
  assert.ok(Array.isArray(rows),`${account.name} SELECT ${table} should return an array`);
  return rows;
}
let checks=0;
for (const account of accounts) {
  const ownWorkspace = await select(account,"swiri_workspaces",account.own);
  assert.equal(ownWorkspace.length,1,`User ${account.name} must read their own workspace`);
  checks++;
  const foreignWorkspace = await select(account,"swiri_workspaces",account.foreign);
  assert.equal(foreignWorkspace.length,0,`User ${account.name} must not read the other workspace`);
  checks++;
  for (const table of scopedTables) {
    const rows = await select(account,table,account.foreign);
    assert.equal(rows.length,0,`User ${account.name} must not read foreign rows in ${table}`);
    checks++;
  }
}
console.log(`PASS: ${checks} read-isolation assertions across two authenticated users and ${scopedTables.length} workspace-scoped tables.`);
console.log("NOTE: This is a read-isolation regression test. Write/UPDATE/DELETE authorization must be tested separately with disposable test records.");
