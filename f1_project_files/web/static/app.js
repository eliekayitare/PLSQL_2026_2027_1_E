function el(tag, props, children) {
  const node = document.createElement(tag);
  Object.entries(props || {}).forEach(([k, v]) => {
    if (k === "text") node.textContent = v;
    else if (k === "class") node.className = v;
    else node.setAttribute(k, v);
  });
  (children || []).forEach((c) => node.append(c));
  return node;
}

async function getJSON(url) {
  const r = await fetch(url);
  return r.json();
}

async function postJSON(url, body) {
  const r = await fetch(url, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) });
  return r.json();
}

function isNumber(v) {
  return typeof v === "number";
}

function renderTable(target, data) {
  target.replaceChildren();
  if (!data.rows.length) {
    target.append(el("p", { class: "empty", text: "No rows." }));
    return;
  }
  const head = el("tr", {}, data.columns.map((c, i) => el("th", { class: isNumber(data.rows[0][i]) ? "num" : "", text: c.replaceAll("_", " ") })));
  const body = data.rows.map((row) => el("tr", {}, row.map((v) => el("td", { class: isNumber(v) ? "num" : "", text: v === null ? "" : String(v) }))));
  target.append(el("div", { class: "scroll" }, [el("table", {}, [el("thead", {}, [head]), el("tbody", {}, body)])]));
}

function renderStrip(s) {
  const item = (n, label, cls) => el("span", { class: cls || "" }, [el("b", { text: String(n) }), document.createTextNode(label)]);
  document.getElementById("strip").replaceChildren(
    item(s.circuits, "circuits"),
    item(s.flagged, "flagged HIGH_RISK", "flagged"),
    item(s.approved, "approved"),
    item(s.suspended, "suspended"),
    item(s.warnings_high, "HIGH warnings for 2023")
  );
}

function renderTower(data, flagged) {
  const list = document.getElementById("tower");
  list.replaceChildren();
  const max = Math.max(...data.rows.map((r) => r[3]), 1);
  const fills = [];
  data.rows.forEach((r, i) => {
    const fill = el("div", { class: "bar-fill" });
    fill.style.width = "0%";
    fills.push([fill, (r[3] / max) * 100]);
    list.append(el("li", {}, [
      el("span", { class: "pos", text: String(i + 1) }),
      el("span", { class: "mark" + (flagged.includes(r[0]) ? " high" : ""), title: flagged.includes(r[0]) ? "Flagged HIGH_RISK" : "" }),
      el("span", { class: "name" }, [document.createTextNode(r[0]), el("small", { text: r[1] + " races, " + r[2] + " collisions" })]),
      el("div", { class: "bar-track" }, [fill]),
      el("span", { class: "val", text: r[3].toFixed(1) }),
    ]));
  });
  requestAnimationFrame(() => requestAnimationFrame(() => fills.forEach(([f, w]) => { f.style.width = w + "%"; })));
}

async function loadOverview() {
  const d = await getJSON("/api/overview");
  renderStrip(d.strip);
  renderTower(d.tower, d.flagged);
  renderTable(document.getElementById("constructors"), d.constructors);
  renderTable(document.getElementById("era"), d.era);
  renderTable(document.getElementById("warnings"), d.warnings);
  renderTable(document.getElementById("load"), d.load);
}

const tabs = document.querySelectorAll(".tabs button");
tabs.forEach((b) => b.addEventListener("click", () => {
  tabs.forEach((x) => x.setAttribute("aria-selected", String(x === b)));
  document.querySelectorAll(".pane").forEach((p) => { p.hidden = p.id !== "tab-" + b.dataset.tab; });
}));

let users = [];
const userSelect = document.getElementById("user");
const roleLabel = document.getElementById("role");

function showRole() {
  const u = users.find((x) => x.username === userSelect.value);
  roleLabel.textContent = u ? u.role.replaceAll("_", " ").toLowerCase() + (u.status === "INACTIVE" ? " (inactive)" : "") : "";
}

async function loadUsers() {
  users = await getJSON("/api/users");
  users.forEach((u) => userSelect.append(el("option", { value: u.username, text: u.username + " (" + u.full_name + ")" })));
  showRole();
}
userSelect.addEventListener("change", showRole);

let actionList = [];
let current = null;
const terminal = document.getElementById("terminal");
const runButton = document.getElementById("run");

function pickAction(a) {
  current = a;
  document.querySelectorAll("#action-list button").forEach((b) => b.setAttribute("aria-current", String(b.dataset.id === a.id)));
  document.getElementById("action-title").textContent = a.label;
  document.getElementById("action-who").textContent = "Allowed for: " + a.who + ". The database decides, not this page.";
  const fields = document.getElementById("fields");
  fields.replaceChildren();
  a.fields.forEach((f) => {
    let input;
    if (f.type === "select") {
      input = el("select", { name: f.name, id: "f-" + f.name }, f.options.map((o) => el("option", { value: o, text: o })));
    } else {
      input = el("input", { name: f.name, id: "f-" + f.name, type: f.type === "number" ? "number" : "text", step: "any" });
      if (f.default !== null && f.default !== undefined) input.value = f.default;
    }
    fields.append(el("div", { class: "field" }, [el("label", { for: "f-" + f.name, text: f.label }), input]));
  });
  runButton.disabled = false;
}

