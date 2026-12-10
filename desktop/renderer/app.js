// UHIS desktop, the screen. It only shows things: every number comes from PKG_UHIS_API
// through window.uhis (preload.js), and every refusal is the database's own message.
// Data is put on the page with textContent only, never innerHTML: a value from the
// database can never be run as HTML. Charts are drawn here as plain SVG (no library).

const $ = (id) => document.getElementById(id);
const SVG = 'http://www.w3.org/2000/svg';
const BLUE = '#105CAF', DARK = '#0B3D91', GREY = '#C4C9D2', RED = '#B42318';
const REFRESH_MS = 60000;                          // Home re-reads the database every minute
let refreshTimer = null;
let ROLE = null;                                   // set at login, from the database

// What each alert means: shown when the mouse is on WARNING / CRITICAL. The rules
// themselves live in the triggers; this is only the explanation for the reader.
const ALERT_HELP = {
  'BUDGET:WARNING': ['Budget warning (trigger T4)',
    'Approved scenarios have committed 90 % or more of the programme budget',
    '(parameter BUDGET_ALERT_SHARE = 0.90).',
    'Little money is left: a new approval above the remainder is refused (rule R3).'],
  'FORECAST:CRITICAL': ['Forecast critical (trigger T6)',
    'The 2027 forecast is HIGHER than the 2024 rate:',
    'poverty in this district is expected to rise.'],
  'FORECAST:WARNING': ['Forecast warning (trigger T6)',
    'Poverty is falling, but by less than 0.5 point a year',
    '(parameter FORECAST_STALL_PP_YEAR): improving too slowly.',
    'The forecast shows a direction, not an exact number (backtest error about 11 points).']
};
const alertHelp = (type, severity) => ALERT_HELP[(type || 'FORECAST') + ':' + severity];

// Which pages each role can use. DISPLAY ONLY: it hides what would be refused anyway.
// The database still checks every call (pkg_security.require_role), so a wrong entry
// here can never give access; it would only show a button that answers "not allowed".
// Mirrors PKG_UHIS_CLI.help.
const ALL = ['ANALYST', 'DISTRICT_OFFICER', 'BUDGET_OFFICER', 'ADMIN', 'AUDITOR'];
const PLANNERS = ['ANALYST', 'BUDGET_OFFICER', 'ADMIN', 'AUDITOR'];
const CAN = {
  home: ALL, need: ALL, support: ALL, forecast: ALL,
  scenarios: PLANNERS, scenarioWork: ['ANALYST'],
  mutuelle: ['ANALYST', 'BUDGET_OFFICER'], connections: ['ANALYST', 'BUDGET_OFFICER'],
  admin: ['ADMIN', 'ANALYST', 'AUDITOR'], imports: ['ADMIN', 'ANALYST', 'AUDITOR'],
  users: ['ADMIN', 'AUDITOR'], manageUsers: ['ADMIN'], audit: ['ADMIN', 'AUDITOR'], aiLog: ['ADMIN', 'AUDITOR'],
  pipeline: ['ADMIN'], pipelineStatus: ['ADMIN', 'AUDITOR']
};
const can = (what) => (CAN[what] || []).includes(ROLE);

// Show only the menu entries this role can use; hide a group title left empty.
function applyRole() {
  document.querySelectorAll('#nav button').forEach(b => b.classList.toggle('hidden', !can(b.dataset.page)));
  document.querySelectorAll('#nav .nav-group').forEach(g => {
    let n = g.nextElementSibling, any = false;
    while (n && !n.classList.contains('nav-group')) { if (!n.classList.contains('hidden')) any = true; n = n.nextElementSibling; }
    g.classList.toggle('hidden', !any);
  });
}

// ------------------------------------------------------------------ small helpers
function el(tag, props = {}, children = []) {
  const e = document.createElement(tag);
  Object.assign(e, props);
  for (const c of [].concat(children)) if (c !== null && c !== undefined) e.append(c);
  return e;
}
function svg(tag, attrs = {}, children = []) {
  const e = document.createElementNS(SVG, tag);
  for (const [k, v] of Object.entries(attrs)) e.setAttribute(k, v);
  for (const c of [].concat(children)) e.append(c);
  return e;
}
function fmt(v, digits = 4) {
  if (v === null || v === undefined) return '';
  if (v instanceof Date) return v.toISOString().slice(0, 16).replace('T', ' ');
  if (typeof v === 'number') return v.toLocaleString('en-US', { maximumFractionDigits: digits });
  return String(v);
}
const message = (text, kind = 'error') => el('p', { className: kind, textContent: text });
const skeleton = (h = 140) => el('div', { className: 'skeleton', style: `height:${h}px` });

// A table from { columns, rows }; numbers are right-aligned.
// Column meanings, shown when the mouse is on a column header (any table that has the column).
const COLUMN_HELP = {
  HOUSEHOLDS: ['Households in the district (weighted: survey households x their EICV7 weight)'],
  PRICED_OUT: ['Priced out: the Mutuelle contribution of the household',
    'is more than it can pay (5 % of its capacity to pay;', 'nothing at all below the food poverty line)'],
  COVERED: ['Brought in by the subsidy: priced out, but the gap', '(contribution minus what it can pay) is within the maximum subsidy'],
  STILL_PRICED_OUT: ['Still priced out: the gap is larger than the maximum subsidy,', 'so even with the subsidy the household cannot join'],
  SUBSIDY_COST_RWF: ['What the government pays per year:', 'exactly the gap of each household the subsidy brings in'],
  REVENUE_RWF: ['What enrolled households still pay per year', '(their contribution minus the subsidy; priced-out households pay nothing)']
};

function table(result) {
  if (!result.rows.length) return message('No rows.', 'note');
  // a column is numeric when its values are numbers: then header AND cells align right
  const numeric = new Set(result.columns.filter(c => result.rows.some(r => typeof r[c] === 'number')));
  const head = el('tr', {}, result.columns.map(c =>
    (() => { const th = el('th', { textContent: c.replace(/_/g, ' ').toLowerCase(), className: numeric.has(c) ? 'num' : '' });
             if (COLUMN_HELP[c]) { th.classList.add('has-help'); tip(th, COLUMN_HELP[c]); } return th; })()));
  const body = result.rows.map(r => el('tr', {}, result.columns.map(c => {
    const td = el('td', { textContent: fmt(r[c]), className: numeric.has(c) ? 'num' : '' });
    const help = (c === 'SEVERITY' || c === 'ALERT') && r[c] ? alertHelp(r.TYPE, r[c]) : null;
    if (help) { td.className = 'sev-cell ' + (r[c] === 'CRITICAL' ? 'crit' : 'warn'); tip(td, help); }
    return td;
  })));
  return el('div', { className: 'table-wrap' }, el('table', {}, [el('thead', {}, head), el('tbody', {}, body)]));
}

// Run a read and put its table (or the error) into a box.
async function show(box, title, name, args = []) {
  box.replaceChildren(el('h3', { textContent: title }), skeleton());
  const r = await window.uhis.read(name, args);
  box.replaceChildren(el('h3', { textContent: title }), r.ok ? table(r) : message(r.error));
}

