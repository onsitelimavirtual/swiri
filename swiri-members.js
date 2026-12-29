import { supabase as sb } from "./swiri-supabase.js";

// SWIRI — Membros e convites do workspace.
// Escrita exclusiva do dono (RLS + RPCs). NENHUM email é enviado:
// o convite é um link manual (?convite=TOKEN) que o dono copia e
// envia por onde quiser. Token exibido uma única vez; no banco fica
// só o hash. Aceite exige login com o mesmo email convidado e só
// consome o convite nessa hora (abrir/pré-buscar o link não consome).
// O token é guardado em sessionStorage ao abrir o link, porque o
// login Google retorna sem o ?convite= na URL.
(() => {
  const $ = s => document.querySelector(s);
  const esc = v => String(v ?? "").replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  const roleLabel = r => ({ owner: "Dono", admin: "Admin", analyst: "Analista", viewer: "Leitor" }[r] || r || "—");
  const dt = v => v ? new Date(v).toLocaleString("pt-BR") : "—";
  let lastInviteLink = "";

  function workspaceId() { return $("#workspaceSelect")?.value || ""; }

  async function currentUser() {
    const { data: { session } } = await sb.auth.getSession();
    return session?.user || null;
  }

  function mount() {
    if ($("#swiriMembersPage")) return;
    const nav = $(".sidebar"), content = $(".content");
    if (!nav || !content) return;
    const item = document.createElement("div");
    item.className = "nav-item"; item.dataset.page = "members";
    item.innerHTML = '<span class="ico">👥</span><span class="label">Membros</span>';
    item.addEventListener("click", () => {
      document.querySelectorAll(".nav-item").forEach(x => x.classList.toggle("active", x === item));
      document.querySelectorAll(".page").forEach(x => x.classList.toggle("active", x.id === "swiriMembersPage"));
      void renderMembers();
    });
    nav.append(item);
    const page = document.createElement("section");
    page.className = "page"; page.id = "swiriMembersPage";
    page.innerHTML = `
      <h2 class="page-title">Membros do workspace</h2>
      <p class="page-desc">Quem tem acesso a este workspace e com qual papel. Somente o dono convida, altera papéis e remove membros. Convites valem por 7 dias e só podem ser aceitos pela conta com o email convidado. Ao gerar o convite, o email com o link é enviado para a pessoa; se o envio falhar, a tela mostra o link para envio manual.</p>
      <div id="membersStatus" class="engine-desc" role="status" aria-live="polite" style="margin-bottom:12px">Faça login e selecione um workspace.</div>
      <div class="card" style="padding:0;overflow:hidden;margin-bottom:16px">
        <table><thead><tr><th>Membro</th><th>Papel</th><th>Desde</th><th>Ações</th></tr></thead>
        <tbody id="membersTable"><tr><td colspan="4">Faça login e selecione um workspace para ver os membros.</td></tr></tbody></table>
      </div>
      <div id="inviteBox"></div>
      <div id="pendingInvites"></div>`;
    content.append(page);
    $("#workspaceSelect")?.addEventListener("change", () => { if ($("#swiriMembersPage")?.classList.contains("active")) void renderMembers(); });
  }

  async function renderMembers() {
    const status = $("#membersStatus"), tbody = $("#membersTable");
    const inviteBox = $("#inviteBox"), pendingBox = $("#pendingInvites");
    if (!status || !tbody) return;
    const user = await currentUser();
    const ws = workspaceId();
    if (!user || !ws) {
      status.textContent = "Faça login e selecione um workspace.";
      tbody.innerHTML = '<tr><td colspan="4">Faça login e selecione um workspace para ver os membros.</td></tr>';
      inviteBox.innerHTML = ""; pendingBox.innerHTML = "";
      return;
    }
    status.textContent = "Carregando membros…";
    const [wsRes, memRes] = await Promise.all([
      sb.from("swiri_workspaces").select("id,name,owner_id").eq("id", ws).maybeSingle(),
      sb.from("swiri_workspace_members").select("user_id,role,created_at").eq("workspace_id", ws).order("created_at")
    ]);
    if (wsRes.error || memRes.error) {
      status.textContent = "Não foi possível carregar os membros: " + (wsRes.error || memRes.error).message;
      return;
    }
    const isOwner = wsRes.data?.owner_id === user.id;
    const members = memRes.data || [];
    const rows = [];
    // Dono pode não ter linha em members; exibe sempre no topo.
    if (wsRes.data?.owner_id && !members.some(m => m.user_id === wsRes.data.owner_id)) {
      rows.push({ user_id: wsRes.data.owner_id, role: "owner", created_at: null });
    }
    rows.push(...members);
    tbody.innerHTML = rows.map(m => {
      const isSelf = m.user_id === user.id;
      const who = isSelf ? esc(user.email || "Você") + " (você)" : "Usuário " + esc(String(m.user_id).slice(0, 8)) + "…";
      let actions = "—";
      if (isOwner && m.role !== "owner") {
        actions = `<select data-role-for="${esc(m.user_id)}" aria-label="Papel do membro" style="background:#0a0e14;color:var(--text);border:1px solid var(--border);border-radius:6px;padding:5px">
            ${["admin", "analyst", "viewer"].map(r => `<option value="${r}"${r === m.role ? " selected" : ""}>${roleLabel(r)}</option>`).join("")}
          </select>
          <button class="btn btn-danger btn-sm" type="button" data-remove="${esc(m.user_id)}">Remover</button>`;
      }
      return `<tr><td>${who}</td><td><span class="badge">${esc(roleLabel(m.role))}</span></td><td>${esc(dt(m.created_at))}</td><td>${actions}</td></tr>`;
    }).join("") || '<tr><td colspan="4">Nenhum membro além do dono.</td></tr>';

    tbody.querySelectorAll("[data-role-for]").forEach(sel => sel.addEventListener("change", async () => {
      const r = await sb.from("swiri_workspace_members").update({ role: sel.value })
        .eq("workspace_id", ws).eq("user_id", sel.dataset.roleFor);
      status.textContent = r.error ? "Falha ao alterar papel: " + r.error.message : "Papel atualizado.";
      if (!r.error) void renderMembers();
    }));
    tbody.querySelectorAll("[data-remove]").forEach(btn => btn.addEventListener("click", async () => {
      if (!window.confirm("Remover este membro do workspace? Ele perde o acesso imediatamente.")) return;
      const r = await sb.from("swiri_workspace_members").delete()
        .eq("workspace_id", ws).eq("user_id", btn.dataset.remove);
      status.textContent = r.error ? "Falha ao remover: " + r.error.message : "Membro removido.";
      if (!r.error) void renderMembers();
    }));

    if (!isOwner) {
      status.textContent = "Você está vendo a lista de membros. Somente o dono do workspace pode convidar, alterar papéis e remover membros.";
      inviteBox.innerHTML = ""; pendingBox.innerHTML = "";
      return;
    }
    status.textContent = "Você é o dono deste workspace e pode gerenciar os membros.";
    inviteBox.innerHTML = `
      <div class="card" style="margin-bottom:16px">
        <h3>Convidar membro</h3>
        <p class="page-desc" style="margin-top:6px">Como funciona: <b>1)</b> gere o convite — o SWIRI <b>envia o email</b> para a pessoa com o link de aceite; <b>2)</b> ela abre o link e entra com a conta do email convidado (Google ou senha); o aceite é automático e ela passa a ver este workspace com o papel escolhido. O link vale por 7 dias e é de uso único. Se o envio falhar, a tela avisa e mostra o link para você enviar manualmente.</p>
        <form id="inviteForm" style="display:flex;gap:8px;flex-wrap:wrap;align-items:flex-end;margin-top:10px">
          <div class="field" style="flex:1;min-width:220px"><label>Email do convidado</label>
            <input id="inviteEmail" type="email" required placeholder="pessoa@empresa.com.br"></div>
          <div class="field"><label>Papel</label>
            <select id="inviteRole" style="background:#0a0e14;color:var(--text);border:1px solid var(--border);border-radius:6px;padding:8px">
              <option value="viewer">Leitor</option><option value="analyst">Analista</option><option value="admin">Admin</option>
            </select></div>
          <button class="btn btn-primary" type="submit" id="inviteSend">Gerar convite</button>
        </form>
        <div id="inviteResult" style="margin-top:12px"></div>
      </div>`;
    $("#inviteForm").addEventListener("submit", async e => {
      e.preventDefault();
      const btn = $("#inviteSend"), result = $("#inviteResult");
      btn.disabled = true; btn.textContent = "Gerando…";
      const inviteEmail = $("#inviteEmail").value.trim();
      const inviteRole = $("#inviteRole").value;
      // Caminho principal: Edge Function envia o email (SMTP Zoho).
      // Fallback honesto: link manual pela RPC, com aviso de que o
      // email não saiu.
      let data = null, emailSent = false, emailError = "";
      try {
        const inv = await sb.functions.invoke("swiri-invite", {
          body: { workspace_id: ws, email: inviteEmail, role: inviteRole }
        });
        if (inv.error) throw inv.error;
        if (!inv.data?.ok) throw new Error(inv.data?.error || "Servidor de convite indisponível.");
        data = inv.data; emailSent = true;
      } catch (e) {
        emailError = e?.message || String(e);
        const rpc = await sb.rpc("swiri_create_invite", {
          p_workspace_id: ws, p_email: inviteEmail, p_role: inviteRole
        });
        if (rpc.error) {
          btn.disabled = false; btn.textContent = "Gerar convite";
          result.innerHTML = `<p class="page-desc">Não foi possível gerar o convite: ${esc(rpc.error.message)}${/function|schema cache/i.test(rpc.error.message) ? " — a migração de convites ainda não foi aplicada no Supabase." : ""}</p>`;
          return;
        }
        data = rpc.data;
      }
      btn.disabled = false; btn.textContent = "Gerar convite";
      lastInviteLink = data.link || (location.origin + location.pathname + "?convite=" + encodeURIComponent(data.token));
      result.innerHTML = `
        <p class="page-desc"><b>Convite criado para ${esc(data.email)}</b> (${esc(roleLabel(data.role))}), válido até ${esc(dt(data.expires_at))}.
        ${emailSent
          ? "<b>Email enviado ✓</b> para esse endereço com o link de aceite. O link abaixo é uma cópia de reserva:"
          : "<b>O email não foi enviado</b> (" + esc(emailError) + "). Copie o link ou o texto pronto e envie para a pessoa — ele aparece <b>uma única vez</b> e só funciona logado com esse email:"}</p>
        <div style="display:flex;gap:8px;flex-wrap:wrap;margin-top:8px">
          <input id="inviteLink" readonly value="${esc(lastInviteLink)}" style="flex:1;min-width:240px;background:#0a0e14;border:1px solid var(--border);border-radius:8px;padding:10px;color:var(--text)">
          <button class="btn btn-ghost" type="button" id="inviteCopy">Copiar link</button>
          <button class="btn btn-ghost" type="button" id="inviteCopyText">Copiar texto pronto</button>
        </div>`;
      $("#inviteCopy").addEventListener("click", async () => {
        try { await navigator.clipboard.writeText(lastInviteLink); $("#inviteCopy").textContent = "Copiado ✓"; }
        catch { $("#inviteLink").select(); document.execCommand("copy"); }
      });
      $("#inviteCopyText").addEventListener("click", async () => {
        const texto = "Você foi convidado(a) para o workspace no SWIRI como " + roleLabel(data.role) +
          ". Abra o link e entre com a conta " + data.email + " (Google ou senha); o aceite é automático. " +
          "O link vale até " + dt(data.expires_at) + ": " + lastInviteLink;
        try { await navigator.clipboard.writeText(texto); $("#inviteCopyText").textContent = "Texto copiado ✓"; }
        catch { $("#inviteLink").select(); document.execCommand("copy"); }
      });
      void renderPending(ws);
    });
    void renderPending(ws);
  }

  async function renderPending(ws) {
    const box = $("#pendingInvites");
    if (!box) return;
    const { data, error } = await sb.from("swiri_workspace_invites")
      .select("id,email,role,expires_at,created_at")
      .eq("workspace_id", ws).is("accepted_at", null).is("revoked_at", null)
      .order("created_at", { ascending: false });
    if (error) {
      box.innerHTML = `<div class="card"><h3>Convites pendentes</h3><p class="page-desc">Indisponível: ${esc(error.message)} — a migração de convites ainda não foi aplicada no Supabase.</p></div>`;
      return;
    }
    const rows = (data || []).map(i => `<tr><td>${esc(i.email)}</td><td>${esc(roleLabel(i.role))}</td><td>${esc(dt(i.expires_at))}</td>
      <td><button class="btn btn-danger btn-sm" type="button" data-revoke="${esc(i.id)}">Revogar</button></td></tr>`).join("");
    box.innerHTML = `<p class="page-desc" style="margin-bottom:8px">Convite pendente = link gerado e ainda não aceito. O link não pode ser exibido de novo (no banco fica só o hash): se você perdeu o link, revogue e gere outro — gerar um novo para o mesmo email revoga o anterior automaticamente.</p>
      <div class="card" style="padding:0;overflow:hidden">
      <table><thead><tr><th>Convite pendente</th><th>Papel</th><th>Expira</th><th>Ações</th></tr></thead>
      <tbody>${rows || '<tr><td colspan="4">Nenhum convite pendente.</td></tr>'}</tbody></table></div>`;
    box.querySelectorAll("[data-revoke]").forEach(btn => btn.addEventListener("click", async () => {
      if (!window.confirm("Revogar este convite? O link deixa de funcionar.")) return;
      const { error: rpcError } = await sb.rpc("swiri_revoke_invite", { p_invite_id: btn.dataset.revoke });
      if (rpcError) { $("#membersStatus").textContent = "Falha ao revogar: " + rpcError.message; return; }
      void renderPending(ws);
    }));
  }

  // Aceite de convite: ?convite=TOKEN. O token é guardado em
  // sessionStorage assim que o link abre, porque o login Google
  // retorna para origin+pathname SEM o ?convite= — sem guardar, o
  // aceite se perdia em silêncio após o login.
  const INVITE_KEY = "swiri_pending_invite";
  function stashInviteToken() {
    const token = new URLSearchParams(location.search).get("convite");
    if (token) { try { sessionStorage.setItem(INVITE_KEY, token); } catch { /* sem storage: usa a URL */ } }
    return token || (() => { try { return sessionStorage.getItem(INVITE_KEY); } catch { return null; } })();
  }
  function clearInviteToken() {
    try { sessionStorage.removeItem(INVITE_KEY); } catch { /* ok */ }
    try {
      const u = new URL(location.href);
      u.searchParams.delete("convite");
      history.replaceState(history.state, document.title, u.pathname + u.search);
    } catch { /* mantém URL */ }
  }
  function inviteBanner(text) {
    let el = $("#swiriInviteBanner");
    if (!el) {
      el = document.createElement("div");
      el.id = "swiriInviteBanner";
      el.setAttribute("role", "status");
      el.style.cssText = "position:fixed;left:12px;right:12px;bottom:12px;z-index:9999;background:#0a1622;border:1px solid var(--accent,#22d3ee);border-radius:10px;padding:12px 14px;color:var(--text,#e5e7eb);font-size:14px;line-height:1.45";
      document.body.append(el);
    }
    el.textContent = text;
  }
  let accepting = false;
  async function tryAcceptInvite() {
    if (accepting) return;
    const token = stashInviteToken();
    if (!token) return;
    const user = await currentUser();
    if (!user) {
      inviteBanner("Convite reconhecido ✓ Para aceitar, entre acima com a conta do email convidado (Google ou senha). Se ainda não tem conta, use Criar conta com esse mesmo email — o cadastro não exige confirmação por e-mail. O aceite é automático após o cadastro ou login.");
      return; // aguarda login; onAuthStateChange chama de novo (token guardado)
    }
    accepting = true;
    const { data, error } = await sb.rpc("swiri_accept_invite", { p_token: token });
    accepting = false;
    mount();
    document.querySelector('.nav-item[data-page="members"]')?.click();
    const status = $("#membersStatus");
    if (!error) {
      clearInviteToken();
      inviteBanner("Convite aceito ✓ Você entrou no workspace como " + roleLabel(data?.role) + ". Se ele ainda não aparecer no seletor de workspaces, recarregue a página.");
      if (status) status.textContent = "Convite aceito ✓ Você entrou no workspace como " + roleLabel(data?.role) + ". Recarregue a página para ele aparecer no seletor de workspaces.";
      return;
    }
    // Email diferente: NÃO consome nem apaga o convite — a pessoa pode
    // sair e entrar com a conta convidada que o aceite tenta de novo.
    const wrongEmail = /outro email/i.test(error.message || "");
    if (!wrongEmail) clearInviteToken(); // revogado/expirado/usado/inválido: terminal
    const msg = wrongEmail
      ? "Este convite foi emitido para outro email e você está logado como " + (user.email || "outra conta") + ". Saia e entre com a conta convidada — o convite continua válido e o aceite tenta de novo após o login."
      : "Não foi possível aceitar o convite: " + error.message;
    inviteBanner(msg);
    if (status) status.textContent = msg;
  }

  mount();
  void tryAcceptInvite();
  sb.auth.onAuthStateChange(event => {
    if (event === "SIGNED_IN" || event === "INITIAL_SESSION") void tryAcceptInvite();
  });
})();
