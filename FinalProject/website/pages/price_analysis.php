<?php
// Rwanda AgroConnect - Price Analysis

require_once __DIR__ . '/../includes/session.php';
require_once __DIR__ . '/../includes/auth.php';
require_once __DIR__ . '/../config/database.php';

requireLogin();

// Allow all three authorized roles.
if (
    !hasRole('FARMER') &&
    !hasRole('AGRICULTURE_OFFICER') &&
    !hasRole('ADMINISTRATOR')
) {
    http_response_code(403);
    exit('Access denied.');
}

// Generate CSRF token.
if (empty($_SESSION['csrf_token'])) {
    $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
}

$csrfToken = $_SESSION['csrf_token'];

$products = [];
$markets = [];
$latestDate = date('Y-m-d');
$pageError = null;

// Load products.
$productQuery = oci_parse(
    $conn,
    "SELECT PRODUCT_ID, PRODUCT_NAME
     FROM AGRO_PRODUCTS
     ORDER BY PRODUCT_NAME"
);

if ($productQuery && oci_execute($productQuery)) {
    while ($row = oci_fetch_assoc($productQuery)) {
        $products[] = $row;
    }
} else {
    $pageError = 'Unable to load agricultural products.';
}

// Load actual markets, excluding the national aggregate.
$marketQuery = oci_parse(
    $conn,
    "SELECT MARKET_ID, MARKET_NAME, DISTRICT, PROVINCE
     FROM AGRO_MARKETS
     WHERE UPPER(NVL(MARKET_NAME, ' ')) <> 'MARKET AVERAGE'
     ORDER BY MARKET_NAME"
);

if ($marketQuery && oci_execute($marketQuery)) {
    while ($row = oci_fetch_assoc($marketQuery)) {
        $markets[] = $row;
    }
} else {
    $pageError = 'Unable to load markets.';
}

// Find the latest available price date.
$dateQuery = oci_parse(
    $conn,
    "SELECT TO_CHAR(MAX(PRICE_DATE), 'YYYY-MM-DD') AS LATEST_DATE
     FROM AGRO_MARKET_PRICES"
);

if ($dateQuery && oci_execute($dateQuery)) {
    $dateRow = oci_fetch_assoc($dateQuery);

    if (!empty($dateRow['LATEST_DATE'])) {
        $latestDate = $dateRow['LATEST_DATE'];
    }
} else {
    $pageError = 'Unable to retrieve the latest price date.';
}

function escapeOutput($value)
{
    return htmlspecialchars(
        (string) $value,
        ENT_QUOTES,
        'UTF-8'
    );
}
?>

<!DOCTYPE html>
<html lang="en">

<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Price Analysis | Rwanda AgroConnect</title>

    <link rel="stylesheet" href="../assets/css/style.css">

    <script src="https://cdn.jsdelivr.net/npm/chart.js"></script>

    <style>
        .analysis-container {
            max-width: 1200px;
            margin: 35px auto;
            padding: 20px;
        }

        .analysis-header {
            margin-bottom: 25px;
        }

        .analysis-header h1 {
            margin-bottom: 10px;
        }

        .analysis-card {
            background: #ffffff;
            padding: 25px;
            border-radius: 12px;
            margin-bottom: 25px;
            box-shadow: 0 3px 12px rgba(0, 0, 0, 0.07);
        }

        .analysis-form {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(190px, 1fr));
            gap: 18px;
            align-items: end;
        }

        .analysis-form label {
            display: block;
            margin-bottom: 8px;
            font-weight: 600;
        }

        .analysis-form select,
        .analysis-form input {
            width: 100%;
            padding: 11px;
            border: 1px solid #cccccc;
            border-radius: 6px;
        }

        .analysis-button {
            padding: 12px 20px;
            border: none;
            border-radius: 6px;
            cursor: pointer;
            font-weight: 600;
        }

        .analysis-button:disabled {
            opacity: 0.6;
            cursor: not-allowed;
        }

        .chart-container {
            position: relative;
            width: 100%;
            min-height: 320px;
        }

        .table-wrapper {
            overflow-x: auto;
        }

        .analysis-table {
            width: 100%;
            border-collapse: collapse;
            margin-top: 15px;
        }

        .analysis-table th,
        .analysis-table td {
            padding: 12px;
            text-align: left;
            border-bottom: 1px solid #eeeeee;
            white-space: nowrap;
        }

        .analysis-table th {
            background: #f3f6f3;
        }

        .analysis-message {
            padding: 14px;
            border-radius: 6px;
            margin-bottom: 20px;
            display: none;
        }

        .analysis-error {
            background: #ffe8e8;
            color: #a00000;
        }

        .analysis-success {
            background: #e8f7e9;
            color: #176b2c;
        }

        .analysis-note {
            color: #666666;
            font-size: 14px;
            line-height: 1.6;
        }

        @media (max-width: 600px) {
            .analysis-container {
                padding: 12px;
            }

            .analysis-card {
                padding: 16px;
            }
        }
    </style>
