import { supabase as sb } from "./swiri-supabase.js";

// SWIRI — Membros e convites do workspace.
// Escrita exclusiva do dono (RLS + RPCs). Token de convite é exibido
// uma única vez; no banco fica só o hash. Aceite via ?convite=TOKEN
// exige login com o mesmo email convidado.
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
      <p class="page-desc">Quem tem acesso a este workspace e com qual papel. Somente o dono convida, altera papéis e remove membros. Convites valem por 7 dias e só podem ser aceitos pela conta com o email convidado.</p>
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
      const { data, error } = await sb.rpc("swiri_create_invite", {
        p_workspace_id: ws,
        p_email: $("#inviteEmail").value.trim(),
        p_role: $("#inviteRole").value
      });
      btn.disabled = false; btn.textContent = "Gerar convite";
      if (error) {
        result.innerHTML = `<p class="page-desc">Não foi possível gerar o convite: ${esc(error.message)}${/function|schema cache/i.test(error.message) ? " — a migração de convites ainda não foi aplicada no Supabase." : ""}</p>`;
        return;
      }
      lastInviteLink = location.origin + location.pathname + "?convite=" + encodeURIComponent(data.token);
      result.innerHTML = `
        <p class="page-desc"><b>Convite criado para ${esc(data.email)}</b> (${esc(roleLabel(data.role))}), válido até ${esc(dt(data.expires_at))}.
        Envie o link abaixo para a pessoa — ele aparece <b>uma única vez</b> e só funciona logado com esse email:</p>
        <div style="display:flex;gap:8px;flex-wrap:wrap;margin-top:8px">
          <input id="inviteLink" readonly value="${esc(lastInviteLink)}" style="flex:1;min-width:240px;background:#0a0e14;border:1px solid var(--border);border-radius:8px;padding:10px;color:var(--text)">
          <button class="btn btn-ghost" type="button" id="inviteCopy">Copiar link</button>
        </div>`;
      $("#inviteCopy").addEventListener("click", async () => {
        try { await navigator.clipboard.writeText(lastInviteLink); $("#inviteCopy").textContent = "Copiado ✓"; }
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
    box.innerHTML = `<div class="card" style="padding:0;overflow:hidden">
      <table><thead><tr><th>Convite pendente</th><th>Papel</th><th>Expira</th><th>Ações</th></tr></thead>
      <tbody>${rows || '<tr><td colspan="4">Nenhum convite pendente.</td></tr>'}</tbody></table></div>`;
    box.querySelectorAll("[data-revoke]").forEach(btn => btn.addEventListener("click", async () => {
      if (!window.confirm("Revogar este convite? O link deixa de funcionar.")) return;
      const { error: rpcError } = await sb.rpc("swiri_revoke_invite", { p_invite_id: btn.dataset.revoke });
      if (rpcError) { $("#membersStatus").textContent = "Falha ao revogar: " + rpcError.message; return; }
      void renderPending(ws);
    }));
  }

  // Aceite de convite: ?convite=TOKEN — após login, aceita e limpa a URL.
  let accepting = false;
  async function tryAcceptInvite() {
    if (accepting) return;
    const token = new URLSearchParams(location.search).get("convite");
    if (!token) return;
    const user = await currentUser();
    if (!user) return; // aguarda login; onAuthStateChange chama de novo
    accepting = true;
    const { data, error } = await sb.rpc("swiri_accept_invite", { p_token: token });
    try {
      const u = new URL(location.href);
      u.searchParams.delete("convite");
      history.replaceState(history.state, document.title, u.pathname + u.search);
    } catch { /* mantém URL */ }
    accepting = false;
    mount();
    document.querySelector('.nav-item[data-page="members"]')?.click();
    const status = $("#membersStatus");
    if (status) {
      status.textContent = error
        ? "Não foi possível aceitar o convite: " + error.message
        : "Convite aceito ✓ Você entrou no workspace como " + roleLabel(data?.role) + ". Recarregue a página para ele aparecer no seletor de workspaces.";
    }
  }

  mount();
  void tryAcceptInvite();
  sb.auth.onAuthStateChange(event => {
    if (event === "SIGNED_IN" || event === "INITIAL_SESSION") void tryAcceptInvite();
  });
})();