function input(id, label, value = '', type = 'text') {
  return el('label', { textContent: label }, el('input', { id, value, type }));
}
const val = (id) => $(id).value.trim();
const num = (id) => (val(id) === '' ? null : Number(val(id)));

// ------------------------------------------------------------------ tooltip + live clock
function tip(target, lines) {
  target.addEventListener('mousemove', (e) => {
    const t = $('tooltip');
    t.replaceChildren(...lines.map((l, i) => el(i ? 'div' : 'strong', { textContent: l })));
    t.classList.remove('hidden');
    // keep it inside the window: flip to the left / above the mouse near the right / bottom edge
    const w = t.offsetWidth, h = t.offsetHeight;
    const x = e.clientX + 14 + w > window.innerWidth - 8 ? e.clientX - 14 - w : e.clientX + 14;
    const y = e.clientY + 12 + h > window.innerHeight - 8 ? e.clientY - 12 - h : e.clientY + 12;
    t.style.left = Math.max(8, x) + 'px';
    t.style.top = Math.max(8, y) + 'px';
  });
  target.addEventListener('mouseleave', () => $('tooltip').classList.add('hidden'));
}
function markLive() {
  $('live-text').textContent = 'Live · updated ' + new Date().toLocaleTimeString('en-GB');
  $('live').classList.remove('pulse'); void $('live').offsetWidth; $('live').classList.add('pulse');
}

// ------------------------------------------------------------------ charts (SVG)
// Horizontal bars: rows [{label, value, highlight, tip: [..]}], one value label per bar.
function barsH(rows, { width = 520, max = null, digits = 2, suffix = '' } = {}) {
  const rowH = 26, left = 110, right = 60, h = rows.length * rowH + 8;
  const top = (max ?? Math.max(...rows.map(r => r.value), 0)) || 1;
  const s = svg('svg', { viewBox: `0 0 ${width} ${h}`, class: 'chart' });
  rows.forEach((r, i) => {
    const y = 4 + i * rowH, w = Math.max(2, (width - left - right) * r.value / top);
    const g = svg('g', { class: 'bar' });
    g.append(svg('text', { x: left - 8, y: y + 15, 'text-anchor': 'end', class: 'lbl' }, [r.label]));
    const rect = svg('rect', { x: left, y: y + 4, height: 14, rx: 4, width: 0, fill: r.highlight ? BLUE : GREY });
    g.append(rect, svg('text', { x: left + w + 6, y: y + 15, class: 'val' }, [fmt(r.value, digits) + suffix]));
    g.append(svg('rect', { x: 0, y, width, height: rowH, fill: 'transparent' }));    // hover target
    if (r.tip) tip(g, r.tip);
    s.append(g);
    setTimeout(() => { rect.style.width = w + 'px'; }, 40);                             // grows in (CSS transition)
  });
  return s;
}

// Vertical bars with a dashed reference line (e.g. the national average).
function barsV(rows, { height = 200, ref = null, suffix = '' } = {}) {
  const width = 420, bottom = 26, topPad = 22, n = rows.length, slot = (width - 20) / n;
  const top = (Math.max(...rows.map(r => r.value), ref ?? 0) * 1.15) || 1;
  const y = (v) => topPad + (height - bottom - topPad) * (1 - v / top);
  const s = svg('svg', { viewBox: `0 0 ${width} ${height}`, class: 'chart' });
  s.append(svg('line', { x1: 10, x2: width - 10, y1: height - bottom, y2: height - bottom, class: 'axis' }));
  rows.forEach((r, i) => {
    const x = 10 + i * slot + slot * 0.25, w = slot * 0.5;
    const g = svg('g', { class: 'bar' });
    const rect = svg('rect', { x, y: height - bottom, width: w, height: 0, rx: 4, fill: r.highlight ? BLUE : GREY });
    g.append(rect,
      svg('text', { x: x + w / 2, y: y(r.value) - 6, 'text-anchor': 'middle', class: 'val' }, [fmt(r.value, 1) + suffix]),
      svg('text', { x: x + w / 2, y: height - 8, 'text-anchor': 'middle', class: 'lbl' }, [r.label]));
    if (r.tip) tip(g, r.tip);
    s.append(g);
    setTimeout(() => { rect.style.y = y(r.value) + 'px'; rect.style.height = (height - bottom - y(r.value)) + 'px'; }, 40);
  });
  if (ref !== null) s.append(svg('line', { x1: 10, x2: width - 10, y1: y(ref), y2: y(ref), class: 'ref' }));   // explained in the card subtitle
  return s;
}

// Dumbbell: rate now (grey dot) -> forecast (blue dot, red when an alert is raised).
function dumbbell(rows, { width = 520 } = {}) {
  const rowH = 26, left = 110, right = 30, h = rows.length * rowH + 24;
  const all = rows.flatMap(r => [r.from, r.to]);
  const lo = Math.floor(Math.min(...all) / 5) * 5, hi = Math.ceil(Math.max(...all) / 5) * 5 || 1;
  const x = (v) => left + (width - left - right) * (v - lo) / (hi - lo || 1);
  const s = svg('svg', { viewBox: `0 0 ${width} ${h}`, class: 'chart' });
  rows.forEach((r, i) => {
    const y = 12 + i * rowH;
    const g = svg('g', { class: 'bar' });
    const col = r.alert ? RED : BLUE;
    g.append(svg('text', { x: left - 8, y: y + 4, 'text-anchor': 'end', class: 'lbl' }, [r.label]),
             svg('line', { x1: x(r.from), x2: x(r.to), y1: y, y2: y, stroke: GREY, 'stroke-width': 2 }),
             svg('circle', { cx: x(r.from), cy: y, r: 5, fill: GREY }),
             svg('circle', { cx: x(r.to), cy: y, r: 5, fill: col, stroke: '#fff', 'stroke-width': 2 }),
             svg('rect', { x: 0, y: y - rowH / 2, width, height: rowH, fill: 'transparent' }));
    tip(g, [r.label, `2024: ${fmt(r.from, 1)} %`, `2027 forecast: ${fmt(r.to, 1)} %`]
      .concat(r.alert ? [''].concat(alertHelp('FORECAST', r.alert) || ['Alert: ' + r.alert]) : []));
    s.append(g);
  });
  s.append(svg('text', { x: left, y: h - 4, class: 'reflbl' }, [`${lo} %`]),
           svg('text', { x: width - right, y: h - 4, 'text-anchor': 'end', class: 'reflbl' }, [`${hi} %`]));
  return s;
}

function card(title, sub, body) {
  return el('div', { className: 'card-box' }, [el('h3', { textContent: title }), sub ? el('p', { className: 'note', textContent: sub }) : null, body]);
}
function tile(label, value, sub, accent = false) {
  return el('div', { className: 'tile' + (accent ? ' accent' : '') },
    [el('span', { className: 'tile-label', textContent: label }), el('span', { className: 'tile-value', textContent: value }),
     el('span', { className: 'tile-sub', textContent: sub })]);
}