</head>

<body>

<div class="analysis-container">

    <div class="analysis-header">
    <?php
$dashboardUrl = match ($_SESSION['role']) {
    'FARMER' => 'dashboard.php',
    'AGRICULTURE_OFFICER' => 'officer_dashboard.php',
    'ADMINISTRATOR' => 'admin_dashboard.php',
    default => 'login.php'
};
?>

<a href="<?= htmlspecialchars($dashboardUrl) ?>">← Back to Dashboard</a>

        <h1>Price Analysis</h1>

        <p>
            Explore historical agricultural prices across Rwanda.
            Compare provinces, examine monthly trends, and identify
            markets with different historical price levels.
        </p>

    </div>

    <?php if ($pageError): ?>
        <div class="analysis-message analysis-error" style="display:block;">
            <?= escapeOutput($pageError) ?>
        </div>
    <?php endif; ?>

    <div id="analysisMessage" class="analysis-message"></div>

    <div class="analysis-card">

        <h2>Analysis Filters</h2>

        <p class="analysis-note">
            Select a product, market, and historical date range.
        </p>

        <form id="analysisForm" class="analysis-form">

            <div>
                <label for="productId">Agricultural Product</label>

                <select id="productId" required>
                    <option value="">Select product</option>

                    <?php foreach ($products as $product): ?>
                        <option value="<?= escapeOutput($product['PRODUCT_ID']) ?>">
                            <?= escapeOutput($product['PRODUCT_NAME']) ?>
                        </option>
                    <?php endforeach; ?>

                </select>
            </div>

            <div>
                <label for="marketId">Market</label>

                <select id="marketId" required>
                    <option value="">Select market</option>

                    <?php foreach ($markets as $market): ?>
                        <option value="<?= escapeOutput($market['MARKET_ID']) ?>">
                            <?= escapeOutput($market['MARKET_NAME']) ?>
                            <?php if (!empty($market['DISTRICT'])): ?>
                                - <?= escapeOutput($market['DISTRICT']) ?>
                            <?php endif; ?>
                        </option>
                    <?php endforeach; ?>

                </select>
            </div>

            <div>
                <label for="fromDate">From Date</label>

                <input
                    type="date"
                    id="fromDate"
                    value="2007-01-01"
                    min="2007-01-01"
                    max="<?= escapeOutput($latestDate) ?>"
                    required
                >
            </div>

            <div>
                <label for="toDate">To Date</label>

                <input
                    type="date"
                    id="toDate"
                    value="<?= escapeOutput($latestDate) ?>"
                    min="2007-01-01"
                    max="<?= escapeOutput($latestDate) ?>"
                    required
                >
            </div>

            <div>
                <button
                    type="submit"
                    id="analyzeButton"
                    class="analysis-button btn btn-primary"
                >
                    Analyze Prices
                </button>
            </div>

        </form>

    </div>

    <div class="analysis-card">

        <h2>Monthly Price Trend</h2>

        <p class="analysis-note">
            Average, minimum, and maximum historical prices
            for the selected market.
        </p>

        <div class="chart-container">
            <canvas id="monthlyChart"></canvas>
        </div>

    </div>

    <div class="analysis-card">

        <h2>Price Comparison by Province</h2>

        <p class="analysis-note">
            Historical average prices across Rwanda's provinces.
        </p>

        <div class="chart-container">
            <canvas id="provinceChart"></canvas>
        </div>

    </div>

    <div class="analysis-card">

        <h2>Market Price Ranking</h2>

        <p class="analysis-note">
            Markets ranked by their average historical price
            for the selected product and period.
        </p>

        <div class="table-wrapper">

            <table class="analysis-table">

                <thead>
                    <tr>
                        <th>Rank</th>
                        <th>Market</th>
                        <th>District</th>
                        <th>Province</th>
                        <th>Observations</th>
                        <th>Average Price (RWF/kg)</th>
                        <th>Lowest Price</th>
                        <th>Highest Price</th>
                    </tr>
                </thead>

                <tbody id="rankingTableBody">

                    <tr>
                        <td colspan="8">
                            Select your filters and click Analyze Prices.
                        </td>
                    </tr>

                </tbody>

            </table>

        </div>

    </div>

    <p class="analysis-note">
        Important: These results represent historical price observations,
        not guaranteed current market prices. Actual selling prices may
        differ. Market rankings are based on the selected historical period.
    </p>

