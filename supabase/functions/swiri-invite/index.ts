// SWIRI — convite de membro por email (28/12/2026).
// Mesmo mecanismo provado no Dataservice (dc5-invite): a Edge Function
// cria o convite e envia o email via SMTP Zoho (contato@limavirtual.com.br),
// sem tocar no Auth global compartilhado (remetente SWIRI via Resend).
// Segredos: SWIRI_SMTP_* ou, na ausência, os DC5_SMTP_* já existentes no
// projeto compartilhado (mesma caixa Zoho). Nenhum segredo novo é exigido.
// O link leva a ?convite=TOKEN; o token só é consumido no aceite, após
// login com o email convidado — pré-busca de gateway não consome.
// Se o envio falhar, o convite criado é revogado e o erro é visível (502);
// o front então oferece o link manual pela RPC swiri_create_invite.
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ALLOWED_ORIGINS = (Deno.env.get("SWIRI_ALLOWED_ORIGINS") || "https://swiri.limavirtual.com.br,https://onsitelimavirtual.github.io").split(",").map(v => v.trim()).filter(Boolean);
const SITE_URL = (Deno.env.get("SWIRI_SITE_URL") || "https://swiri.limavirtual.com.br/").trim();
const headers = (key = SERVICE_KEY) => ({ apikey: key, Authorization: `Bearer ${key}`, "Content-Type": "application/json" });

function response(data: unknown, status = 200, origin = "") {
  const h = new Headers({ "Content-Type": "application/json", "Cache-Control": "no-store", "Vary": "Origin" });
  if (origin && ALLOWED_ORIGINS.includes(origin)) {
    h.set("Access-Control-Allow-Origin", origin);
    h.set("Access-Control-Allow-Headers", "authorization, apikey, content-type, x-client-info");
    h.set("Access-Control-Allow-Methods", "POST, OPTIONS");
  }
  return new Response(JSON.stringify(data), { status, headers: h });
}
function fail(message: string, status = 400, origin = "") { return response({ ok: false, error: message }, status, origin); }
async function db(path: string, method = "GET", body?: unknown, prefer = "return=representation") {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    method, headers: { ...headers(), Prefer: prefer }, body: body === undefined ? undefined : JSON.stringify(body)
  });
  const raw = await r.text();
  let parsed: any = null;
  try { parsed = raw ? JSON.parse(raw) : null; } catch { parsed = raw; }
  if (!r.ok) throw new Error(typeof parsed === "object" ? (parsed.message || parsed.details || r.statusText) : String(parsed));
  return parsed;
}
async function authenticate(req: Request) {
  const auth = req.headers.get("Authorization") || "";
  if (!auth.startsWith("Bearer ")) throw new Error("Sessão ausente. Faça login novamente.");
  const r = await fetch(`${SUPABASE_URL}/auth/v1/user`, { headers: { apikey: ANON_KEY, Authorization: auth } });
  if (!r.ok) throw new Error("Sessão inválida ou expirada.");
  return await r.json();
}
function smtpConfigured(): boolean {
  return Boolean(
    ((Deno.env.get("SWIRI_SMTP_HOST") || Deno.env.get("DC5_SMTP_HOST") || "")).trim() &&
    ((Deno.env.get("SWIRI_SMTP_USER") || Deno.env.get("DC5_SMTP_USER") || "")).trim() &&
    (Deno.env.get("SWIRI_SMTP_PASS") || Deno.env.get("DC5_SMTP_PASS"))
  );
}
async function sha256Hex(text: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map(b => b.toString(16).padStart(2, "0")).join("");
}
const roleLabel = (r: string) => ({ admin: "Admin", analyst: "Analista", viewer: "Leitor" }[r] || r);

const deno: any = (globalThis as any).Deno;

function smtpConfigured(): boolean {
  return Boolean(
    ((Deno.env.get("SWIRI_SMTP_HOST") || Deno.env.get("DC5_SMTP_HOST")) || "").trim() &&
    ((Deno.env.get("SWIRI_SMTP_USER") || Deno.env.get("DC5_SMTP_USER")) || "").trim() &&
    (Deno.env.get("SWIRI_SMTP_PASS") || Deno.env.get("DC5_SMTP_PASS")) &&
    (Deno.env.get("DC5_MAIL_FROM") || "").trim()
  );
}