// ------------------------------------------------------------------ pages
const pages = {
  async home(page, quiet = false) {
    const tiles = el('div', { className: 'tiles' }, [skeleton(84), skeleton(84), skeleton(84), skeleton(84)]);
    const grid = el('div', { className: 'grid' }, [skeleton(300), skeleton(300), skeleton(300), skeleton(300)]);
    page.append(el('h2', { textContent: 'Overview' }), tiles, grid);

    const [need, quint, fc, al, sc] = await Promise.all([
      window.uhis.read('district_need'), window.uhis.read('support_by_quintile'),
      window.uhis.read('district_forecast'), window.uhis.read('alerts'),
      can('scenarios') ? window.uhis.read('scenarios') : Promise.resolve(null)]);   // not asked when not allowed
    if (!quiet && !page.isConnected) return;                         // user left the page meanwhile

    // tiles
    const hh = need.ok ? need.rows.reduce((a, r) => a + (r.HOUSEHOLDS || 0), 0) : null;
    const cov = quint.ok ? 100 * quint.rows.reduce((a, r) => a + r.SUPPORTED, 0) / quint.rows.reduce((a, r) => a + r.HOUSEHOLDS, 0) : null;
    const crit = al.ok ? al.rows.filter(r => r.SEVERITY === 'CRITICAL').length : 0;
    tiles.replaceChildren(
      tile('Households represented', hh === null ? '-' : fmt(Math.round(hh)), need.ok ? `${need.rows.length} district(s), weighted EICV7` : need.error),
      tile('Households supported', cov === null ? '-' : fmt(cov, 1) + ' %', ROLE === 'DISTRICT_OFFICER' ? 'national figure (Rwanda)' : 'VUP, public works, NSDS'),
      tile('Alerts', al.ok ? String(al.rows.length) : '-', al.ok ? `${crit} critical` : al.error, al.ok && al.rows.length > 0),
      sc ? tile('Scenarios', sc.ok ? String(sc.rows.length) : '-', sc.ok ? `${sc.rows.filter(r => r.STATUS === 'APPROVED').length} approved` : sc.error)
         : tile('Your district', need.ok && need.rows.length === 1 ? need.rows[0].DISTRICT : '-', 'figures limited to your district'));
    setBadge(al.ok ? al.rows.length : 0);

    // charts
    const charts = [];
    charts.push(card('Greatest need', 'District Need Index, top 10 (poverty, health access, water and sanitation)',
      need.ok ? barsH(need.rows.slice(0, 10).map((r, i) => ({ label: r.DISTRICT, value: r.NEED_INDEX, highlight: i < 3,
        tip: [r.DISTRICT + ' (rank ' + r.NEED_RANK + ')', `Need index ${fmt(r.NEED_INDEX)}`, `Poor ${fmt(r.POOR_PCT, 1)} %`,
              `No basic water or sanitation ${fmt(r.WASH_GAP_PCT, 1)} %`] }))) : message(need.error)));
    charts.push(card('Does support reach the poorest?', `${ROLE === 'DISTRICT_OFFICER' ? 'National figures (Rwanda), the same for every district. ' : ''}Households supported, by consumption quintile (Q1 = poorest). Dashed line: all households, ${fmt(cov, 1)} %`,
      quint.ok ? barsV(quint.rows.map(r => ({ label: 'Q' + r.QUINTILE, value: r.COVERAGE_PCT, highlight: r.QUINTILE === 1,
        tip: ['Quintile ' + r.QUINTILE, `${fmt(r.COVERAGE_PCT, 1)} % supported`, `${fmt(r.SHARE_OF_SUPPORT_PCT, 1)} % of all support`] })),
        { ref: cov, suffix: ' %' }) : message(quint.error)));
    charts.push(card('Poverty forecast 2027', 'Rate 2024 (grey) to forecast 2027 (blue; red = alert). Slowest improvers first.',
      fc.ok ? dumbbell(fc.rows.slice().sort((a, b) => (a.FALL_PER_YEAR ?? 0) - (b.FALL_PER_YEAR ?? 0)).slice(0, 8)
        .map(r => ({ label: r.DISTRICT, from: r.RATE_2024, to: r.FORECAST_2027, alert: r.ALERT }))) : message(fc.error)));
    charts.push(card('Latest alerts', 'Written by database triggers (budget use, forecast)',
      al.ok ? (al.rows.length ? el('ul', { className: 'alerts' }, al.rows.slice(0, 6).map(r =>
        (() => { const li = el('li', { className: r.SEVERITY === 'CRITICAL' ? 'crit' : 'warn' },
          [el('span', { className: 'sev', textContent: r.SEVERITY }), el('span', { textContent: (r.DISTRICT ? r.DISTRICT + ': ' : '') + r.MESSAGE }),
           el('span', { className: 'when', textContent: r.CREATED })]);
          const help = alertHelp(r.TYPE, r.SEVERITY); if (help) tip(li, help); return li; })()))
        : message('No alerts.', 'note')) : message(al.error)));
    grid.replaceChildren(...charts);
    markLive();
  },

  need(page) {
    const box = el('div');
    page.append(el('h2', { textContent: 'Which districts have the greatest need?' }), box);
    show(box, 'District Need Index', 'district_need');
  },

  support(page) {
    const a = el('div'), b = el('div');
    page.append(el('h2', { textContent: 'Does support reach the poorest?' }), a, b);
    show(a, 'Support by consumption quintile', 'support_by_quintile');
    show(b, 'Support compared with need, per district', 'support_vs_need');
  },

  forecast(page) {
    const a = el('div'), b = el('div'), c = el('div');
    page.append(el('h2', { textContent: 'Poverty forecast (direction, not an exact number)' }), a, b, c);
    show(a, 'District forecast 2027', 'district_forecast');
    show(b, 'Alerts', 'alerts');
    show(c, 'Backtest: accuracy of the two methods', 'forecast_accuracy');
  },

  scenarios(page) {
    const list = el('div'), detail = el('div'), status = el('div');
    const act = async (name, args, done) => {
      const r = await window.uhis.act(name, args);
      status.replaceChildren(r.ok ? message(done, 'ok') : message(r.error));
      show(list, 'Scenarios', 'scenarios');
    };
    const actions = el('div', { className: 'form' }, [
      input('sid', 'Scenario id'),
      el('button', { textContent: 'Show allocation', onclick: () => show(detail, 'Allocation of scenario ' + val('sid'), 'scenario_allocation', [num('sid')]) }),
      el('button', { textContent: 'Allocate', onclick: () => act('allocate', [num('sid')], 'Allocated.') }),
      el('button', { textContent: 'Submit', onclick: () => act('submit', [num('sid')], 'Submitted for approval.') }),
      el('button', { textContent: 'Approve', className: 'primary', onclick: () => act('approve', [num('sid')], 'Approved and locked.') }),
      input('reason', 'Reason (to reject)'),
      el('button', { textContent: 'Reject', onclick: () => act('reject', [num('sid'), val('reason')], 'Rejected.') }),
      el('button', { textContent: 'New version', title: 'A DRAFT copy of a submitted, approved or rejected scenario', onclick: async () => {
        const r = await window.uhis.newVersion(num('sid'));
        status.replaceChildren(r.ok ? message('Version created: scenario ' + r.id + ' (DRAFT). Change it, then Allocate.', 'ok') : message(r.error));
        if (r.ok) { $('sid').value = r.id; show(list, 'Scenarios', 'scenarios'); }
      } })
    ]);
    const create = el('div', { className: 'form' }, [
      input('c-name', 'Name'), input('c-budget', 'Budget (RWF)', '', 'number'),
      input('c-sh', 'Share health', '0.3'), input('c-se', 'Share education', '0.3'), input('c-sw', 'Share water', '0.4'),
      input('c-wp', 'Weight poverty', '0.4'), input('c-wh', 'Weight health', '0.3'), input('c-ww', 'Weight water', '0.3'),
      el('button', { textContent: 'Create (draft)', className: 'primary', onclick: async () => {
        const r = await window.uhis.createScenario({ name: val('c-name'), budget: num('c-budget'),
          sh: num('c-sh'), se: num('c-se'), sw: num('c-sw'), wp: num('c-wp'), wh: num('c-wh'), ww: num('c-ww') });
        status.replaceChildren(r.ok ? message('Scenario ' + r.id + ' created (DRAFT). Next: Allocate.', 'ok') : message(r.error));
        if (r.ok) { $('sid').value = r.id; show(list, 'Scenarios', 'scenarios'); }
      } })
    ]);
    const compare = el('div', { className: 'form' }, [
      input('k1', 'Compare id 1'), input('k2', 'id 2'), input('k3', 'id 3 (optional)'),
      el('button', { textContent: 'Compare', onclick: () => show(detail, 'Comparison', 'compare_scenarios', [num('k1'), num('k2'), num('k3')]) })
    ]);
    const li = (t) => el('li', { textContent: t });
    const step = (t, cls) => el('span', { className: 'flow-step ' + (cls || ''), textContent: t });
    const guide = el('details', { className: 'guide', open: true }, [
      el('summary', { textContent: 'How scenarios work (short guide)' }),
      el('div', { className: 'flow' }, [step('DRAFT'), el('span', { className: 'flow-arrow', textContent: 'allocate, submit' }),
        step('SUBMITTED'), el('span', { className: 'flow-arrow', textContent: 'another analyst' }),
        step('APPROVED', 'ok'), el('span', { className: 'flow-or', textContent: 'or' }), step('REJECTED', 'bad')]),
      el('ol', {}, [
        li('Create: a name, a budget, and two sets of fractions. Service shares: health + education + water = 1 (0.3 = 30 %). Need weights: poverty + health gap + water/sanitation gap = 1.'),
        li('Allocate: the budget is split into the 3 services by the shares, then each service into the 30 districts by their need share: the district\'s part of the country\'s poor people, people far from health care and people without safe water or sanitation, mixed by the weights. 90 amounts that add up to the budget exactly, to the franc.'),
        li('Submit: the scenario is locked (rule R6), nobody can change it now.'),
        li('Approve or reject: by ANOTHER analyst (four-eyes: nobody approves their own). Approving commits the money from the programme budget; more than what is left is refused (R3), and at 90 % used, trigger T4 writes a budget warning.'),
        li('New version: to change a submitted, approved or rejected scenario, make a DRAFT copy (same name, next version). The original stays as it was, for the record.'),
        li('Compare: put 2 or 3 scenario ids side by side to see which districts gain or lose.')
      ]),
      el('p', { className: 'note', textContent: 'Every step is checked in PL/SQL (pkg_scenario) and again by triggers T1, T2, T4, so the same rules hold for SQL typed outside this app. Every step is in the audit log.' })
    ]);
    page.append(el('h2', { textContent: 'Budget scenarios' }), guide, status);
    if (can('scenarioWork')) {
      page.append(el('h3', { textContent: 'Work on a scenario' }), actions, el('h3', { textContent: 'New scenario' }), create);
    } else {                                                           // read-only roles: view allocation only
      page.append(el('h3', { textContent: 'Look at a scenario' }),
        el('div', { className: 'form' }, [actions.children[0], actions.children[1]]));
    }
    page.append(el('h3', { textContent: 'Compare' }), compare, detail, list);
    show(list, 'Scenarios', 'scenarios');
  },

  mutuelle(page) {
    const box = el('div'), totals = el('div');
    const li = (t) => el('li', { textContent: t });
    const guide = el('details', { className: 'guide', open: true }, [
      el('summary', { textContent: 'How this works (short guide)' }),
      el('ol', {}, [
        li('Type the yearly Mutuelle contribution PER PERSON for each consumption quintile: Q1 = poorest 20 %, Q5 = richest 20 %. Empty = the configured value (3,000 RWF).'),
        li('Type the most the government will pay for ONE household per year. Empty = the maximum, 30,000 RWF (rule R4: more is refused).'),
        li('Press Simulate. For every surveyed household UHIS computes: contribution = persons x amount of its quintile; it can pay = 5 % of its capacity to pay (what is left after basic food needs; nothing below the food poverty line).'),
        li('Gap = contribution minus what it can pay. No gap: it joins on its own. Gap within the subsidy: the subsidy brings it in, and the government pays exactly the gap. Gap larger: still priced out.'),
        li('Results are per district, weighted to all households in Rwanda. Move the mouse on a column title for its meaning.')
      ]),
      el('p', { className: 'note', textContent: 'A "what if": nothing is saved except one audit line (MUTUELLE_SIMULATION). '
        + 'The 3,000 RWF, 5 % and 30,000 RWF are assumptions kept in SCENARIO_PARAMETER, so they can be changed without code. '
        + 'Try: Q1 = 0 (free for the poorest) and compare with the default.' })
    ]);
    const q = (id, label) => { const l = input(id, label); l.querySelector('input').placeholder = '3000'; return l; };
    const mx = input('mx', 'Max subsidy / household'); mx.querySelector('input').placeholder = '30000';
    const run = async () => {
      // ONE read: each simulation writes one audit line, so the table and the totals share it
      box.replaceChildren(el('h3', { textContent: 'Mutuelle simulation' }), skeleton()); totals.replaceChildren();
      const r = await window.uhis.read('mutuelle', ['q1', 'q2', 'q3', 'q4', 'q5', 'mx'].map(num));
      box.replaceChildren(el('h3', { textContent: 'Mutuelle simulation, by district' }), r.ok ? table(r) : message(r.error));
      if (!r.ok || !r.rows.length) return;
      const sum = (c) => r.rows.reduce((a, x) => a + (x[c] || 0), 0);
      const hh = sum('HOUSEHOLDS'), pct = (n) => hh ? fmt(100 * n / hh, 1) + ' %' : '-';
      totals.replaceChildren(el('div', { className: 'tiles' }, [
        tile('Priced out', fmt(sum('PRICED_OUT')), pct(sum('PRICED_OUT')) + ' of households'),
        tile('Brought in by the subsidy', fmt(sum('COVERED')), pct(sum('COVERED')) + ' of households'),
        tile('Still priced out', fmt(sum('STILL_PRICED_OUT')), pct(sum('STILL_PRICED_OUT')) + ' of households'),
        tile('Subsidy cost per year', fmt(sum('SUBSIDY_COST_RWF')) + ' RWF', 'revenue ' + fmt(sum('REVENUE_RWF')) + ' RWF')
      ]));
    };
    page.append(el('h2', { textContent: 'Mutuelle: who cannot afford it, and what would a subsidy cost?' }), guide,
      el('div', { className: 'form' }, [
        q('q1', 'Q1 (poorest)'), q('q2', 'Q2'), q('q3', 'Q3'), q('q4', 'Q4'), q('q5', 'Q5 (richest)'), mx,
        el('button', { textContent: 'Simulate', className: 'primary', onclick: run })
      ]), totals, box);
  },

  connections(page) {
    const box = el('div');
    const svc = el('select', { id: 'svc' }, ['BOTH', 'WATER', 'ELECTRICITY'].map(s => el('option', { value: s, textContent: s })));
    page.append(el('h2', { textContent: 'With a fixed budget, which districts do we connect first?' }),
      el('div', { className: 'form' }, [
        input('bud', 'Budget (RWF)', '5000000', 'number'), el('label', { textContent: 'Service' }, svc),
        el('button', { textContent: 'Rank', className: 'primary', onclick: () =>
          show(box, 'Connections funded', 'connections', [num('bud'), svc.value]) })
      ]), box);
  },

  admin(page) {
    const box = el('div');
    page.append(el('h2', { textContent: 'Administration' }),
      message('You see the tools of your role; the database checks every one again.', 'note'),
      el('div', { className: 'form' }, [
        can('audit')   ? el('button', { textContent: 'Audit log', onclick: () => show(box, 'Audit log (last 30)', 'audit_log', [30]) }) : null,
        can('imports') ? el('button', { textContent: 'Import runs', onclick: () => show(box, 'Import load report', 'load_report') }) : null,
        can('aiLog')   ? el('button', { textContent: 'AI questions (all users)', onclick: () => show(box, 'Ask UHIS log (last 20)', 'ai_questions', [20]) }) : null
      ]), box);
    if (can('pipelineStatus')) page.append(dataRefresh());
  }
};

