
<?php
// Rwanda AgroConnect - Price Forecasting

require_once __DIR__ . '/../includes/session.php';
require_once __DIR__ . '/../includes/auth.php';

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

// Read the existing Python forecast output.
$projectRoot = dirname(__DIR__, 2);

$forecastFile = $projectRoot .
    '/python/outputs/bean_price_forecast_2027.csv';

$summaryFile = $projectRoot .
    '/python/outputs/bean_price_forecast_summary_2027.csv';

$forecastRows = [];
$summary = [];
$pageError = null;

// Load monthly forecast.
if (!is_readable($forecastFile)) {
    $pageError = 'The forecast data file is unavailable.';
} else {
    if (($handle = fopen($forecastFile, 'r')) !== false) {
        $headers = fgetcsv($handle);

        while (($row = fgetcsv($handle)) !== false) {
            if (count($row) >= 2) {
                $forecastRows[] = [
                    'PRICE_MONTH' => $row[0],
                    'PREDICTED_CLOSE_PRICE' => (float) $row[1]
                ];
            }
        }

        fclose($handle);
    } else {
        $pageError = 'Unable to read forecast data.';
    }
}

// Load forecast summary.
if (is_readable($summaryFile)) {
    if (($handle = fopen($summaryFile, 'r')) !== false) {
        $headers = fgetcsv($handle);

        while (($row = fgetcsv($handle)) !== false) {
            if (count($row) >= 3) {
                $summary[$row[0]] = [
                    'VALUE' => (float) $row[1],
                    'DETAIL' => $row[2]
                ];
            }
        }

        fclose($handle);
    }
}

// Prepare chart data.
$chartLabels = [];
$chartPrices = [];

foreach ($forecastRows as $forecast) {
    $date = DateTime::createFromFormat(
        'Y-m-d',
        $forecast['PRICE_MONTH']
    );

    if ($date !== false) {
        $chartLabels[] = $date->format('F Y');
        $chartPrices[] = $forecast['PREDICTED_CLOSE_PRICE'];
    }
}

function escapeForecastOutput($value)
{
    return htmlspecialchars(
        (string) $value,
        ENT_QUOTES,
        'UTF-8'
    );
}

function formatForecastPrice($value)
{
    return number_format((float) $value, 2);
}
?>

<!DOCTYPE html>
<html lang="en">

<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Price Forecasting | Rwanda AgroConnect</title>

    <link rel="stylesheet" href="../assets/css/style.css">

    <script src="https://cdn.jsdelivr.net/npm/chart.js"></script>

    <style>
        .forecast-container {
            max-width: 1200px;
            margin: 35px auto;
            padding: 20px;
        }

        .forecast-header {
            margin-bottom: 25px;
        }

        .forecast-header h1 {
            margin-bottom: 10px;
        }

        .forecast-card {
            background: #ffffff;
            padding: 25px;
            border-radius: 12px;
            margin-bottom: 25px;
            box-shadow: 0 3px 12px rgba(0, 0, 0, 0.07);
        }

        .forecast-summary {
            display: grid;
            grid-template-columns: repeat(
                auto-fit,
                minmax(200px, 1fr)
            );
            gap: 20px;
            margin-bottom: 25px;
        }

        .summary-card {
            background: #ffffff;
            padding: 22px;
            border-radius: 12px;
            box-shadow: 0 3px 12px rgba(0, 0, 0, 0.07);
            border-left: 5px solid #2e7d32;
        }

        .summary-card h3 {
            font-size: 15px;
            color: #666666;
            margin-bottom: 12px;
        }

        .summary-value {
            font-size: 25px;
            font-weight: 700;
            color: #245c2a;
        }

        .summary-detail {
            font-size: 13px;
            color: #777777;
            margin-top: 8px;
        }

        .forecast-chart {
            position: relative;
            width: 100%;
            min-height: 350px;
        }

        .forecast-table-wrapper {
            overflow-x: auto;
        }

        .forecast-table {
            width: 100%;
            border-collapse: collapse;
            margin-top: 15px;
        }

        .forecast-table th,
        .forecast-table td {
            padding: 13px;
            text-align: left;
            border-bottom: 1px solid #eeeeee;
        }

        .forecast-table th {
            background: #f3f6f3;
        }

        .forecast-note {
            background: #fff8e1;
            border-left: 5px solid #e0a000;
            padding: 18px;
            border-radius: 6px;
            color: #574500;
            line-height: 1.7;
        }

        .forecast-error {
            background: #ffe8e8;
            color: #a00000;
            padding: 14px;
            border-radius: 6px;
            margin-bottom: 20px;
        }

        .forecast-description {
            color: #666666;
            font-size: 14px;
            line-height: 1.6;
        }

        @media (max-width: 600px) {
            .forecast-container {
                padding: 12px;
            }

            .forecast-card {
                padding: 16px;
            }

            .summary-value {
                font-size: 21px;
            }
        }
    </style>
</head>

<body>

<div class="forecast-container">

    <div class="forecast-header">

        <?php
$dashboardUrl = match ($_SESSION['role']) {
    'FARMER' => 'dashboard.php',
    'AGRICULTURE_OFFICER' => 'officer_dashboard.php',
    'ADMINISTRATOR' => 'admin_dashboard.php',
    default => 'login.php'
};
?>

