import assert from "node:assert/strict";

const required = [
  "SUPABASE_URL", "SUPABASE_ANON_KEY",
  "SWIRI_USER_A_JWT", "SWIRI_USER_A_WORKSPACE",
  "SWIRI_USER_B_JWT", "SWIRI_USER_B_WORKSPACE",
  "SWIRI_USER_C_JWT", "SWIRI_USER_C_WORKSPACE"
];
for (const key of required) {
  if (!process.env[key]) {
    console.error(`Missing required environment variable: ${key}`);
    process.exit(2);
  }
}

const base = process.env.SUPABASE_URL.replace(/\/+$/, "");
const anon = process.env.SUPABASE_ANON_KEY;
const accounts = ["A", "B", "C"].map(name => ({
  name,
  jwt: process.env[`SWIRI_USER_${name}_JWT`],
  own: process.env[`SWIRI_USER_${name}_WORKSPACE`]
}));

function jwtSubject(jwt, name) {
  const part = jwt.split(".")[1];
  assert.ok(part, `User ${name}: JWT must have a payload segment`);
  const normalized = part.replace(/-/g, "+").replace(/_/g, "/");
  const payload = JSON.parse(Buffer.from(normalized, "base64").toString("utf8"));
  assert.ok(typeof payload.sub === "string" && payload.sub.length > 0,
    `User ${name}: JWT must contain a subject`);
  return payload.sub;
}

for (const account of accounts) {
  assert.match(account.own, /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i,
    `Workspace for user ${account.name} must be a UUID`);
}
assert.equal(new Set(accounts.map(a => jwtSubject(a.jwt, a.name))).size, 3,
  "The three JWTs must belong to three distinct users");
assert.equal(new Set(accounts.map(a => a.own)).size, 3,
  "The three workspace IDs must be distinct");

const scopedTables = [
  "swiri_assets", "swiri_audit_events", "swiri_behavior_observations",
  "swiri_behavior_profiles", "swiri_collector_sync_receipts",
  "swiri_correction_proposals", "swiri_correlation_cases",
  "swiri_correlation_evidence", "swiri_detections",
  "swiri_evidence_records", "swiri_incidents", "swiri_integrations",
  "swiri_playbook_runs", "swiri_playbooks", "swiri_qa_runs",
  "swiri_telemetry_events", "swiri_workspace_members"
];

async function select(account, table, workspaceId) {
  const params = new URLSearchParams({ select: table === "swiri_workspaces" ? "id" : "workspace_id" });
  params.set(table === "swiri_workspaces" ? "id" : "workspace_id", `eq.${workspaceId}`);
  params.set("limit", "1");
  const response = await fetch(`${base}/rest/v1/${table}?${params}`, {
    headers: {
      apikey: anon,
      Authorization: `Bearer ${account.jwt}`,
      Accept: "application/json"
    },
    signal: AbortSignal.timeout(15000)
  });
  assert.equal(response.status, 200,
    `${account.name} SELECT ${table} for workspace ${workspaceId} should return 200, got ${response.status}`);
  const rows = await response.json();
  assert.ok(Array.isArray(rows), `${account.name} SELECT ${table} should return an array`);
  return rows;
}

let checks = 0;
for (const account of accounts) {
  const own = await select(account, "swiri_workspaces", account.own);
  assert.equal(own.length, 1, `User ${account.name} must read their own workspace`);
  checks++;

  for (const other of accounts.filter(candidate => candidate.name !== account.name)) {
    const foreignWorkspace = await select(account, "swiri_workspaces", other.own);
    assert.equal(foreignWorkspace.length, 0,
      `User ${account.name} must not read workspace owned by user ${other.name}`);
    checks++;

    for (const table of scopedTables) {
      const rows = await select(account, table, other.own);
      assert.equal(rows.length, 0,
        `User ${account.name} must not read rows from user ${other.name} in ${table}`);
      checks++;
    }
  }
}

console.log(`PASS: ${checks} read-isolation assertions across three distinct authenticated users, three workspaces and ${scopedTables.length} workspace-scoped tables.`);
console.log("LIMIT: read isolation only. INSERT/UPDATE/DELETE, RPC, Edge Functions, storage and administrative-role boundaries require separate tests with disposable test records.");