function extractEmailAddress(from: string): string {
  const match = String(from || "").match(/<([^<>\s]+@[^<>\s]+)>/);
  return (match ? match[1] : String(from || "").trim()).toLowerCase();
}

function base64Utf8(text: string): string {
  const bytes = new TextEncoder().encode(text);
  let binary = "";
  for (let i = 0; i < bytes.length; i += 8192) {
    binary += String.fromCharCode(...bytes.subarray(i, i + 8192));
  }
  return btoa(binary);
}

function buildSmtpMessage(options: { from: string; to: string; subject: string; text: string }): string {
  const fromEmail = extractEmailAddress(options.from);
  const domain = fromEmail.split("@")[1] || "localhost";
  const subject = "=?UTF-8?B?" + base64Utf8(options.subject) + "?=";
  const body = base64Utf8(options.text).replace(/(.{76})/g, "$1\r\n");
  const headers = [
    "From: " + options.from,
    "To: " + options.to,
    "Subject: " + subject,
    "Date: " + new Date().toUTCString(),
    "Message-ID: <" + crypto.randomUUID() + "@" + domain + ">",
    "MIME-Version: 1.0",
    "Content-Type: text/plain; charset=utf-8",
    "Content-Transfer-Encoding: base64",
  ];
  return headers.join("\r\n") + "\r\n\r\n" + body + "\r\n";
}

function smtpFinalCode(buffer: string): number | null {
  for (const line of buffer.split("\r\n")) {
    const match = line.match(/^(\d{3}) /);
    if (match) return Number(match[1]);
  }
  return null;
}