// ------------------------------------------------------------------ users (ADMIN manages, AUDITOR looks)
// Every action is a PKG_SECURITY procedure behind PKG_UHIS_API: the database checks ADMIN, the
// password strength, the district of an officer, and refuses changes to your own account.
const DISTRICTS = [[11,'Nyarugenge'],[12,'Gasabo'],[13,'Kicukiro'],[21,'Nyanza'],[22,'Gisagara'],[23,'Nyaruguru'],
  [24,'Huye'],[25,'Nyamagabe'],[26,'Ruhango'],[27,'Muhanga'],[28,'Kamonyi'],[31,'Karongi'],[32,'Rutsiro'],[33,'Rubavu'],
  [34,'Nyabihu'],[35,'Ngororero'],[36,'Rusizi'],[37,'Nyamasheke'],[41,'Rulindo'],[42,'Gakenke'],[43,'Musanze'],
  [44,'Burera'],[45,'Gicumbi'],[51,'Rwamagana'],[52,'Nyagatare'],[53,'Gatsibo'],[54,'Kayonza'],[55,'Kirehe'],
  [56,'Ngoma'],[57,'Bugesera']].sort((a, b) => a[1].localeCompare(b[1]));   // NISR codes, as in 07_seed/01_location.sql
const ROLE_HELP = {
  ANALYST: 'creates and approves scenarios, runs assessment and forecast',
  BUDGET_OFFICER: 'reads scenarios, runs Mutuelle and connection simulations',
  DISTRICT_OFFICER: 'sees only the figures of one district',
  AUDITOR: 'reads everything, changes nothing (audit, users, AI log)',
  ADMIN: 'manages users, imports and refreshes data'
};