function showOutput(lines) {
  terminal.replaceChildren();
  lines.forEach((line) => {
    const cls = line.startsWith("[OK]") ? "ok" : line.startsWith("[ERROR]") ? "error" : "plain";
    terminal.append(el("div", { class: cls, text: line || " " }));
  });
  if (!lines.length) terminal.textContent = "The database returned no output.";
}

async function loadActions() {
  actionList = await getJSON("/api/actions");
  const holder = document.getElementById("action-list");
  let group = null;
  actionList.forEach((a) => {
    if (a.group !== group) {
      group = a.group;
      holder.append(el("h3", { text: group }));
    }
    const b = el("button", { type: "button", "data-id": a.id, text: a.label });
    b.addEventListener("click", () => pickAction(a));
    holder.append(b);
  });
}

document.getElementById("action-form").addEventListener("submit", async (e) => {
  e.preventDefault();
  if (!current) return;
  const values = {};
  current.fields.forEach((f) => { values[f.name] = document.getElementById("f-" + f.name).value; });
  runButton.disabled = true;
  terminal.textContent = "Running " + current.id + " as " + userSelect.value + " ...";
  try {
    const res = await postJSON("/api/action", { action: current.id, username: userSelect.value, values });
    showOutput(res.lines);
    if (current.group !== "Reports") loadOverview();
  } catch (err) {
    showOutput(["[ERROR] The page could not reach the server."]);
  }
  runButton.disabled = false;
});

const chat = document.getElementById("chat");

function renderAnswer(a) {
  const box = el("div", { class: "msg-a" + (a.text && !a.rows.length && !a.source ? " refused" : "") });
  if (a.headline) box.append(el("h3", { text: a.headline }));
  if (a.rows.length) {
    const holder = el("div", {});
    renderTable(holder, { columns: a.columns, rows: a.rows });
    box.append(holder);
  }
  if (a.text) box.append(el("p", { text: a.text, style: "margin:0" }));
  if (a.source) box.append(el("div", { class: "src", text: "Source view: " + a.source }));
  if (a.note) box.append(el("div", { class: "note", text: a.note }));
  return box;
}

async function ask(question) {
  chat.append(el("div", { class: "msg-q", text: question }));
  const waiting = el("div", { class: "msg-a", text: "Looking up the data ..." });
  chat.append(waiting);
  chat.scrollTop = chat.scrollHeight;
  try {
    const a = await postJSON("/api/ask", { question });
    waiting.replaceWith(renderAnswer(a));
  } catch (err) {
    waiting.replaceWith(el("div", { class: "msg-a refused", text: "The page could not reach the server." }));
  }
  chat.scrollTop = chat.scrollHeight;
}

document.getElementById("ask-form").addEventListener("submit", (e) => {
  e.preventDefault();
  const input = document.getElementById("question");
  const q = input.value.trim();
  if (!q) return;
  input.value = "";
  ask(q);
});
document.querySelectorAll(".chip").forEach((c) => c.addEventListener("click", () => ask(c.textContent)));

loadUsers();
loadActions();
loadOverview();

const fab = document.getElementById("ask-fab");
function setAsk(open) {
  document.body.classList.toggle("ask-open", open);
  fab.setAttribute("aria-expanded", String(open));
  if (open) document.getElementById("question").focus();
  else fab.focus();
}
fab.addEventListener("click", () => setAsk(true));
document.getElementById("ask-close").addEventListener("click", () => setAsk(false));
document.addEventListener("keydown", (e) => { if (e.key === "Escape" && document.body.classList.contains("ask-open")) setAsk(false); });

// Drag the panel's left edge (or focus it and use the arrow keys) to change its width.
const askPanel = document.getElementById("ask-panel");
const grip = el("div", { class: "ask-grip", role: "separator", tabindex: "0", "aria-orientation": "vertical",
  "aria-label": "Resize the panel", title: "Drag to resize, double-click to reset" });
askPanel.prepend(grip);

function setAskWidth(px) {
  const max = Math.max(300, window.innerWidth * 0.8);
  const width = Math.round(Math.min(Math.max(px, 300), max));
  document.documentElement.style.setProperty("--ask-w", width + "px");
  localStorage.setItem("askWidth", width);
}

grip.addEventListener("pointerdown", (e) => {
  e.preventDefault();
  grip.setPointerCapture(e.pointerId);
  document.body.classList.add("ask-resizing");
});
grip.addEventListener("pointermove", (e) => {
  if (grip.hasPointerCapture(e.pointerId)) setAskWidth(document.documentElement.clientWidth - e.clientX);
});
grip.addEventListener("lostpointercapture", () => document.body.classList.remove("ask-resizing"));
grip.addEventListener("dblclick", () => setAskWidth(390));
grip.addEventListener("keydown", (e) => {
  if (e.key !== "ArrowLeft" && e.key !== "ArrowRight") return;
  e.preventDefault();
  setAskWidth(askPanel.offsetWidth + (e.key === "ArrowLeft" ? 20 : -20));
});

const savedWidth = Number(localStorage.getItem("askWidth"));
if (savedWidth) setAskWidth(savedWidth);
