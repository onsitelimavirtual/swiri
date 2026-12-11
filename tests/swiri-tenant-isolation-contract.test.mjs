import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";

const source = readFileSync(new URL("./swiri-tenant-isolation.mjs", import.meta.url), "utf8");

test("tenant isolation contract requires three distinct users and workspaces", () => {
  for (const account of ["A", "B", "C"]) {
    assert.ok(source.includes(`SWIRI_USER_${account}_JWT`));
    assert.ok(source.includes(`SWIRI_USER_${account}_WORKSPACE`));
  }
  assert.match(source, /\["A",\s*"B",\s*"C"\]/);
  assert.match(source, /new Set\(accounts\.map\(a => jwtSubject\(a\.jwt, a\.name\)\)\)\.size,\s*3/);
  assert.match(source, /new Set\(accounts\.map\(a => a\.own\)\)\.size,\s*3/);
  assert.match(source, /accounts\.filter\(candidate => candidate\.name !== account\.name\)/);
});

test("tenant isolation contract checks workspace-scoped tables and read-only limits", () => {
  assert.match(source, /const scopedTables = \[/);
  assert.match(source, /swiri_workspace_members/);
  assert.match(source, /must not read rows from user/);
  assert.match(source, /read isolation only/i);
  assert.match(source, /INSERT\/UPDATE\/DELETE/);
});