// A strong random password (crypto, not Math.random): letters and digits, as PKG_SECURITY demands.
function randomPassword() {
  const abc = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789';
  const bytes = crypto.getRandomValues(new Uint8Array(12));
  let p = Array.from(bytes, b => abc[b % abc.length]).join('');
  return p.slice(0, 10) + 'a' + (2 + bytes[0] % 8);            // always a letter and a digit
}

pages.users = function (page) {
  const list = el('div'), note = el('div');
  const say = (r, done) => { note.replaceChildren(r.ok ? message(done, 'ok') : message(r.error)); if (r.ok) load(); };
  const act = async (name, args, done) => say(await window.uhis.act(name, args), done);

  async function load() {
    list.replaceChildren(skeleton());
    const r = await window.uhis.read('users');
    if (!r.ok) { list.replaceChildren(message(r.error)); return; }
    const me = $('who-name').textContent;
    const head = el('tr', {}, ['username', 'full name', 'role', 'district', 'status', 'created', can('manageUsers') ? 'actions' : null]
      .filter(Boolean).map(t => el('th', { textContent: t })));
    const rows = r.rows.map(u => {
      const tools = el('td', { className: 'row-tools' });
      if (can('manageUsers') && u.USERNAME === 'uhis_scheduler') {
        const active = u.STATUS === 'ACTIVE';
        tools.append(
          el('button', { className: 'small', textContent: active ? 'Deactivate (stops automation)' : 'Activate',
            onclick: () => act('set_status', [u.USERNAME, active ? 'INACTIVE' : 'ACTIVE'],
                               active ? 'Service account INACTIVE: the automatic load and Run now are switched off.' : 'Service account ACTIVE again.') }),
          el('span', { className: 'note', textContent: 'service account: no password, cannot be deleted' }));
      } else if (can('manageUsers') && u.USERNAME !== me) {
        const active = u.STATUS === 'ACTIVE';
        const del = el('button', { className: 'small danger', textContent: 'Delete' });
        let armed = null;
        del.onclick = () => {                                     // two clicks instead of confirm()
          if (!armed) { del.textContent = 'Sure?'; armed = setTimeout(() => { armed = null; del.textContent = 'Delete'; }, 3000); return; }
          clearTimeout(armed);
          act('delete_user', [u.USERNAME], `${u.USERNAME} deleted.`);
        };
        tools.append(
          el('button', { className: 'small', textContent: active ? 'Deactivate' : 'Activate',
            onclick: () => act('set_status', [u.USERNAME, active ? 'INACTIVE' : 'ACTIVE'],
                               `${u.USERNAME} is now ${active ? 'INACTIVE: cannot log in, sessions refused at once' : 'ACTIVE'}.`) }),
          el('button', { className: 'small', textContent: 'Reset password', onclick: async () => {
            const pw = randomPassword();
            const r2 = await window.uhis.act('reset_password', [u.USERNAME, pw]);
            if (!r2.ok) { say(r2); return; }
            note.replaceChildren(passwordNotice(u.USERNAME, pw, 'New password for'));
          } }),
          del);
      } else if (u.USERNAME === me) {
        tools.append(el('span', { className: 'note', textContent: 'you (use the person menu)' }));
      }
      return el('tr', { className: u.STATUS === 'ACTIVE' ? '' : 'inactive' }, [
        el('td', { textContent: u.USERNAME }), el('td', { textContent: u.FULL_NAME }),
        (() => { const td = el('td', {}, [el('span', { className: 'role-tag', textContent: u.ROLE })]); if (ROLE_HELP[u.ROLE]) tip(td, [u.ROLE, ROLE_HELP[u.ROLE]]); return td; })(),
        el('td', { textContent: u.DISTRICT || '' }),
        el('td', {}, [el('span', { className: 'status-tag ' + (u.STATUS === 'ACTIVE' ? 'on' : 'off'), textContent: u.STATUS })]),
        el('td', { textContent: u.CREATED }),
        can('manageUsers') ? tools : null
      ]);
    });
    list.replaceChildren(el('table', {}, [el('thead', {}, [head]), el('tbody', {}, rows)]));
  }

  // shown ONCE after create / reset: the admin gives it to the user, who changes it at first login
  function passwordNotice(user, pw, what) {
    const code = el('code', { className: 'pw-show', textContent: pw });
    return el('div', { className: 'msg-ok pw-notice' }, [
      el('div', { textContent: `${what} ${user}:` }), code,
      el('button', { className: 'small', textContent: 'Copy', onclick: () => { navigator.clipboard.writeText(pw); } }),
      el('div', { className: 'note', textContent: 'Shown once, never stored in clear (the database keeps only a salted hash). Give it to the user privately; they change it in the person menu.' })
    ]);
  }

  const parts = [el('h2', { textContent: 'Users' })];
  if (can('manageUsers')) {
    const role = el('select', { id: 'u-role' }, Object.keys(ROLE_HELP).map(r => el('option', { value: r, textContent: r })));
    const dist = el('select', { id: 'u-dist', disabled: true }, [el('option', { value: '', textContent: '(not needed)' })]
      .concat(DISTRICTS.map(([c, n]) => el('option', { value: c, textContent: `${n} (${c})` }))));
    const roleNote = el('p', { className: 'note', textContent: ROLE_HELP.ANALYST });
    role.onchange = () => {
      const officer = role.value === 'DISTRICT_OFFICER';
      dist.disabled = !officer;
      dist.value = officer ? String(DISTRICTS[0][0]) : '';
      roleNote.textContent = ROLE_HELP[role.value];
    };
    const pw = input('u-pw', 'Password', '', 'password');
    const form = el('div', { className: 'form' }, [
      input('u-name', 'Username'), input('u-full', 'Full name'),
      el('label', { textContent: 'Role' }, role), el('label', { textContent: 'District' }, dist), pw,
      el('button', { textContent: 'Generate', type: 'button', onclick: () => { $('u-pw').value = randomPassword(); $('u-pw').type = 'text'; } }),
      el('button', { className: 'primary', textContent: 'Create user', onclick: async () => {
        const user = val('u-name'), pass = $('u-pw').value;
        const r = await window.uhis.act('create_user', [user, pass, val('u-full'), role.value, dist.value === '' ? null : Number(dist.value)]);
        if (!r.ok) { say(r); return; }
        note.replaceChildren(passwordNotice(user.toLowerCase(), pass, 'Created. Password for'));
        ['u-name', 'u-full', 'u-pw'].forEach(id => { $(id).value = ''; });
        load();
      } })
    ]);
    addEye(pw.querySelector('input'));
    parts.push(el('div', { className: 'card-box' }, [el('h3', { textContent: 'Add a user' }), form, roleNote,
      el('p', { className: 'note', textContent: 'Rules checked in the database: unique username, password of 8+ characters with letters and digits, a district officer needs a district. Every change is in the audit log.' })]));
  } else {
    parts.push(message('You can see the users; only an ADMIN can change them.', 'note'));
  }
  parts.push(note, el('h3', { textContent: 'All users' }), list);
  page.append(...parts);
  load();
};

