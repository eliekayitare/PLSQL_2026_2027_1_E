
/* ============================================================
   GLOBAL COMMODITY PRICE PREDICTION SYSTEM
   CommodityIQ Dashboard
   Frontend API Integration
   Author: Manzi Kevin
   ============================================================ */

const API_BASE = "/api";

let currentMarkets = [];
let selectedSeriesId = null;


// ============================================================
// GENERAL FUNCTIONS
// ============================================================

async function fetchAPI(endpoint) {
    const response = await fetch(`${API_BASE}${endpoint}`, {
        headers: {
            "Accept": "application/json"
        }
    });

    const data = await response.json();

    if (!response.ok) {
        throw new Error(data.error || `Request failed: ${response.status}`);
    }

    return data;
}


function escapeHTML(value) {
    return String(value ?? "").replace(/[&<>"']/g, character => {
        const entities = {
            "&": "&amp;",
            "<": "&lt;",
            ">": "&gt;",
            '"': "&quot;",
            "'": "&#039;"
        };

        return entities[character];
    });
}


function formatNumber(value, decimals = 2) {
    const number = Number(value);

    if (!Number.isFinite(number)) {
        return "N/A";
    }

    return number.toLocaleString("en-US", {
        minimumFractionDigits: decimals,
        maximumFractionDigits: decimals
    });
}


function formatMonth(value) {
    if (!value) return "N/A";

    const parts = value.split("-");

    if (parts.length !== 2) return value;

    const date = new Date(
        Number(parts[0]),
        Number(parts[1]) - 1,
        1
    );

    return date.toLocaleDateString("en-US", {
        month: "short",
        year: "numeric"
    });
}


function displayError(elementId, message) {
    const element = document.getElementById(elementId);

    if (!element) return;

    element.innerHTML = `
        <div class="error-message">
            ${escapeHTML(message)}
        </div>
    `;
}


// ============================================================
// DASHBOARD STATISTICS
// ============================================================

function renderStatistics(statistics) {
    document.getElementById("totalMarkets").textContent =
        statistics.total_markets ?? 0;

    document.getElementById("observedPrices").textContent =
        statistics.observed_2026_records ?? 0;

    document.getElementById("forecastRecords").textContent =
        statistics.forecast_records ?? 0;

    document.getElementById("alertRecords").textContent =
        statistics.early_warning_records ?? 0;
}


// ============================================================
// EARLY-WARNING SUMMARY WITH INTERACTIVE FILTERS
// ============================================================

const ALERT_TYPES = [
    { key: "NORMAL",                    label: "Normal",                    css: "normal" },
    { key: "WATCH",                     label: "Watch",                     css: "watch" },
    { key: "WARNING",                   label: "Warning",                   css: "warning" },
    { key: "CRITICAL",                  label: "Critical",                  css: "critical" },
    { key: "STALE_DATA_REVIEW",         label: "Stale data review",         css: "stale" },
    { key: "GAP_ESTIMATE_NOT_MONITORED",label: "Unobserved-month estimates", css: "gap" },
    { key: "INSUFFICIENT_HISTORY",      label: "Insufficient history",      css: "insufficient" }
];

let activeAlertFilter = null;
let allAlertRows = [];


function renderAlertSummary(counts) {
    const container = document.getElementById("alertSummary");

    const rows = ALERT_TYPES.map(item => {
        const count = Number(counts[item.key] || 0);
        const isActive = activeAlertFilter === item.key;

        return `
        <div
            class="alert-row${isActive ? " alert-row--active" : ""}"
            data-alert-key="${item.key}"
            role="button"
            tabindex="0"
            aria-pressed="${isActive}"
            aria-label="Filter by ${item.label}: ${count} records"
        >
            <div class="alert-name">
                <span class="alert-dot ${item.css}"></span>
                ${item.label}
            </div>
            <span class="alert-count">${count}</span>
        </div>`;
    }).join("");

    const clearBtn = `
        <button
            id="alertClearBtn"
            class="alert-clear-btn${activeAlertFilter ? "" : " alert-clear-btn--hidden"}"
            type="button"
            aria-label="Clear early-warning filter"
        >
            Show All
        </button>`;

    container.innerHTML = rows + clearBtn;

    container.querySelectorAll(".alert-row").forEach(row => {
        row.addEventListener("click", () => toggleAlertFilter(row.dataset.alertKey));
        row.addEventListener("keydown", e => {
            if (e.key === "Enter" || e.key === " ") {
                e.preventDefault();
                toggleAlertFilter(row.dataset.alertKey);
            }
        });
    });

    const clearBtnEl = document.getElementById("alertClearBtn");
    if (clearBtnEl) {
        clearBtnEl.addEventListener("click", () => {
            activeAlertFilter = null;
            renderAlertSummary(counts);
            renderAlertDetail("__ALL__");
        });
    }
}


