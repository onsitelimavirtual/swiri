import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const html = readFileSync(new URL("../index.html", import.meta.url), "utf8");

test("workspace creation uses the existing authenticated API contract", () => {
  assert.match(html, /id="createWorkspaceBtn"/);
  assert.match(html, /async function createWorkspaceSubmit\(event\)/);
  assert.match(html, /api\("workspace","POST",\{name\}\)/);
  assert.match(html, /Authorization:"Bearer "\+s\.access_token/);
});

test("new workspace is selected only after it is visible under the user's JWT and RLS", () => {
  assert.match(html, /from\("swiri_workspaces"\)\.select\("id,name"\)\.order\("created_at"\)/);
  assert.match(html, /refreshed\.find\(x=>x\.id===record\.id\)/);
  assert.match(html, /if\(!visible\)throw Error/);
  assert.match(html, /workspace=visible/);
});

test("workspace creation remains unavailable without an authenticated session", () => {
  assert.match(html, /if\(!user\|\|!session\)/);
  assert.match(html, /createWorkspaceBtn"\)\.disabled=true/);
  assert.match(html, /createWorkspaceBtn"\)\.disabled=false/);
});

test("workspace feature does not introduce direct membership writes or service-role credentials", () => {
  assert.doesNotMatch(html, /from\(["']swiri_workspace_members["']\)\.insert/);
  assert.doesNotMatch(html, /service_role/i);
});

test("accepted creation cannot be retried blindly when visibility confirmation fails", () => {
  assert.match(html, /let creationAccepted=false/);
  assert.match(html, /if\(!creationAccepted\)submit\.disabled=false/);
  assert.match(html, /Atualize a página antes de tentar novamente para evitar duplicidade/);
});