</div>

<script>
const csrfToken = <?= json_encode($csrfToken) ?>;

let monthlyChart = null;
let provinceChart = null;

const form = document.getElementById('analysisForm');
const analyzeButton = document.getElementById('analyzeButton');
const messageBox = document.getElementById('analysisMessage');

function showMessage(message, type) {
    messageBox.textContent = message;
    messageBox.className = 'analysis-message analysis-' + type;
    messageBox.style.display = 'block';
}

function hideMessage() {
    messageBox.style.display = 'none';
}

function formatPrice(value) {
    if (value === null || value === undefined || value === '') {
        return 'N/A';
    }

    const number = Number(value);

    if (!Number.isFinite(number)) {
        return 'N/A';
    }

    return number.toLocaleString('en-US', {
        minimumFractionDigits: 2,
        maximumFractionDigits: 2
    });
}

// Handles both ISO dates and Oracle date strings.
function formatMonth(value) {
    if (!value) {
        return '';
    }

    const text = String(value);

    // ISO format: 2026-11-01
    if (/^\d{4}-\d{2}-\d{2}/.test(text)) {
        return text.substring(0, 7);
    }

    // Oracle format: 01-NOV-26 00:00:00
    const match = text.match(
        /^(\d{1,2})-([A-Za-z]{3})-(\d{2,4})/
    );

    if (match) {
        const months = {
            JAN: '01', FEB: '02', MAR: '03',
            APR: '04', MAY: '05', JUN: '06',
            JUL: '07', AUG: '08', SEP: '09',
            OCT: '10', NOV: '11', DEC: '12'
        };

        const month = months[match[2].toUpperCase()];
        let year = match[3];

        if (year.length === 2) {
            year = '20' + year;
        }

        return year + '-' + month;
    }

    const date = new Date(text);

    if (!Number.isNaN(date.getTime())) {
        return date.toISOString().substring(0, 7);
    }

    return text;
}

function renderMonthlyChart(rows) {
    const labels = rows.map(row => formatMonth(row.PRICE_MONTH));

    const averagePrices = rows.map(
        row => Number(row.AVG_ESTIMATED_CLOSE_PRICE)
    );

    const minimumPrices = rows.map(
        row => Number(row.MIN_ESTIMATED_CLOSE_PRICE)
    );

    const maximumPrices = rows.map(
        row => Number(row.MAX_ESTIMATED_CLOSE_PRICE)
    );

    if (monthlyChart) {
        monthlyChart.destroy();
    }

    monthlyChart = new Chart(
        document.getElementById('monthlyChart'),
        {
            type: 'line',

            data: {
                labels: labels,

                datasets: [
                    {
                        label: 'Average Price',
                        data: averagePrices,
                        borderWidth: 2,
                        tension: 0.25
                    },
                    {
                        label: 'Minimum Price',
                        data: minimumPrices,
                        borderWidth: 1,
                        tension: 0.25
                    },
                    {
                        label: 'Maximum Price',
                        data: maximumPrices,
                        borderWidth: 1,
                        tension: 0.25
                    }
                ]
            },

            options: {
                responsive: true,
                maintainAspectRatio: false,

                plugins: {
                    legend: {
                        position: 'top'
                    }
                },

                scales: {
                    y: {
                        beginAtZero: false,
                        title: {
                            display: true,
                            text: 'Price (RWF/kg)'
                        }
                    }
                }
            }
        }
    );
}