async function sendViaSmtp(to: string, subject: string, text: string): Promise<void> {
  if (!deno?.connectTls || !deno?.connect) {
    throw new Error("Transporte SMTP indisponível neste ambiente.");
  }
  const host = ((Deno.env.get("SWIRI_SMTP_HOST") || Deno.env.get("DC5_SMTP_HOST")) || "").trim();
  const port = Number((Deno.env.get("SWIRI_SMTP_PORT") || Deno.env.get("DC5_SMTP_PORT")) || "465");
  const user = ((Deno.env.get("SWIRI_SMTP_USER") || Deno.env.get("DC5_SMTP_USER")) || "").trim();
  const pass = (Deno.env.get("SWIRI_SMTP_PASS") || Deno.env.get("DC5_SMTP_PASS")) || "";
  const from = (Deno.env.get("SWIRI_MAIL_FROM") || "").trim() || ("SWIRI <" + user + ">");
  const fromEmail = extractEmailAddress(from);
  const ehloDomain = fromEmail.split("@")[1] || "localhost";
  const message = buildSmtpMessage({ from, to, subject, text });

  let conn: any = port === 465
    ? await deno.connectTls({ hostname: host, port })
    : await deno.connect({ hostname: host, port });
  const encoder = new TextEncoder();
  const decoder = new TextDecoder();
  let buffer = "";

  async function readResponse(): Promise<number> {
    for (;;) {
      const code = smtpFinalCode(buffer);
      if (code !== null) {
        buffer = "";
        return code;
      }
      const chunk = new Uint8Array(4096);
      const read = await conn.read(chunk);
      if (read === null) throw new Error("Servidor SMTP encerrou a conexão.");
      buffer += decoder.decode(chunk.subarray(0, read), { stream: true });
      if (buffer.length > 16384) throw new Error("Resposta SMTP inesperada.");
    }
  }

  async function command(line: string, expected: number[]): Promise<void> {
    await conn.write(encoder.encode(line + "\r\n"));
    const code = await readResponse();
    if (!expected.includes(code)) {
      throw new Error("SMTP recusou comando (código " + code + ").");
    }
  }

  try {
    const greeting = await readResponse();
    if (greeting !== 220) {
      throw new Error("Servidor SMTP indisponível (código " + greeting + ").");
    }
    await command("EHLO " + ehloDomain, [250]);
    if (port !== 465) {
      await command("STARTTLS", [220]);
      conn = await deno.startTls(conn, { hostname: host });
      buffer = "";
      await command("EHLO " + ehloDomain, [250]);
    }
    await command("AUTH LOGIN", [334]);
    await command(base64Utf8(user), [334]);
    await command(base64Utf8(pass), [235]);
    await command("MAIL FROM:<" + fromEmail + ">", [250]);
    await command("RCPT TO:<" + to + ">", [250, 251]);
    await command("DATA", [354]);
    await conn.write(encoder.encode(message + ".\r\n"));
    const accepted = await readResponse();
    if (accepted !== 250) {
      throw new Error("SMTP recusou a mensagem (código " + accepted + ").");
    }
    try {
      await command("QUIT", [221]);
    } catch { /* encerramento é cortesia */ }
  } finally {
    try {
      conn.close();
    } catch { /* já fechada */ }
  }
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("Origin") || "";
  if (req.method === "OPTIONS") {
    if (origin && !ALLOWED_ORIGINS.includes(origin)) return fail("Origem não autorizada.", 403);
    return response({ ok: true }, 200, origin);
  }
  if (origin && !ALLOWED_ORIGINS.includes(origin)) return fail("Origem não autorizada.", 403);
  if (req.method !== "POST") return fail("Método não permitido.", 405, origin);
  if (!SUPABASE_URL || !ANON_KEY || !SERVICE_KEY) return fail("Backend SWIRI sem configuração de ambiente.", 503, origin);
  if (!smtpConfigured()) return fail("Envio de email do convite não configurado no servidor.", 503, origin);
  try {
    const user = await authenticate(req);
    const body = await req.json().catch(() => ({}));
    const workspaceId = String(body.workspace_id || "");
    const email = String(body.email || "").trim().toLowerCase();
    const role = String(body.role || "");
    if (!/^[0-9a-f-]{36}$/i.test(workspaceId)) return fail("Workspace inválido.", 400, origin);
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) return fail("Email inválido.", 400, origin);
    if (!["admin", "analyst", "viewer"].includes(role)) return fail("Papel inválido.", 400, origin);
    const ws = await db(`swiri_workspaces?select=id,name,owner_id&id=eq.${encodeURIComponent(workspaceId)}&limit=1`);
    if (!ws?.length) return fail("Workspace não encontrado.", 404, origin);
    if (ws[0].owner_id !== user.id) return fail("Somente o dono do workspace pode convidar membros.", 403, origin);

    // Revoga pendente anterior do mesmo email/workspace (mesma regra da RPC).
    await db(`swiri_workspace_invites?workspace_id=eq.${encodeURIComponent(workspaceId)}&email=eq.${encodeURIComponent(email)}&accepted_at=is.null&revoked_at=is.null`,
      "PATCH", { revoked_at: new Date().toISOString() }, "return=minimal");
    const tokenBytes = crypto.getRandomValues(new Uint8Array(32));
    const token = [...tokenBytes].map(b => b.toString(16).padStart(2, "0")).join("");
    const inserted = await db("swiri_workspace_invites", "POST", {
      workspace_id: workspaceId, email, role,
      token_hash: await sha256Hex(token), created_by: user.id
    });
    const invite = inserted?.[0];
    const link = SITE_URL + "?convite=" + encodeURIComponent(token);
    const expires = invite?.expires_at ? new Date(invite.expires_at).toLocaleString("pt-BR", { timeZone: "America/Sao_Paulo" }) : "7 dias";
    const text = [
      "Você foi convidado(a) para o workspace \"" + (ws[0].name || "SWIRI") + "\" no SWIRI, como " + roleLabel(role) + ".",
      "",
      "Para aceitar, abra o link abaixo e entre com a conta " + email + " (Google ou senha). O aceite é automático após o login:",
      link,
      "",
      "O link vale até " + expires + ", é de uso único e só funciona com esse email.",
      "Se você não esperava este convite, ignore este email.",
      "",
      "SWIRI — contato@limavirtual.com.br"
    ].join("\n");
    try {
      await sendViaSmtp(email, "Convite para o workspace " + (ws[0].name || "SWIRI") + " no SWIRI", text);
    } catch (e) {
      // Sem email, sem convite pendente órfão: revoga e avisa visível.
      if (invite?.id) {
        await db(`swiri_workspace_invites?id=eq.${encodeURIComponent(invite.id)}`, "PATCH",
          { revoked_at: new Date().toISOString() }, "return=minimal").catch(() => {});
      }
      return fail("Não foi possível enviar o email do convite: " + (e instanceof Error ? e.message : String(e)), 502, origin);
    }
    return response({ ok: true, email, role, expires_at: invite?.expires_at, link }, 200, origin);
  } catch (e) {
    return fail(e instanceof Error ? e.message : String(e), 500, origin);
  }
});
