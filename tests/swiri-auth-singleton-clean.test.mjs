import test from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";

const read = (path) => readFile(new URL("../" + path, import.meta.url), "utf8");

test("main application uses the shared Supabase client", async () => {
  const source = await read("index.html");
  assert.match(source, /import\s*\{\s*supabase\s+as\s+sb[\s\S]*from\s*["']\.\/swiri-supabase\.js["']/);
  assert.doesNotMatch(source, /createClient\s*\(/);
});

test("Evidence & Resilience uses the shared Supabase client", async () => {
  const source = await read("swiri-3.9.js");
  assert.match(source, /import\s*\{\s*supabase\s+as\s+sb\s*\}\s*from\s*["']\.\/swiri-supabase\.js["']/);
  assert.doesNotMatch(source, /createClient\s*\(/);
});

test("Assistant uses the shared Supabase client and shared endpoint configuration", async () => {
  const source = await read("swiri-assistant.js");
  assert.match(source, /import\s*\{\s*supabase\s+as\s+sb\s*,\s*SUPABASE_URL\s+as\s+URL\s*,\s*SUPABASE_ANON_KEY\s+as\s+KEY\s*\}\s*from\s*["']\.\/swiri-supabase\.js["']/);
  assert.doesNotMatch(source, /createClient\s*\(/);
  assert.match(source, /Authorization:\s*["']Bearer\s*["']\s*\+\s*session\.access_token/);
  assert.match(source, /workspace_id:\s*ws/);
});

test("shared client preserves the existing OAuth session contract", async () => {
  const source = await read("swiri-supabase.js");
  for (const token of [
    'storageKey: "swiri-auth-v1"',
    "persistSession: true",
    "autoRefreshToken: true",
    "detectSessionInUrl: true",
    'flowType: "pkce"'
  ]) assert.ok(source.includes(token), "missing auth setting: " + token);
});