function renderProvinceChart(rows) {
    const labels = rows.map(row => row.PROVINCE);

    const values = rows.map(
        row => Number(row.AVG_ESTIMATED_CLOSE_PRICE)
    );

    if (provinceChart) {
        provinceChart.destroy();
    }

    provinceChart = new Chart(
        document.getElementById('provinceChart'),
        {
            type: 'bar',

            data: {
                labels: labels,

                datasets: [
                    {
                        label: 'Average Price (RWF/kg)',
                        data: values,
                        borderWidth: 1
                    }
                ]
            },

            options: {
                responsive: true,
                maintainAspectRatio: false,

                plugins: {
                    legend: {
                        display: false
                    }
                },

                scales: {
                    y: {
                        beginAtZero: true,
                        title: {
                            display: true,
                            text: 'Price (RWF/kg)'
                        }
                    }
                }
            }
        }
    );
}

function renderRankingTable(rows) {
    const tableBody = document.getElementById('rankingTableBody');

    tableBody.replaceChildren();

    if (!rows || rows.length === 0) {
        const row = document.createElement('tr');
        const cell = document.createElement('td');

        cell.colSpan = 8;
        cell.textContent = 'No market ranking records were found.';

        row.appendChild(cell);
        tableBody.appendChild(row);

        return;
    }

    rows.forEach(item => {
        const row = document.createElement('tr');

        const values = [
            item.MARKET_RANK,
            item.MARKET_NAME,
            item.DISTRICT || 'N/A',
            item.PROVINCE || 'N/A',
            item.PRICE_OBSERVATIONS,
            formatPrice(item.AVG_ESTIMATED_CLOSE_PRICE),
            formatPrice(item.LOWEST_ESTIMATED_CLOSE_PRICE),
            formatPrice(item.HIGHEST_ESTIMATED_CLOSE_PRICE)
        ];

        values.forEach(value => {
            const cell = document.createElement('td');
            cell.textContent = value ?? 'N/A';
            row.appendChild(cell);
        });

        tableBody.appendChild(row);
    });
}

form.addEventListener('submit', async function(event) {
    event.preventDefault();

    hideMessage();

    const productId = document.getElementById('productId').value;
    const marketId = document.getElementById('marketId').value;
    const fromDate = document.getElementById('fromDate').value;
    const toDate = document.getElementById('toDate').value;

    if (!productId || !marketId || !fromDate || !toDate) {
        showMessage('Please complete all analysis filters.', 'error');
        return;
    }

    if (fromDate > toDate) {
        showMessage('The start date cannot be after the end date.', 'error');
        return;
    }

    analyzeButton.disabled = true;
    analyzeButton.textContent = 'Analyzing...';

    try {
        const response = await fetch('../api/price_analysis.php', {
            method: 'POST',

            headers: {
                'Content-Type': 'application/json',
                'X-CSRF-TOKEN': csrfToken
            },

            body: JSON.stringify({
                product_id: Number(productId),
                market_id: Number(marketId),
                from_date: fromDate,
                to_date: toDate
            })
        });

        const result = await response.json();

        if (!response.ok || result.success === false) {
            throw new Error(
                result.message || 'Unable to complete price analysis.'
            );
        }

        const data = result.data || result;

        const monthlyRows = data.monthly_trend || [];
        const provinceRows = data.province_comparison || [];
        const rankingRows = data.market_ranking || [];

        if (
            monthlyRows.length === 0 &&
            provinceRows.length === 0 &&
            rankingRows.length === 0
        ) {
            showMessage(
                'No price records were found for the selected filters.',
                'error'
            );

            renderRankingTable([]);
            return;
        }

        if (monthlyRows.length > 0) {
            renderMonthlyChart(monthlyRows);
        } else if (monthlyChart) {
            monthlyChart.destroy();
            monthlyChart = null;
        }

        if (provinceRows.length > 0) {
            renderProvinceChart(provinceRows);
        } else if (provinceChart) {
            provinceChart.destroy();
            provinceChart = null;
        }

        renderRankingTable(rankingRows);

        showMessage(
            'Price analysis completed successfully.',
            'success'
        );

    } catch (error) {
        console.error('Price Analysis Error:', error);

        showMessage(
            error.message || 'An unexpected error occurred.',
            'error'
        );

    } finally {
        analyzeButton.disabled = false;
        analyzeButton.textContent = 'Analyze Prices';
    }
});
</script>

</body>
</html>
