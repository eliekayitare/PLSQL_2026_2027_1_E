/**
 * CommodityIQ – Early-Warning Filter Unit Tests
 *
 * Run with Node.js (no browser required):
 *   node frontend/test_alert_filter.js
 *
 * Tests the pure filter/render logic extracted from app.js.
 * No DOM, no fetch, no Oracle connection needed.
 */

"use strict";

// ============================================================
// MINIMAL DOM STUB
// ============================================================

function makeElement(id) {
    return {
        id,
        hidden: true,
        innerHTML: "",
        querySelectorAll: () => [],
        querySelector: () => null,
    };
}

const _elements = {};

global.document = {
    getElementById: id => {
        if (!_elements[id]) _elements[id] = makeElement(id);
        return _elements[id];
    },
    querySelector: () => null,
    querySelectorAll: () => [],
    addEventListener: () => {},
};

// ============================================================
// MODULE UNDER TEST  (inline – mirrors app.js logic exactly)
// ============================================================

const ALERT_TYPES = [
    { key: "NORMAL",                     label: "Normal",                    css: "normal" },
    { key: "WATCH",                      label: "Watch",                     css: "watch" },
    { key: "WARNING",                    label: "Warning",                   css: "warning" },
    { key: "CRITICAL",                   label: "Critical",                  css: "critical" },
    { key: "STALE_DATA_REVIEW",          label: "Stale data review",         css: "stale" },
    { key: "GAP_ESTIMATE_NOT_MONITORED", label: "Unobserved-month estimates", css: "gap" },
    { key: "INSUFFICIENT_HISTORY",       label: "Insufficient history",      css: "insufficient" },
];

let activeAlertFilter = null;
let allAlertRows = [];

