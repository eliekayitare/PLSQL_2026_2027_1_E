
/* ============================================================
   COMMODITYIQ - INDIVIDUAL MARKET DETAILS
   Frontend API Integration
   Author: Manzi Kevin
   ============================================================ */

const API_BASE = "/api";


// ============================================================
// GENERAL FUNCTIONS
// ============================================================

async function fetchMarketAPI(endpoint) {
    const response = await fetch(`${API_BASE}${endpoint}`);

    const data = await response.json();

    if (!response.ok) {
        throw new Error(data.error || "Unable to load market information.");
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


function numberFormat(value, decimals = 2) {
    const number = Number(value);

    if (!Number.isFinite(number)) {
        return "N/A";
    }

    return number.toLocaleString("en-US", {
        minimumFractionDigits: decimals,
        maximumFractionDigits: decimals
    });
}


function monthFormat(value) {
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


function freshnessClass(value) {
    const status = String(value || "").toUpperCase();

    if (status === "RECENT") return "recent";
    if (status === "STALE") return "stale";

    return "very-stale";
}


function forecastTypeLabel(value) {
    if (value === "GAP_PROJECTION_NOT_OBSERVED") {
        return "Unobserved-month estimate";
    }

    return "Future forecast";
}


function warningClass(status) {
    const classes = {
        NORMAL: "normal",
        WATCH: "watch",
        WARNING: "warning",
        CRITICAL: "critical",
        STALE_DATA_REVIEW: "stale",
        GAP_ESTIMATE_NOT_MONITORED: "gap",
        INSUFFICIENT_HISTORY: "insufficient"
    };

    return classes[status] || "unknown";
}


function showError(elementId, message) {
    const element = document.getElementById(elementId);

    if (element) {
        element.innerHTML = `
            <div class="error-message">
                ${escapeHTML(message)}
            </div>
        `;
    }
}


// ============================================================
// MARKET INFORMATION
// ============================================================

function renderMarketInformation(data) {
    const market = data.market;

    const firstObservation = data.observations[0] || {};

    document.getElementById("marketTitle").textContent =
        `${market.commodity} — ${market.country}`;

    document.getElementById("marketSubtitle").textContent =
        `${market.market} · ${firstObservation.UNIT || "Unit not available"} · ` +
        `Historical market analysis`;

    document.getElementById("marketSeriesId").textContent =
        market.series_id;

    document.getElementById("detailLatestPrice").textContent =
        `$${numberFormat(market.latest_observed_usd_price, 4)}`;

    document.getElementById("detailLatestMonth").textContent =
        `Last observed: ${monthFormat(market.latest_observed_month)}`;

    document.getElementById("detailModel").textContent =
        market.selected_model;

    document.getElementById("detailMape").textContent =
        `${numberFormat(market.validation_mape_percent, 2)}%`;

    document.getElementById("detailFreshness").textContent =
        market.data_freshness;

    document.getElementById("detailAge").textContent =
        `${market.data_age_months_as_of_2026_12} month(s) behind`;
}


// ============================================================
// PRICE HISTORY AND FORECAST CHART
// ============================================================

function createMarketChart(observations, forecasts) {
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

    if (!actual.length || !projected.length) {
        return `
            <div class="empty-message">
                Historical or forecast information is unavailable.
            </div>
        `;
    }

    const lastActual = actual[actual.length - 1];

    const months = [
        ...new Set([
            ...actual.map(row => row.month),
            ...projected.map(row => row.month)
        ])
    ].sort();

    const allPrices = [
        ...actual.map(row => row.price),
        ...projected.map(row => row.price)
    ];

    let minPrice = Math.min(...allPrices);
    let maxPrice = Math.max(...allPrices);

    const difference = maxPrice - minPrice;
    const padding = difference > 0
        ? difference * 0.18
        : Math.max(maxPrice * 0.08, 0.01);

    minPrice = Math.max(0, minPrice - padding);
    maxPrice += padding;

    const width = 950;
    const height = 340;

    const left = 75;
    const right = 25;
    const top = 25;
    const bottom = 55;

    const chartWidth = width - left - right;
    const chartHeight = height - top - bottom;

    const x = month => {
        const index = months.indexOf(month);

        return left + (
            index / Math.max(months.length - 1, 1)
        ) * chartWidth;
    };

    const y = price => {
        return top + (
            (maxPrice - price) / (maxPrice - minPrice)
        ) * chartHeight;
    };

    const createPath = rows => {
        return rows.map((row, index) => {
            return `${index === 0 ? "M" : "L"}${x(row.month)},${y(row.price)}`;
        }).join(" ");
    };

    const forecastLine = [
        {
            month: lastActual.month,
            price: lastActual.price
        },
        ...projected
    ];

    let grid = "";

    for (let i = 0; i <= 4; i++) {
        const position = top + chartHeight * i / 4;

        const price = maxPrice - (
            (maxPrice - minPrice) * i / 4
        );

        grid += `
            <line
                x1="${left}"
                y1="${position}"
                x2="${width - right}"
                y2="${position}"
                stroke="#e8edf5"
                stroke-width="1"
            />

            <text
                x="${left - 12}"
                y="${position + 4}"
                text-anchor="end"
                fill="#8994a5"
                font-size="11"
            >
                ${numberFormat(price, 3)}
            </text>
        `;
    }

    let monthLabels = "";

    const interval = Math.max(
        1,
        Math.ceil(months.length / 7)
    );

    months.forEach((month, index) => {
        if (
            index % interval === 0 ||
            index === months.length - 1
        ) {
            monthLabels += `
                <text
                    x="${x(month)}"
                    y="${height - 16}"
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
            cx="${x(row.month)}"
            cy="${y(row.price)}"
            r="4"
            fill="#2457d6"
        />
    `).join("");

    const projectedDots = projected.map(row => {
        const gap = row.type === "GAP_PROJECTION_NOT_OBSERVED";

        return `
            <circle
                cx="${x(row.month)}"
                cy="${y(row.price)}"
                r="5"
                fill="${gap ? "#e5a02e" : "#159b69"}"
                stroke="white"
                stroke-width="2"
            />
        `;
    }).join("");

    return `
        <svg
            viewBox="0 0 ${width} ${height}"
            width="100%"
            role="img"
            aria-label="Historical prices and six-month forecast"
        >

            ${grid}

            <path
                d="${createPath(actual)}"
                fill="none"
                stroke="#2457d6"
                stroke-width="3"
                stroke-linecap="round"
                stroke-linejoin="round"
            />

            <path
                d="${createPath(forecastLine)}"
                fill="none"
                stroke="#159b69"
                stroke-width="2.5"
                stroke-dasharray="8 5"
                stroke-linecap="round"
            />

            ${actualDots}
            ${projectedDots}
            ${monthLabels}

        </svg>

        <div class="chart-legend">
            <span><i class="legend-dot actual"></i> Observed prices</span>
            <span><i class="legend-dot forecast"></i> Future forecast</span>
            <span><i class="legend-dot gap"></i> Unobserved-month estimate</span>
        </div>
    `;
}


// ============================================================
// FORECAST TABLE
// ============================================================

function renderForecastTable(forecasts) {
    const tbody = document.getElementById("detailForecastBody");

    if (!forecasts.length) {
        tbody.innerHTML = `
            <tr>
                <td colspan="5" class="empty-message">
                    No forecast records available.
                </td>
            </tr>
        `;

        return;
    }

    tbody.innerHTML = forecasts.map(row => `
        <tr>
            <td><strong>${escapeHTML(monthFormat(row.forecast_month))}</strong></td>

            <td>
                <span class="price-value">
                    $${numberFormat(row.forecast_usd_price, 4)}
                </span>
            </td>

            <td>$${numberFormat(row.indicative_lower, 4)}</td>

            <td>$${numberFormat(row.indicative_upper, 4)}</td>

            <td>
                <span class="forecast-type-badge">
                    ${escapeHTML(forecastTypeLabel(row.forecast_type))}
                </span>
            </td>
        </tr>
    `).join("");
}


// ============================================================
// EARLY-WARNING TABLE
// ============================================================

function renderWarningTable(alerts) {
    const tbody = document.getElementById("detailAlertsBody");

    if (!alerts.length) {
        tbody.innerHTML = `
            <tr>
                <td colspan="5" class="empty-message">
                    No early-warning records available.
                </td>
            </tr>
        `;

        return;
    }

    tbody.innerHTML = alerts.map(row => `
        <tr>
            <td><strong>${escapeHTML(monthFormat(row.forecast_month))}</strong></td>

            <td>${numberFormat(row.projected_change_percent, 3)}%</td>

            <td>
                <span class="warning-badge ${warningClass(row.alert_status)}">
                    ${escapeHTML(row.alert_status.replaceAll("_", " "))}
                </span>
            </td>

            <td>
                <span class="freshness-badge ${freshnessClass(row.data_freshness)}">
                    ${escapeHTML(row.data_freshness)}
                </span>
            </td>

            <td class="explanation-cell">
                ${escapeHTML(row.explanation)}
            </td>
        </tr>
    `).join("");
}


// ============================================================
// HISTORICAL OBSERVATION TABLE
// ============================================================

function renderHistoryTable(observations) {
    const tbody = document.getElementById("detailHistoryBody");

    if (!observations.length) {
        tbody.innerHTML = `
            <tr>
                <td colspan="5" class="empty-message">
                    No observed prices available.
                </td>
            </tr>
        `;

        return;
    }

    tbody.innerHTML = observations.map(row => `
        <tr>
            <td>${escapeHTML(monthFormat(row.OBSERVATION_MONTH))}</td>

            <td>${numberFormat(row.LOCAL_PRICE, 2)}</td>

            <td>
                <span class="price-value">
                    $${numberFormat(row.USD_PRICE, 4)}
                </span>
            </td>

            <td>${escapeHTML(row.CURRENCY_CODE)}</td>

            <td>${escapeHTML(row.UNIT)}</td>
        </tr>
    `).join("");
}


// ============================================================
// LOAD MARKET DETAILS
// ============================================================

async function loadMarketDetails() {
    const parameters = new URLSearchParams(
        window.location.search
    );

    const seriesId = parameters.get("series_id");

    if (!seriesId) {
        showError(
            "marketTitle",
            "No market was selected. Return to the overview and select a commodity."
        );

        return;
    }

    try {
        const data = await fetchMarketAPI(
            `/markets/${encodeURIComponent(seriesId)}`
        );

        if (!data.success) {
            throw new Error("Market information could not be loaded.");
        }

        renderMarketInformation(data);

        document.getElementById("detailChart").innerHTML =
            createMarketChart(data.observations, data.forecasts);

        renderForecastTable(data.forecasts);

        renderWarningTable(data.alerts);

        renderHistoryTable(data.observations);

        console.log(
            "Market details loaded successfully:",
            data.market.series_id
        );

    } catch (error) {
        console.error("Market details error:", error);

        showError("detailChart", error.message);

        showError("detailForecastBody", error.message);

        showError("detailAlertsBody", error.message);

        showError("detailHistoryBody", error.message);
    }
}


// ============================================================
// START MARKET DETAILS PAGE
// ============================================================

document.addEventListener("DOMContentLoaded", () => {
    loadMarketDetails();
});