// ------------------------------------------------------------------ data refresh (phase 9)
// Run the whole chain now (import -> assessment -> forecast) in the BACKGROUND, or switch the
// automatic load on/off. The work runs in Oracle (scheduler jobs, pkg_pipeline), not here:
// the app only asks, so it can be closed while a refresh runs. Status re-read every 15 s.
function dataRefresh() {
  const status = el('div'), note = el('div');
  const load = async () => {                         // quiet: no loading placeholder every 15 s
    const r = await window.uhis.read('pipeline_status');
    status.replaceChildren(el('h3', { textContent: 'Status' }), r.ok ? table(r) : message(r.error));
  };
  const act = async (name, args, done) => {
    const r = await window.uhis.act(name, args);
    note.replaceChildren(r.ok ? message(done, 'ok') : message(r.error));
    load();
  };
  // two clicks instead of a confirm() box: a refresh empties the data for a few minutes
  const runBtn = el('button', { className: 'primary', textContent: 'Run full refresh now' });
  let armed = null;
  runBtn.onclick = () => {
    if (!armed) {
      runBtn.textContent = 'Click again to confirm';
      armed = setTimeout(() => { armed = null; runBtn.textContent = 'Run full refresh now'; }, 4000);
      return;
    }
    clearTimeout(armed); armed = null; runBtn.textContent = 'Run full refresh now';
    act('pipeline_run_now', [], 'Started in the background: import, assessment, forecast. Watch the status below.');
  };
  const minutes = input('auto-min', 'Check every (minutes)', '10', 'number');
  const li = (t) => el('li', { textContent: t });
  const box = el('div', { className: 'card-box refresh' }, [
    el('h3', { textContent: 'Data refresh' }),
    el('details', { className: 'guide' }, [
      el('summary', { textContent: 'What these buttons do' }),
      el('ol', {}, [
        li('Run full refresh now: the database empties the loaded survey tables, imports the 7 EICV7 files again (every row checked), assesses every household and forecasts 2027. It runs in the background as a scheduler job; pages may be empty for a few minutes.'),
        li('Automatic load ON: every N minutes the database checks the HOUSEHOLD table. Empty and the files are in the data folder: it runs the same refresh by itself. Data already there: it does nothing.'),
        li('A failed automatic load switches itself off (no endless retries) and writes PIPELINE_FAILED to the audit log.'),
        li('The jobs run as the service account uhis_scheduler, which nobody can log in as. Everything is in the audit log.')
      ])
    ]),
    can('pipeline') ? el('div', { className: 'form' }, [
      runBtn, minutes,
      el('button', { textContent: 'Automatic load ON', onclick: () => act('auto_load_on', [num('auto-min')], 'Automatic load is ON.') }),
      el('button', { textContent: 'Automatic load OFF', onclick: () => act('auto_load_off', [], 'Automatic load is OFF.') })
    ]) : message('Only an ADMIN can start a refresh; you see its status.', 'note'),
    note, status
  ]);
  load();
  clearInterval(refreshTimer);
  refreshTimer = setInterval(() => { if (document.body.contains(status)) load(); }, 15000);
  return box;
}