function toggleAlertFilter(key) {
    const wasActive = activeAlertFilter === key;
    activeAlertFilter = wasActive ? null : key;

    // Re-render summary rows to update active state.
    // We need the current counts — read them from the DOM.
    const counts = {};
    ALERT_TYPES.forEach(item => {
        const row = document.querySelector(`.alert-row[data-alert-key="${item.key}"]`);
        if (row) {
            counts[item.key] = Number(
                row.querySelector(".alert-count").textContent.trim()
            );
        }
    });

    renderAlertSummary(counts);
    renderAlertDetail(activeAlertFilter);
}


function renderAlertDetail(filterKey) {
    const container = document.getElementById("alertDetail");
    if (!container) return;

    // null means close the panel entirely (initial state only).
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
        container.innerHTML = `
            <div class="alert-detail-header">
                ${headerDot}
                <strong>${escapeHTML(label)}</strong>
            </div>
            <div class="alert-detail-empty">
                No records are classified as ${escapeHTML(label)} in the current dataset.
            </div>`;
        return;
    }

    const rows = matching.map(row => {
        const rowType = ALERT_TYPES.find(t => t.key === row.alert_status);
        const rowCss  = rowType ? rowType.css : "unknown";
        return `
        <tr>
            <td><span class="country-label">${escapeHTML(row.country)}</span></td>
            <td>${escapeHTML(row.commodity)}</td>
            <td>${escapeHTML(row.market)}</td>
            <td>${escapeHTML(row.forecast_month)}</td>
            <td>${formatNumber(row.forecast_usd_price, 4)}</td>
            <td>${formatNumber(row.projected_change_percent, 2)}%</td>
            <td><span class="warning-badge ${rowCss}">${escapeHTML(row.alert_status)}</span></td>
            <td class="explanation-cell">${escapeHTML(row.explanation)}</td>
        </tr>`;
    }).join("");

    const classificationHeader = showAll
        ? `<th>CLASSIFICATION</th>`
        : "";

    container.innerHTML = `
        <div class="alert-detail-header">
            ${headerDot}
            <strong>${escapeHTML(label)}</strong>
            <span class="alert-detail-count">${matching.length} record${matching.length !== 1 ? "s" : ""}</span>
        </div>
        <div class="table-wrapper alert-detail-scroll">
            <table>
                <thead>
                    <tr>
                        <th>COUNTRY</th>
                        <th>COMMODITY</th>
                        <th>MARKET</th>
                        <th>MONTH</th>
                        <th>FORECAST PRICE</th>
                        <th>CHANGE %</th>
                        ${classificationHeader}
                        <th>EXPLANATION</th>
                    </tr>
                </thead>
                <tbody>${rows}</tbody>
            </table>
        </div>`;
}


// ============================================================
// MARKET TABLE
// ============================================================

function freshnessClass(status) {
    const value = String(status || "").toUpperCase();

    if (value === "RECENT") return "recent";
    if (value === "STALE") return "stale";

    return "very-stale";
}


function renderMarketTable(markets) {
    const tbody = document.getElementById("marketTableBody");

    if (!markets || markets.length === 0) {
        tbody.innerHTML = `
            <tr>
                <td colspan="7" class="empty-message">
                    No market records available.
                </td>
            </tr>
        `;

        return;
    }

    tbody.innerHTML = markets.map(market => `
        <tr
            class="${market.series_id === selectedSeriesId ? "selected-market" : ""}"
            data-series-id="${escapeHTML(market.series_id)}"
        >
            <td>
                <span class="country-label">
                    ${escapeHTML(market.country)}
                </span>
            </td>

            <td>

      <button
        class="market-select"
        data-series-id="${escapeHTML(market.series_id)}"
        type="button"
         >
        ${escapeHTML(market.commodity)}
        </button>

         <a
        class="detail-link"
        href="/market?series_id=${encodeURIComponent(market.series_id)}"
        >
        View details →
         </a>

            </td>

            <td>${escapeHTML(market.market)}</td>

            <td>
                ${escapeHTML(formatMonth(market.latest_observed_month))}
            </td>

            <td>
                <span class="price-value">
                    $${formatNumber(market.latest_observed_usd_price, 4)}
                </span>
            </td>

            <td>
                <span class="model-label">
                    ${escapeHTML(market.selected_model)}
                </span>
            </td>

            <td>
                <span class="freshness-badge ${freshnessClass(market.data_freshness)}">
                    ${escapeHTML(market.data_freshness)}
                </span>
            </td>
        </tr>
    `).join("");
}


