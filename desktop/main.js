// UHIS desktop, main process: the ONLY part of the app that talks to Oracle.
//
// Thin shell (decision of 9 Dec): every rule, role check and calculation stays in PL/SQL.
// This file only (1) opens ONE connection as URUGO_API, (2) calls PKG_UHIS_API by names
// from a fixed whitelist, with bind variables, and (3) hands rows or the error text to the
// screen. URUGO_API can only EXECUTE packages (D20): this app cannot read or change a table.
//
// Why fixed connections and not a pool: the UHIS login (pkg_security) lives in the database
// SESSION; a connection taken from a pool could be another, logged-out session. So the app
// opens exactly TWO sessions at login and logs the same user in on both:
//   conn   - every page (reads and actions)
//   aiConn - Ask UHIS only: the model needs 20-45 s, and a connection runs one call at a
//            time, so on its own session the pages stay fast while the AI is thinking.
// (The audit log therefore shows two LOGIN lines per sign-in: one per session.)
// The database password is typed on the first screen and kept only in this connection:
// never written to a file, never sent back to the screen.

const { app, BrowserWindow, ipcMain } = require('electron');
const path = require('path');
const oracledb = require('oracledb');            // "thin" mode: no Oracle Client install needed

const CONNECT_STRING = 'localhost:1521/XEPDB1';
let conn = null;                                  // the session for the pages
let aiConn = null;                                // the session for Ask UHIS

// ------------------------------------------------------------------ whitelists
// Reads: PKG_UHIS_API functions that RETURN SYS_REFCURSOR, with their parameter count.
const READS = {
  district_need: 0, scenarios: 0, scenario_allocation: 1, compare_scenarios: 3,
  mutuelle: 6, connections: 2, support_by_quintile: 0, support_vs_need: 0,
  forecast_accuracy: 0, district_forecast: 0, alerts: 0,
  load_report: 0, audit_log: 1, users: 0, ai_questions: 1, my_questions: 1,
  pipeline_status: 0
};
// Actions: PKG_UHIS_API procedures (they change data; the package checks role and rules).
const ACTIONS = { allocate: 1, submit: 1, approve: 1, reject: 2, run_assessment: 0, run_forecast: 0,
                  pipeline_run_now: 0, auto_load_on: 1, auto_load_off: 0,
                  // users: ADMIN (checked in PKG_SECURITY); change_password: anyone, for themselves
                  create_user: 5, set_status: 2, reset_password: 2, delete_user: 1, change_password: 2 };   // data refresh: ADMIN (checked in PL/SQL)

// An Oracle error as a user should read it: the first line, keeping the code so the screen
// shows the same error as the CLI ("ORA-20106: R6: the scenario ... is locked").
function userMessage(err) {
  const first = String(err && err.message || err).split('\n')[0];
  return first.replace(/^NJS-\d+: /, '');
}

// Run fn(); return { ok: true, ...result } or { ok: false, error } for the screen.
async function guarded(fn) {
  try {
    if (!conn) return { ok: false, error: 'Not connected: please log in.' };
    return { ok: true, ...(await fn()) };
  } catch (err) {
    return { ok: false, error: userMessage(err) };
  }
}

// Binds :a0, :a1 ... for n arguments; empty text becomes NULL.
function bindsFor(args, n) {
  const binds = {};
  const names = [];
  for (let i = 0; i < n; i++) {
    const v = args[i];
    binds['a' + i] = (v === '' || v === undefined) ? null : v;
    names.push(':a' + i);
  }
  return { binds, list: names.join(', ') };
}

// ------------------------------------------------------------------ handlers
// Open one session as URUGO_API and log the UHIS user in on it.
async function openSession(dbPassword, username, password) {
  const c = await oracledb.getConnection({ user: 'URUGO_API', password: dbPassword, connectString: CONNECT_STRING });
  try {
    c.callTimeout = 180000;                         // Ask UHIS can take ~45 s; 3 min max
    await c.execute('BEGIN pkg_uhis_api.login(:u, :p); END;', { u: username, p: password });
    return c;
  } catch (err) {
    await c.close().catch(() => {});
    throw err;
  }
}

async function closeSession(c) {
  if (!c) return;
  await c.execute('BEGIN pkg_uhis_api.logout; END;').catch(() => {});
  await c.close().catch(() => {});
}

ipcMain.handle('login', async (_e, dbPassword, username, password) => {
  await closeSession(conn); await closeSession(aiConn);
  conn = aiConn = null;
  try {
    conn = await openSession(dbPassword, username, password);
    aiConn = await openSession(dbPassword, username, password);
    const r = await conn.execute(
      'SELECT pkg_uhis_api.current_username AS username, pkg_uhis_api.current_role AS role FROM dual',
      [], { outFormat: oracledb.OUT_FORMAT_OBJECT });
    return { ok: true, user: r.rows[0].USERNAME, role: r.rows[0].ROLE };
  } catch (err) {
    await closeSession(conn); await closeSession(aiConn);
    conn = aiConn = null;
    return { ok: false, error: userMessage(err) };
  }
});