// Page banners: title + question on a photo, or on plain blue when there is no photo.
// Photos are LOCAL ONLY (desktop/assets/photos/<page>.jpg, git-ignored: unknown licence).
// A missing file simply leaves the blue banner, so a photo can be dropped in later.
const BANNERS = {
  home:        ['Overview', 'URUGO Household Intelligence System · live data'],
  need:        ['District need', 'Which districts have the greatest need?'],
  support:     ['Support vs need', 'Does support reach the poorest?'],
  forecast:    ['Forecast and alerts', 'Poverty in 2027: the direction, not an exact number'],
  scenarios:   ['Budget scenarios', 'Plan, compare and approve how the budget is shared'],
  mutuelle:    ['Mutuelle de Santé', 'Who cannot afford it, and what would a subsidy cost?'],
  connections: ['Water and electricity', 'With a fixed budget, which districts do we connect first?'],
  users:       ['Users', 'Who may use UHIS, with which role'],
  admin:       ['Administration', 'Audit log, data imports and data refresh']
};
const PHOTO_FOCUS = { home: 'center 72%', scenarios: 'center 30%', mutuelle: 'right 25%', connections: 'center 45%' };
function banner(name) {
  const [title, sub] = BANNERS[name] || [name, ''];
  const b = el('div', { className: 'banner' }, [el('h1', { textContent: title }), el('p', { textContent: sub })]);
  const url = `../assets/photos/${name}.jpg`;
  const img = new Image();
  img.onload = () => {                 // only when the photo exists: blue fade on the left keeps the text readable
    b.style.backgroundImage = `linear-gradient(90deg, rgba(11,61,145,.95) 0%, rgba(16,92,175,.80) 40%, rgba(16,92,175,.10) 100%), url("${url}")`;
    b.style.backgroundPosition = PHOTO_FOCUS[name] || 'center 40%';   // keep the people in view
    b.classList.add('photo');
  };
  img.src = url;                       // onerror: nothing to do, the banner stays blue
  return b;
}

let pageBody = null;                   // the part of the page under the banner (Home refresh replaces only this)
function open(name) {
  clearInterval(refreshTimer);
  document.querySelectorAll('#nav button').forEach(b => b.classList.toggle('active', b.dataset.page === name));
  const page = $('page');
  pageBody = el('div', { className: 'page-body' });
  page.replaceChildren(banner(name), pageBody);
  page.classList.remove('enter'); void page.offsetWidth; page.classList.add('enter');   // fade-in
  pages[name](pageBody);
  if (name === 'home') refreshTimer = setInterval(refreshHome, REFRESH_MS);
}

// Every minute on Home: read the database again and replace the dashboard in place.
async function refreshHome() {
  const fresh = el('div');
  await pages.home(fresh, true);
  if (document.querySelector('#nav button.active')?.dataset.page === 'home') {
    pageBody.replaceChildren(...fresh.childNodes);
  }
}

function setBadge(n) {
  $('badge-alerts').textContent = n;
  $('badge-alerts').classList.toggle('hidden', !n);
}

// ------------------------------------------------------------------ sidebar icons
const ICONS = {
  home: 'M3 11l9-7 9 7v9h-6v-6H9v6H3z', map: 'M3 6l6-2 6 2 6-2v14l-6 2-6-2-6 2z M9 4v14 M15 6v14',
  hand: 'M4 13h4l3 3h6a2 2 0 0 0 0-4h-4 M4 20h12l5-5', trend: 'M3 17l6-6 4 4 8-8 M15 7h6v6',
  layers: 'M12 3l9 5-9 5-9-5z M3 13l9 5 9-5', shield: 'M12 3l8 3v6c0 5-4 8-8 9-4-1-8-4-8-9V6z',
  drop: 'M12 3c4 5 6 8 6 11a6 6 0 0 1-12 0c0-3 2-6 6-11z', cog: 'M12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6z M12 2v3 M12 19v3 M4.9 4.9l2.1 2.1 M17 17l2.1 2.1 M2 12h3 M19 12h3 M4.9 19.1L7 17 M17 7l2.1-2.1', users: 'M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8z M2 21c0-4 3-6 7-6s7 2 7 6 M17 11a3 3 0 1 0 0-6 M22 21c0-3-2-5-5-5'
};
document.querySelectorAll('#nav button').forEach(b => {
  b.prepend(svg('svg', { viewBox: '0 0 24 24', class: 'nav-icon' }, [svg('path', { d: ICONS[b.dataset.icon] })]));
  b.addEventListener('click', () => open(b.dataset.page));
});

// ------------------------------------------------------------------ floating Ask UHIS
let historyLoaded = false, thinking = 0;

// Where an answer came from, read from AI_QUERY_LOG (area + prompt version): shows which
// live data the model was given, or that PL/SQL answered alone (HELP, no model).
const AREA_NAMES = {
  DISTRICT_NEED: 'district need', SUPPORT: 'support by district and quintile', FORECAST: 'poverty forecast 2027',
  INFRASTRUCTURE: 'water and electricity', SCENARIOS: 'budget scenarios', ALERTS: 'alerts', DATA_QUALITY: 'data import'
};
function sourceText(row) {
  if (row.AREA === 'HELP') return 'Answered by PL/SQL, no model (date from the database)';
  if (row.REFUSED === 'Y' || !AREA_NAMES[row.AREA]) return row.PROMPT ? 'No matching data · ' + row.PROMPT : 'No matching data';
  return 'Source: ' + AREA_NAMES[row.AREA] + (row.PROMPT ? ' · prompt ' + row.PROMPT : '');
}

function bubble(who, text, when, refused, source) {
  return el('div', { className: 'msg ' + who + (refused ? ' refused' : '') },
    [el('div', { className: 'msg-text', textContent: text }),
     source ? el('div', { className: 'msg-src', textContent: source }) : null,
     when ? el('div', { className: 'msg-when', textContent: when }) : null]);
}
function scrollChat() { const l = $('chat-log'); l.scrollTop = l.scrollHeight; }

async function loadHistory() {
  historyLoaded = true;
  const log = $('chat-log');
  log.replaceChildren(el('p', { className: 'note center', textContent: 'Loading your recent questions...' }));
  const r = await window.uhis.read('my_questions', [10]);
  log.replaceChildren();
  if (!r.ok) { log.append(message('History unavailable: ' + r.error, 'note center')); return; }
  if (!r.rows.length) log.append(el('p', { className: 'note center', textContent: 'No questions yet. Ask the first one.' }));
  else log.append(el('p', { className: 'note center', textContent: 'Your last ' + r.rows.length + ' questions (from the AI log)' }));
  for (const row of r.rows.slice().reverse()) {                    // oldest first, like a chat
    log.append(bubble('me', row.QUESTION, row.ASKED), bubble('ai', row.ANSWER || '', '', row.REFUSED === 'Y', sourceText(row)));
  }
  scrollChat();
}