// ============================================================
// PRICE CHART
// ============================================================

function makeChartSVG(observations, forecasts) {
    const actual = observations
        .map(row => ({
            month: row.OBSERVATION_MONTH,
            price: Number(row.USD_PRICE)
        }))
        .filter(row =>
            Number.isFinite(row.price) && row.price > 0
        );

    const projected = forecasts
        .map(row => ({
            month: row.forecast_month,
            price: Number(row.forecast_usd_price),
            type: row.forecast_type
        }))
        .filter(row =>
            Number.isFinite(row.price) && row.price > 0
        );

    if (actual.length === 0 || projected.length === 0) {
        return `
            <div class="empty-message">
                Price history or forecast data is unavailable.
            </div>
        `;
    }

    const lastActual = actual[actual.length - 1];

    const allMonths = [
        ...actual.map(row => row.month),
        ...projected.map(row => row.month)
    ];

    const months = [...new Set(allMonths)].sort();

    const allPrices = [
        ...actual.map(row => row.price),
        ...projected.map(row => row.price)
    ];

    let minimum = Math.min(...allPrices);
    let maximum = Math.max(...allPrices);

    const difference = maximum - minimum;
    const padding = difference > 0
        ? difference * 0.20
        : Math.max(maximum * 0.08, 0.01);

    minimum = Math.max(0, minimum - padding);
    maximum += padding;

    const width = 900;
    const height = 300;

    const left = 65;
    const right = 25;
    const top = 20;
    const bottom = 45;

    const chartWidth = width - left - right;
    const chartHeight = height - top - bottom;

    const xPosition = month => {
        const index = months.indexOf(month);

        if (months.length <= 1) return left;

        return left + (
            index / (months.length - 1)
        ) * chartWidth;
    };

    const yPosition = price => {
        return top + (
            (maximum - price) / (maximum - minimum)
        ) * chartHeight;
    };

    const pointPath = records => {
        return records.map((row, index) => {
            const command = index === 0 ? "M" : "L";

            return `${command}${xPosition(row.month)},${yPosition(row.price)}`;
        }).join(" ");
    };

    const actualPath = pointPath(actual);

    const forecastSeries = [
        {
            month: lastActual.month,
            price: lastActual.price
        },
        ...projected
    ];

    const forecastPath = pointPath(forecastSeries);

    let grid = "";

    for (let i = 0; i <= 4; i++) {
        const y = top + (chartHeight / 4) * i;

        const value = maximum - (
            (maximum - minimum) / 4
        ) * i;

        grid += `
            <line
                x1="${left}"
                y1="${y}"
                x2="${width - right}"
                y2="${y}"
                stroke="#e9edf4"
                stroke-width="1"
            />

            <text
                x="${left - 10}"
                y="${y + 4}"
                text-anchor="end"
                font-size="11"
                fill="#8994a5"
            >
                ${formatNumber(value, 3)}
            </text>
        `;
    }

    const labelStep = Math.max(
        1,
        Math.ceil(months.length / 6)
    );

    let monthLabels = "";

    months.forEach((month, index) => {
        if (
            index % labelStep === 0 ||
            index === months.length - 1
        ) {
            const x = xPosition(month);

            monthLabels += `
                <text
                    x="${x}"
                    y="${height - 14}"
                    text-anchor="middle"
                    font-size="10"
                    fill="#8994a5"
                >
                    ${escapeHTML(month)}
                </text>
            `;
        }
    });

    const actualDots = actual.map(row => `
        <circle
            cx="${xPosition(row.month)}"
            cy="${yPosition(row.price)}"
            r="3.5"
            fill="#2457d6"
        />
    `).join("");

    const gapDots = projected
        .filter(row =>
            row.type === "GAP_PROJECTION_NOT_OBSERVED"
        )
        .map(row => `
            <circle
                cx="${xPosition(row.month)}"
                cy="${yPosition(row.price)}"
                r="5"
                fill="#e5a02e"
                stroke="#ffffff"
                stroke-width="2"
            />
        `).join("");

    const futureDots = projected
        .filter(row =>
            row.type === "FUTURE_FORECAST"
        )
        .map(row => `
            <circle
                cx="${xPosition(row.month)}"
                cy="${yPosition(row.price)}"
                r="5"
                fill="#159b69"
                stroke="#ffffff"
                stroke-width="2"
            />
        `).join("");

    return `
        <svg
            viewBox="0 0 ${width} ${height}"
            width="100%"
            role="img"
            aria-label="Historical commodity prices and six-month forecast"
        >

            ${grid}

            <path
                d="${actualPath}"
                fill="none"
                stroke="#2457d6"
                stroke-width="3"
                stroke-linecap="round"
                stroke-linejoin="round"
            />

            <path
                d="${forecastPath}"
                fill="none"
                stroke="#159b69"
                stroke-width="2.5"
                stroke-dasharray="7 5"
                stroke-linecap="round"
            />

            ${actualDots}
            ${gapDots}
            ${futureDots}

            ${monthLabels}

        </svg>

        <div class="chart-legend">
            <span><i class="legend-dot actual"></i> Observed prices</span>
            <span><i class="legend-dot forecast"></i> Forecast</span>
            <span><i class="legend-dot gap"></i> Unobserved-month estimate</span>
        </div>
    `;
}