ipcMain.handle('logout', async () => {
  await closeSession(conn); await closeSession(aiConn);
  conn = aiConn = null;
  return { ok: true };
});

// A read: call the function, fetch its cursor, return columns + rows.
ipcMain.handle('read', (_e, name, args = []) => guarded(async () => {
  if (!(name in READS)) throw new Error('Unknown view: ' + name);
  const { binds, list } = bindsFor(args, READS[name]);
  binds.c = { dir: oracledb.BIND_OUT, type: oracledb.CURSOR };
  const r = await conn.execute(`BEGIN :c := pkg_uhis_api.${name}(${list}); END;`, binds,
                               { outFormat: oracledb.OUT_FORMAT_OBJECT });
  const rs = r.outBinds.c;
  const columns = rs.metaData.map(m => m.name);
  const rows = await rs.getRows(2000);
  await rs.close();
  return { columns, rows };
}));

// An action: call the procedure, commit. The package raises an error when a rule says no.
ipcMain.handle('act', (_e, name, args = []) => guarded(async () => {
  if (!(name in ACTIONS)) throw new Error('Unknown action: ' + name);
  const { binds, list } = bindsFor(args, ACTIONS[name]);
  await conn.execute(`BEGIN pkg_uhis_api.${name}(${list}); END;`, binds, { autoCommit: true });
  return {};
}));

// Create a scenario: the only action with an OUT value (the new id).
ipcMain.handle('createScenario', (_e, a) => guarded(async () => {
  const r = await conn.execute(
    `BEGIN pkg_uhis_api.create_scenario(:name, :budget, :sh, :se, :sw, :wp, :wh, :ww, :id); END;`,
    { name: a.name, budget: a.budget, sh: a.sh, se: a.se, sw: a.sw, wp: a.wp, wh: a.wh, ww: a.ww,
      id: { dir: oracledb.BIND_OUT, type: oracledb.NUMBER } },
    { autoCommit: true });
  return { id: r.outBinds.id };
}));

// New version: a DRAFT copy of a submitted, approved or rejected scenario; returns its id.
ipcMain.handle('newVersion', (_e, id) => guarded(async () => {
  const r = await conn.execute('BEGIN pkg_uhis_api.new_version(:sid, :id); END;',
    { sid: id, id: { dir: oracledb.BIND_OUT, type: oracledb.NUMBER } }, { autoCommit: true });
  return { id: r.outBinds.id };
}));

// Ask UHIS: the function returns a CLOB, fetched as text.
ipcMain.handle('ask', (_e, question) => guarded(async () => {
  const r = await aiConn.execute('BEGIN :a := pkg_uhis_api.ask(:q); END;',
    { q: question, a: { dir: oracledb.BIND_OUT, type: oracledb.STRING, maxSize: 32767 } });
  return { answer: r.outBinds.a };
}));

// ------------------------------------------------------------------ windows
// Splash first: a small frameless window with the logo, shown at once. The main window
// loads hidden behind it and appears when it is ready (at least SPLASH_MS after start),
// so the user never sees a blank or half-drawn window.
const SPLASH_MS = 1800;
const ICON = path.join(__dirname, 'assets', 'icon.png');

function createWindows() {
  const started = Date.now();
  const splash = new BrowserWindow({
    width: 440, height: 360, frame: false, resizable: false, movable: true,
    alwaysOnTop: true, center: true, backgroundColor: '#ffffff', icon: ICON,
    webPreferences: { contextIsolation: true, nodeIntegration: false, sandbox: true }
  });
  splash.loadFile(path.join(__dirname, 'renderer', 'splash.html'));

  const win = new BrowserWindow({
    width: 1200, height: 780, minWidth: 960, minHeight: 620, show: false, center: true,
    title: 'URUGO-HIS', icon: ICON, backgroundColor: '#ffffff',
    webPreferences: {
      preload: path.join(__dirname, 'preload.js'),
      contextIsolation: true,                       // the page cannot reach Node or this file
      nodeIntegration: false,
      sandbox: true
    }
  });
  win.setMenuBarVisibility(false);
  win.loadFile(path.join(__dirname, 'renderer', 'index.html'));
  win.once('ready-to-show', () => {
    const wait = Math.max(0, SPLASH_MS - (Date.now() - started));
    setTimeout(() => { splash.destroy(); win.show(); win.focus(); }, wait);
  });
}

app.whenReady().then(createWindows);
app.on('window-all-closed', async () => {
  await closeSession(conn); await closeSession(aiConn);
  app.quit();
});