function toggleChat(force) {
  const open = force ?? $('chat').classList.contains('hidden');
  $('chat').classList.toggle('hidden', !open);
  if (open) { $('fab-badge').classList.add('hidden'); if (!historyLoaded) loadHistory(); $('chat-input').focus(); }
}
$('chat-fab').addEventListener('click', () => toggleChat());
$('chat-close').addEventListener('click', () => toggleChat(false));

// Suggested questions: one click asks it (no typing during a demo). Each one hits a different area.
const CHIPS = ['Which districts have the greatest need?', 'Is support reaching the districts with the greatest need?',
               'Which districts are improving too slowly?', 'Who are you and what can I ask?'];
$('chat-chips').append(...CHIPS.map(q => el('button', { type: 'button', className: 'chip', textContent: q,
  onclick: () => { $('chat-input').value = q; $('chat-form').requestSubmit(); } })));

$('chat-form').addEventListener('submit', async (e) => {
  e.preventDefault();
  const q = $('chat-input').value.trim();
  if (!q) return;
  $('chat-input').value = '';
  const log = $('chat-log');
  log.append(bubble('me', q, new Date().toLocaleTimeString('en-GB').slice(0, 5)));
  const wait = el('div', { className: 'msg ai typing' }, [el('span'), el('span'), el('span')]);
  log.append(wait); scrollChat();
  thinking++; $('chat-fab').classList.add('busy');
  const r = await window.uhis.ask(q);                              // separate DB session: pages stay fast
  thinking--; if (!thinking) $('chat-fab').classList.remove('busy');
  let src = '';
  if (r.ok) {                                                      // the log row just written says where it came from
    const last = await window.uhis.read('my_questions', [1]);
    if (last.ok && last.rows.length && last.rows[0].QUESTION === q) src = sourceText(last.rows[0]);
  }
  wait.replaceWith(r.ok ? bubble('ai', r.answer, new Date().toLocaleTimeString('en-GB').slice(0, 5), /no data to answer|cannot see/i.test(r.answer), src)
                        : bubble('ai', r.error, '', true));
  scrollChat();
  if ($('chat').classList.contains('hidden')) { $('fab-badge').textContent = '1'; $('fab-badge').classList.remove('hidden'); }
});
$('chat-input').addEventListener('keydown', (e) => {            // Enter sends, Shift+Enter = new line
  if (e.key === 'Enter' && !e.shiftKey) { e.preventDefault(); $('chat-form').requestSubmit(); }
});

// ------------------------------------------------------------------ show / hide password
// An eye button inside each password box: shows what you typed, then hides it again.
// It only changes the input type on this screen; the password is never kept (cleared at login).
const EYE_OPEN = 'M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12z M12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6z';
const EYE_SHUT = 'M3 3l18 18 M10.6 5.1A10.6 10.6 0 0 1 12 5c6.4 0 10 7 10 7a17 17 0 0 1-3.2 4.1 M6.6 6.6A17 17 0 0 0 2 12s3.6 7 10 7a9.9 9.9 0 0 0 5.4-1.6 M9.9 9.9a3 3 0 0 0 4.2 4.2';
function addEye(inputEl) {
  const path = svg('path', { d: EYE_OPEN });
  const btn = el('button', { type: 'button', className: 'eye', title: 'Show password' },
                 [svg('svg', { viewBox: '0 0 24 24' }, [path])]);
  btn.addEventListener('click', () => {
    const show = inputEl.type === 'password';
    inputEl.type = show ? 'text' : 'password';
    path.setAttribute('d', show ? EYE_SHUT : EYE_OPEN);
    btn.title = show ? 'Hide password' : 'Show password';
    inputEl.focus();
  });
  const wrap = el('div', { className: 'pw-wrap' });
  inputEl.replaceWith(wrap);
  wrap.append(inputEl, btn);
}
['password', 'db-password'].forEach(id => addEye($(id)));
const hidePasswords = () => ['password', 'db-password'].forEach(id => { $(id).type = 'password'; });

// ------------------------------------------------------------------ login / logout
$('login-form').addEventListener('submit', async (e) => {
  e.preventDefault();
  $('login-btn').disabled = true;
  $('login-error').textContent = '';
  $('login-btn').textContent = 'Signing in...';
  const r = await window.uhis.login($('db-password').value, $('username').value.trim(), $('password').value);
  $('login-btn').textContent = 'Log in';
  $('db-password').value = '';                     // do not keep passwords on the page
  hidePasswords();                                 // back to dots for the next login
  $('password').value = '';
  $('login-btn').disabled = false;
  if (!r.ok) { $('login-error').textContent = r.error; return; }
  $('who').textContent = r.user;
  $('who-name').textContent = r.user;
  $('who-role').textContent = 'Role: ' + r.role;
  ROLE = r.role;
  applyRole();
  $('login-screen').classList.add('hidden');
  $('app-screen').classList.remove('hidden');
  historyLoaded = false;
  $('chat-log').replaceChildren();
  open('home');
});

// sidebar: hide / show, remembered on this PC
const setNav = (hidden) => { document.querySelector('.app').classList.toggle('nav-hidden', hidden); localStorage.setItem('navHidden', hidden ? '1' : ''); };
setNav(localStorage.getItem('navHidden') === '1');
$('menu-btn').addEventListener('click', () => setNav(!document.querySelector('.app').classList.contains('nav-hidden')));

// person menu: account and Log out; closes on a click elsewhere or Escape
$('user-btn').addEventListener('click', (e) => { e.stopPropagation(); $('user-pop').classList.toggle('hidden'); });
document.addEventListener('click', (e) => { if (!e.target.closest('.user-menu')) $('user-pop').classList.add('hidden'); });
document.addEventListener('keydown', (e) => { if (e.key === 'Escape') $('user-pop').classList.add('hidden'); });

// change my own password (any role): old password needed, checked in PKG_SECURITY
$('pw-btn').addEventListener('click', () => { $('pw-form').classList.toggle('hidden'); $('pw-msg').textContent = ''; $('pw-old').focus(); });
$('pw-form').addEventListener('submit', async (e) => {
  e.preventDefault();
  const msg = $('pw-msg');
  if ($('pw-new').value !== $('pw-new2').value) { msg.textContent = 'The two new passwords are not the same.'; return; }
  const r = await window.uhis.act('change_password', [$('pw-old').value, $('pw-new').value]);
  ['pw-old', 'pw-new', 'pw-new2'].forEach(id => { $(id).value = ''; });
  msg.textContent = r.ok ? 'Password changed.' : r.error;
  msg.className = r.ok ? 'note ok-text' : 'note err-text';
});

$('logout-btn').addEventListener('click', async () => {
  $('user-pop').classList.add('hidden');
  $('pw-form').classList.add('hidden');
  clearInterval(refreshTimer);
  toggleChat(false);
  await window.uhis.logout();
  $('app-screen').classList.add('hidden');
  $('login-screen').classList.remove('hidden');
});