// ============================================================
// MARKET DETAILS AND FORECAST
// ============================================================

async function loadMarketDetails(seriesId) {
    const chart = document.getElementById("forecastChart");

    chart.innerHTML = `
        <div class="loading-message">
            Loading market forecast...
        </div>
    `;

    try {
        const data = await fetchAPI(
            `/markets/${encodeURIComponent(seriesId)}`
        );

        selectedSeriesId = seriesId;

        const market = data.market;

        const panelHeading = document.querySelector(
            ".forecast-panel .panel-heading h2"
        );

        panelHeading.textContent =
            `${market.commodity} Forecast`;

        chart.innerHTML = makeChartSVG(
            data.observations,
            data.forecasts
        );

        const subtitle = document.querySelector(
            ".forecast-panel .chart-note"
        );

        subtitle.textContent =
            `${market.country} · ${market.market} · ` +
            `${market.unit} · Latest observed: ` +
            `${formatMonth(market.latest_observed_month)} · ` +
            `Selected model: ${market.selected_model}.`;

        renderMarketTable(currentMarkets);

    } catch (error) {
        displayError("forecastChart", error.message);
    }
}


// ============================================================
// KEY FINDINGS
// ============================================================

function renderKeyFindings(markets, alerts) {
    const container = document.getElementById("keyFindings");
    if (!container) return;

    // Finding 1: Data coverage by country
    const countryCounts = {};
    markets.forEach(m => {
        countryCounts[m.country] = (countryCounts[m.country] || 0) + 1;
    });
    const coverageLines = Object.entries(countryCounts)
        .map(([c, n]) => `${c} (${n} series)`)
        .join(", ");

    // Finding 2: Data freshness
    const staleMarkets = markets.filter(
        m => m.data_freshness === "STALE" || m.data_freshness === "VERY STALE"
    );
    const recentMarkets = markets.filter(m => m.data_freshness === "RECENT");

    // Finding 3: Best-performing model by MAPE
    const ranked = markets
        .filter(m => m.validation_mape_percent != null)
        .slice()
        .sort((a, b) =>
            Number(a.validation_mape_percent) - Number(b.validation_mape_percent)
        );
    const bestMarket = ranked[0];

    // Finding 4: WATCH/WARNING/CRITICAL count from real alert data
    const actionableAlerts = alerts.filter(
        r => ["WATCH", "WARNING", "CRITICAL"].includes(r.alert_status)
    );
    const watchCount = alerts.filter(r => r.alert_status === "WATCH").length;
    const staleReviewCount = alerts.filter(
        r => r.alert_status === "STALE_DATA_REVIEW"
    ).length;

    const findings = [
        {
            icon: "◫",
            color: "blue",
            title: "Market Coverage",
            body: `The system monitors ${markets.length} selected commodity market series across ${Object.keys(countryCounts).length} countries: ${coverageLines}. Each series has at least one year of validated monthly observations used for model training.`,
            source: "Selected-market forecast summary"
        },
        {
            icon: "◷",
            color: "orange",
            title: "Data Freshness Status",
            body: `${recentMarkets.length} of ${markets.length} market series have recent observations (within 2 months of December 2026). ${staleMarkets.length} series are classified as STALE or VERY STALE and require updated field observations before their forecasts can be relied upon for risk decisions.`,
            source: "Selected-market forecast summary"
        },
        {
            icon: "⌁",
            color: "green",
            title: "Forecast Model Performance",
            body: bestMarket
                ? `The best-performing model across all 8 selected series is ${bestMarket.selected_model} for ${bestMarket.commodity} at ${bestMarket.market}, ${bestMarket.country}, with a rolling-window validation MAPE of ${formatNumber(bestMarket.validation_mape_percent, 2)}%. All models were selected through four-fold rolling-window cross-validation.`
                : "Model validation data is unavailable.",
            source: "Rolling-window model validation results"
        },
        {
            icon: "◉",
            color: "purple",
            title: "Early-Warning Classification Summary",
            body: `Across ${alerts.length} forecast records assessed, ${actionableAlerts.length} reached an actionable classification (WATCH: ${watchCount}; WARNING and CRITICAL: ${actionableAlerts.length - watchCount}). ${staleReviewCount} records are flagged STALE_DATA_REVIEW, meaning their source data is more than 3 months old and should be refreshed before acting on the forecast.`,
            source: "Early-warning alert dataset"
        }
    ];

    container.innerHTML = findings.map(f => `
        <article class="finding-card">
            <div class="finding-top">
                <span class="stat-icon ${f.color}">${f.icon}</span>
                <strong class="finding-title">${escapeHTML(f.title)}</strong>
            </div>
            <p class="finding-body">${escapeHTML(f.body)}</p>
            <span class="finding-source">Source: ${escapeHTML(f.source)}</span>
        </article>`).join("");
}