<a href="<?= htmlspecialchars($dashboardUrl) ?>">← Back to Dashboard</a>

        <h1>2027 Agricultural Price Forecast</h1>

        <p>
            Explore experimental predictions of monthly bean prices
            in Rwanda for 2027, based on historical agricultural
            market price data.
        </p>

    </div>

    <?php if ($pageError): ?>

        <div class="forecast-error">
            <?= escapeForecastOutput($pageError) ?>
        </div>

    <?php elseif (count($forecastRows) === 0): ?>

        <div class="forecast-error">
            No forecast records are currently available.
        </div>

    <?php else: ?>

        <div class="forecast-summary">

            <div class="summary-card">

                <h3>Average Predicted Price</h3>

                <div class="summary-value">
                    <?= formatForecastPrice(
                        $summary['Average Predicted Price']['VALUE'] ?? 996.91
                    ) ?>
                    RWF/kg
                </div>

                <div class="summary-detail">
                    2027 annual average
                </div>

            </div>

            <div class="summary-card">

                <h3>Highest Predicted Price</h3>

                <div class="summary-value">
                    <?= formatForecastPrice(
                        $summary['Highest Predicted Price']['VALUE'] ?? 1007.43
                    ) ?>
                    RWF/kg
                </div>

                <div class="summary-detail">
                    January 2027
                </div>

            </div>

            <div class="summary-card">

                <h3>Lowest Predicted Price</h3>

                <div class="summary-value">
                    <?= formatForecastPrice(
                        $summary['Lowest Predicted Price']['VALUE'] ?? 976.15
                    ) ?>
                    RWF/kg
                </div>

                <div class="summary-detail">
                    December 2027
                </div>

            </div>

        </div>

        <div class="forecast-card">

            <h2>Monthly Bean Price Forecast</h2>

            <p class="forecast-description">
                Predicted average closing prices for beans
                from January to December 2027.
            </p>

            <div class="forecast-chart">
                <canvas id="forecastChart"></canvas>
            </div>

        </div>

        <div class="forecast-card">

            <h2>Monthly Forecast Details</h2>

            <p class="forecast-description">
                The table below presents the predicted bean price
                for each month of 2027.
            </p>

            <div class="forecast-table-wrapper">

                <table class="forecast-table">

                    <thead>
                        <tr>
                            <th>Month</th>
                            <th>Predicted Price (RWF/kg)</th>
                        </tr>
                    </thead>

                    <tbody>

                        <?php foreach ($forecastRows as $forecast): ?>

                            <tr>

                                <td>
                                    <?php
                                    $date = DateTime::createFromFormat(
                                        'Y-m-d',
                                        $forecast['PRICE_MONTH']
                                    );

                                    echo $date
                                        ? escapeForecastOutput(
                                            $date->format('F Y')
                                        )
                                        : 'Unknown';
                                    ?>
                                </td>

                                <td>
                                    <?= formatForecastPrice(
                                        $forecast['PREDICTED_CLOSE_PRICE']
                                    ) ?>
                                </td>

                            </tr>

                        <?php endforeach; ?>

                    </tbody>

                </table>

            </div>

        </div>

        <div class="forecast-card">

            <h2>Understanding the Forecast</h2>

            <div class="forecast-note">

                <strong>Important limitation:</strong>

                <p>
                    These prices are experimental machine-learning
                    predictions generated from historical bean price
                    observations. They are not actual market prices
                    and should not be interpreted as guaranteed future
                    prices.
                </p>

                <p>
                    The selected Random Forest model achieved a
                    Mean Absolute Error (MAE) of approximately
                    119.11 RWF/kg and an R² score of 0.0218 during
                    evaluation. This indicates limited predictive
                    accuracy. Actual prices may differ significantly
                    from these estimates.
                </p>

                <p>
                    Farmers should use these forecasts as supplementary
                    planning information alongside current market
                    conditions and other relevant information.
                </p>

            </div>

        </div>

    <?php endif; ?>

</div>

<?php if (!$pageError && count($forecastRows) > 0): ?>

<script>
const forecastLabels = <?= json_encode(
    $chartLabels,
    JSON_INVALID_UTF8_SUBSTITUTE
) ?>;

const forecastPrices = <?= json_encode(
    $chartPrices,
    JSON_INVALID_UTF8_SUBSTITUTE
) ?>;

const chartElement = document.getElementById('forecastChart');

new Chart(chartElement, {
    type: 'line',

    data: {
        labels: forecastLabels,

        datasets: [{
            label: 'Predicted Bean Price (RWF/kg)',
            data: forecastPrices,
            borderColor: '#2e7d32',
            backgroundColor: 'rgba(46, 125, 50, 0.12)',
            borderWidth: 3,
            fill: true,
            tension: 0.3,
            pointRadius: 5,
            pointHoverRadius: 7
        }]
    },

    options: {
        responsive: true,
        maintainAspectRatio: false,

        plugins: {
            legend: {
                display: true
            },

            tooltip: {
                callbacks: {
                    label: function(context) {
                        return 'Predicted Price: ' +
                            Number(context.raw).toFixed(2) +
                            ' RWF/kg';
                    }
                }
            }
        },

        scales: {
            y: {
                beginAtZero: false,

                title: {
                    display: true,
                    text: 'Price (RWF/kg)'
                }
            },

            x: {
                title: {
                    display: true,
                    text: 'Forecast Month'
                }
            }
        }
    }
});
</script>

<?php endif; ?>

</body>
</html>