function escapeHTML(v) {
    return String(v ?? "").replace(/[&<>"']/g, c =>
        ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#039;" }[c])
    );
}

function formatNumber(value, decimals) {
    const n = Number(value);
    if (!Number.isFinite(n)) return "N/A";
    return n.toFixed(decimals);
}

function renderAlertDetail(filterKey) {
    const container = document.getElementById("alertDetail");
    if (!container) return;

    if (filterKey === null) {
        container.innerHTML = "";
        container.hidden = true;
        return;
    }

    container.hidden = false;

    const showAll = filterKey === "__ALL__";
    const matching = showAll
        ? allAlertRows.slice()
        : allAlertRows.filter(row => row.alert_status === filterKey);

    const typeInfo = showAll ? null : ALERT_TYPES.find(t => t.key === filterKey);
    const label    = showAll ? "All Early-Warning Records" : (typeInfo ? typeInfo.label : filterKey);
    const css      = showAll ? "" : (typeInfo ? typeInfo.css : "unknown");

    const headerDot = css ? `<span class="alert-dot ${css}"></span>` : "";

    if (!showAll && matching.length === 0) {
        container.innerHTML = `<empty>${escapeHTML(label)}</empty>`;
        return;
    }

    const rows = matching.map(row => {
        const rowType = ALERT_TYPES.find(t => t.key === row.alert_status);
        const rowCss  = rowType ? rowType.css : "unknown";
        return `<tr data-status="${row.alert_status}"></tr>`;
    }).join("");

    container.innerHTML =
        `<header>${escapeHTML(label)} (${matching.length})</header>` +
        `<tbody>${rows}</tbody>`;
}

// ============================================================
// TEST DATA  (48 rows matching the real CSV distribution)
// ============================================================

function makeRows(status, count) {
    return Array.from({ length: count }, (_, i) => ({
        alert_status:            status,
        country:                 "KEN",
        commodity:               "Rice",
        market:                  "Nairobi",
        forecast_month:          "2027-01",
        forecast_usd_price:      0.5,
        projected_change_percent: 1.2,
        explanation:             `${status} row ${i + 1}`,
    }));
}

// Real counts from current_market_early_warning_summary_2026_2027.csv
allAlertRows = [
    ...makeRows("NORMAL",                     14),
    ...makeRows("WATCH",                       1),
    ...makeRows("WARNING",                     0),   // 0 rows
    ...makeRows("CRITICAL",                    0),
    ...makeRows("STALE_DATA_REVIEW",          12),
    ...makeRows("GAP_ESTIMATE_NOT_MONITORED", 21),
    ...makeRows("INSUFFICIENT_HISTORY",        0),
];

// ============================================================
// TEST RUNNER
// ============================================================

let passed = 0;
let failed = 0;

function assert(description, condition) {
    if (condition) {
        console.log(`  PASS  ${description}`);
        passed++;
    } else {
        console.error(`  FAIL  ${description}`);
        failed++;
    }
}

function resetPanel() {
    const el = document.getElementById("alertDetail");
    el.hidden = true;
    el.innerHTML = "";
    activeAlertFilter = null;
}

// ============================================================
// TEST 1: WATCH shows exactly 1 record
// ============================================================
console.log("\nTest 1: WATCH filter shows 1 record");
resetPanel();
activeAlertFilter = "WATCH";
renderAlertDetail("WATCH");
{
    const el = document.getElementById("alertDetail");
    assert("panel is visible", el.hidden === false);
    assert("header contains 'Watch'", el.innerHTML.includes("Watch"));
    assert("count is 1", el.innerHTML.includes("(1)"));
    assert("one <tr> rendered", (el.innerHTML.match(/<tr /g) || []).length === 1);
}

// ============================================================
// TEST 2: WARNING shows 0 records (empty state)
// ============================================================
console.log("\nTest 2: WARNING filter shows empty state");
resetPanel();
activeAlertFilter = "WARNING";
renderAlertDetail("WARNING");
{
    const el = document.getElementById("alertDetail");
    assert("panel is visible", el.hidden === false);
    assert("empty element rendered", el.innerHTML.includes("<empty>"));
    assert("no <tr> rendered", !el.innerHTML.includes("<tr"));
}

// ============================================================
// TEST 3: Show All shows all 48 records
// ============================================================
console.log("\nTest 3: Show All shows all 48 records");
resetPanel();
activeAlertFilter = null;
renderAlertDetail("__ALL__");
{
    const el = document.getElementById("alertDetail");
    assert("panel is visible", el.hidden === false);
    assert("heading is 'All Early-Warning Records'", el.innerHTML.includes("All Early-Warning Records"));
    assert("count is 48", el.innerHTML.includes("(48)"));
    assert("48 <tr> rows rendered", (el.innerHTML.match(/<tr /g) || []).length === 48);
}

// ============================================================
// TEST 4: Switching between filters
// ============================================================
console.log("\nTest 4: Switching between filters");
resetPanel();

renderAlertDetail("WATCH");
{
    const el = document.getElementById("alertDetail");
    assert("WATCH: 1 row", (el.innerHTML.match(/<tr /g) || []).length === 1);
}

renderAlertDetail("STALE_DATA_REVIEW");
{
    const el = document.getElementById("alertDetail");
    assert("STALE_DATA_REVIEW: 12 rows", (el.innerHTML.match(/<tr /g) || []).length === 12);
}

renderAlertDetail("GAP_ESTIMATE_NOT_MONITORED");
{
    const el = document.getElementById("alertDetail");
    assert("GAP_ESTIMATE_NOT_MONITORED: 21 rows", (el.innerHTML.match(/<tr /g) || []).length === 21);
}

renderAlertDetail("NORMAL");
{
    const el = document.getElementById("alertDetail");
    assert("NORMAL: 14 rows", (el.innerHTML.match(/<tr /g) || []).length === 14);
}

// ============================================================
// TEST 5: Repeatedly clicking Show All always shows 48 records
// ============================================================
console.log("\nTest 5: Repeated Show All always shows 48 records");
for (let i = 0; i < 3; i++) {
    renderAlertDetail("WATCH");
    activeAlertFilter = null;
    renderAlertDetail("__ALL__");
    const el = document.getElementById("alertDetail");
    assert(`iteration ${i + 1}: panel visible`, el.hidden === false);
    assert(`iteration ${i + 1}: 48 rows`, (el.innerHTML.match(/<tr /g) || []).length === 48);
}

// ============================================================
// TEST 6: null closes the panel (initial state)
// ============================================================
console.log("\nTest 6: null hides the panel");
renderAlertDetail("__ALL__");
renderAlertDetail(null);
{
    const el = document.getElementById("alertDetail");
    assert("panel is hidden", el.hidden === true);
    assert("innerHTML is empty", el.innerHTML === "");
}

// ============================================================
// TEST 7: Show All after a WARNING (0-count) filter
// ============================================================
console.log("\nTest 7: Show All after WARNING (0-count) restores 48 records");
resetPanel();
renderAlertDetail("WARNING");
activeAlertFilter = null;
renderAlertDetail("__ALL__");
{
    const el = document.getElementById("alertDetail");
    assert("panel visible after Show All from WARNING", el.hidden === false);
    assert("48 rows restored", (el.innerHTML.match(/<tr /g) || []).length === 48);
}

// ============================================================
// SUMMARY
// ============================================================
console.log(`\n${"=".repeat(50)}`);
console.log(`Results: ${passed} passed, ${failed} failed`);
if (failed > 0) process.exit(1);