// ============================================================
// INITIAL DASHBOARD LOAD
// ============================================================

async function loadDashboard() {
    try {
        const [dashboard, marketResponse, alertsResponse] = await Promise.all([
            fetchAPI("/dashboard"),
            fetchAPI("/markets"),
            fetchAPI("/alerts")
        ]);

        renderStatistics(dashboard.statistics);

        allAlertRows = alertsResponse.alerts || [];

        renderAlertSummary(dashboard.alert_summary);

        currentMarkets = marketResponse.markets || [];

        renderMarketTable(currentMarkets);

        renderKeyFindings(currentMarkets, allAlertRows);

        if (currentMarkets.length > 0) {
            await loadMarketDetails(currentMarkets[0].series_id);
        }

        console.log("CommodityIQ dashboard loaded successfully.");

    } catch (error) {
        console.error("Dashboard loading error:", error);

        displayError(
            "marketTableBody",
            error.message
        );

        displayError(
            "forecastChart",
            error.message
        );

        displayError(
            "alertSummary",
            error.message
        );
    }
}


// ============================================================
// ADMIN ALERT CONFIG FORM
// ============================================================

document.addEventListener("DOMContentLoaded", () => {
    const form = document.getElementById("alertConfigForm");
    if (!form) return;

    form.addEventListener("submit", async event => {
        event.preventDefault();

        const msgEl = document.getElementById("adminFormMsg");
        msgEl.hidden = true;
        msgEl.className = "admin-form-msg";

        const payload = {
            config_name:       document.getElementById("cfgName").value.trim(),
            alert_source:      document.getElementById("cfgSource").value,
            threshold_percent: parseFloat(document.getElementById("cfgThreshold").value),
            effective_from:    document.getElementById("cfgEffFrom").value || null,
            effective_to:      document.getElementById("cfgEffTo").value  || null,
        };

        try {
            const response = await fetch("/api/admin/alert-config", {
                method: "POST",
                headers: { "Content-Type": "application/json", "Accept": "application/json" },
                body: JSON.stringify(payload),
            });

            const data = await response.json();

            msgEl.hidden = false;

            if (data.success) {
                msgEl.className = "admin-form-msg admin-form-msg--ok";
                msgEl.textContent = data.message +
                    " (ID: " + data.alert_config_id + ")";
                form.reset();
            } else {
                msgEl.className = "admin-form-msg admin-form-msg--err";
                msgEl.textContent = data.error || "Request failed.";
            }
        } catch (err) {
            msgEl.hidden = false;
            msgEl.className = "admin-form-msg admin-form-msg--err";
            msgEl.textContent = "Network error: " + err.message;
        }
    });
});


// ============================================================
// MARKET SELECTION EVENTS
// ============================================================

document.addEventListener("click", event => {
    const button = event.target.closest(".market-select");

    if (!button) return;

    const seriesId = button.dataset.seriesId;

    if (seriesId) {
        loadMarketDetails(seriesId);
    }
});


// ============================================================
// START APPLICATION
// ============================================================

document.addEventListener("DOMContentLoaded", () => {
    loadDashboard();
});
