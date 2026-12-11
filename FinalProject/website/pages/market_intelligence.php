<?php

// ==========================================
// RWANDA AGROCONNECT - MARKET INTELLIGENCE
// ==========================================

require_once __DIR__ . '/../includes/auth.php';
require_once __DIR__ . '/../config/database.php';

requireRole('FARMER');


// ==========================================
// GENERATE CSRF TOKEN
// ==========================================

if (empty($_SESSION['csrf_token'])) {
    $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
}


// ==========================================
// FETCH PRODUCTS
// ==========================================

$products = [];

$productSql = "
    SELECT PRODUCT_ID, PRODUCT_NAME
    FROM AGRO_PRODUCTS
    ORDER BY PRODUCT_NAME
";

$productStatement = oci_parse($conn, $productSql);

if (!$productStatement || !oci_execute($productStatement)) {
    error_log('Unable to load AgroConnect products.');
    http_response_code(500);
    exit('Unable to load agricultural products.');
}

while ($row = oci_fetch_assoc($productStatement)) {
    $products[] = $row;
}

oci_free_statement($productStatement);


// ==========================================
// FETCH AVAILABLE DISTRICTS
// ==========================================

$districts = [];

$districtSql = "
    SELECT DISTINCT DISTRICT
    FROM AGRO_MARKETS
    WHERE IS_NATIONAL_AGGREGATE = 'N'
      AND DISTRICT IS NOT NULL
    ORDER BY DISTRICT
";

$districtStatement = oci_parse($conn, $districtSql);

if (!$districtStatement || !oci_execute($districtStatement)) {
    error_log('Unable to load market districts.');
    http_response_code(500);
    exit('Unable to load market districts.');
}

while ($row = oci_fetch_assoc($districtStatement)) {
    $districts[] = $row['DISTRICT'];
}

oci_free_statement($districtStatement);


// ==========================================
// GET LATEST AVAILABLE PRICE DATE
// ==========================================

$dateSql = "
    SELECT TO_CHAR(MAX(PRICE_DATE), 'YYYY-MM-DD') AS LATEST_DATE
    FROM AGRO_MARKET_PRICES
";

$dateStatement = oci_parse($conn, $dateSql);

if (!$dateStatement || !oci_execute($dateStatement)) {
    error_log('Unable to retrieve latest market price date.');
    http_response_code(500);
    exit('Unable to retrieve market price dates.');
}

$dateRow = oci_fetch_assoc($dateStatement);

$latestDate = $dateRow['LATEST_DATE'] ?? '2026-11-01';

oci_free_statement($dateStatement);

oci_close($conn);


// ==========================================
// USER INFORMATION
// ==========================================

$user = currentUser();

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Market Intelligence | Rwanda AgroConnect</title>

    <link rel="stylesheet" href="../assets/css/style.css">

</head>

<body>

<header class="header">

    <div class="container">

        <nav class="navbar">

            <a href="../index.php" class="logo">
                Rwanda AgroConnect
            </a>

            <div class="nav-links">

                <a href="../index.php">Home</a>

                <a href="dashboard.php">Dashboard</a>

                <a href="logout.php">Logout</a>

            </div>

        </nav>

    </div>

</header>


<main>

    <section class="section">

        <div class="container">

            <h1>Market Intelligence</h1>

            <p class="section-description">
                Compare historical agricultural prices across
                Rwandan markets to support informed selling decisions.
            </p>


            <!-- MARKET COMPARISON FORM -->

            <div class="feature-card">

                <h2>Compare Agricultural Markets</h2>

                <p>
                    Select a product, your origin district and
                    the historical period you want to examine.
                </p>

                <form id="comparisonForm">

                    <input
                        type="hidden"
                        id="csrf_token"
                        value="<?php echo htmlspecialchars($_SESSION['csrf_token'], ENT_QUOTES, 'UTF-8'); ?>"
                    >


                    <div class="form-group">

                        <label for="product_id">
                            Agricultural Product
                        </label>

                        <select
                            id="product_id"
                            name="product_id"
                            required
                        >

                            <option value="">
                                Select a product
                            </option>

                            <?php foreach ($products as $product): ?>

                                <option value="<?php echo (int) $product['PRODUCT_ID']; ?>">

                                    <?php echo htmlspecialchars(
                                        $product['PRODUCT_NAME'],
                                        ENT_QUOTES,
                                        'UTF-8'
                                    ); ?>

                                </option>

                            <?php endforeach; ?>

                        </select>

                    </div>


                    <div class="form-group">

                        <label for="origin_district">
                            Your Origin District
                        </label>

                        <select
                            id="origin_district"
                            name="origin_district"
                            required
                        >

                            <option value="">
                                Select your district
                            </option>

                            <?php foreach ($districts as $district): ?>

                                <option value="<?php echo htmlspecialchars(
                                    $district,
                                    ENT_QUOTES,
                                    'UTF-8'
                                ); ?>">

                                    <?php echo htmlspecialchars(
                                        $district,
                                        ENT_QUOTES,
                                        'UTF-8'
                                    ); ?>

                                </option>

                            <?php endforeach; ?>

                        </select>

                    </div>


                    <div class="form-group">

                        <label for="from_date">
                            Start Date
                        </label>

                        <input
                            type="date"
                            id="from_date"
                            name="from_date"
                            value="2007-01-01"
                            max="<?php echo htmlspecialchars($latestDate, ENT_QUOTES, 'UTF-8'); ?>"
                            required
                        >

                    </div>


                    <div class="form-group">

                        <label for="to_date">
                            End Date
                        </label>

                        <input
                            type="date"
                            id="to_date"
                            name="to_date"
                            value="<?php echo htmlspecialchars($latestDate, ENT_QUOTES, 'UTF-8'); ?>"
                            max="<?php echo htmlspecialchars($latestDate, ENT_QUOTES, 'UTF-8'); ?>"
                            required
                        >

                    </div>


                    <input
                        type="hidden"
                        name="as_of_date"
                        value="<?php echo htmlspecialchars($latestDate, ENT_QUOTES, 'UTF-8'); ?>"
                    >


                    <button
                        type="submit"
                        class="btn btn-primary"
                        id="compareButton"
                    >
                        Compare Markets
                    </button>

                </form>

            </div>


            <!-- RESULTS MESSAGE -->

            <div id="resultMessage" role="status" aria-live="polite"></div>


            <!-- COMPARISON RESULTS -->

            <div id="comparisonResults" style="display:none; margin-top:35px;">

                <h2>Market Comparison Results</h2>

                <p id="marketCount"></p>

                <div style="overflow-x:auto;">

                    <table class="market-results">

                        <thead>

                            <tr>

                                <th>Market</th>

                                <th>District</th>

                                <th>Province</th>

                                <th>Average Price (RWF/kg)</th>

                                <th>Transport Cost (RWF/kg)</th>

                            </tr>

                        </thead>

                        <tbody id="marketResultsBody"></tbody>

                    </table>

                </div>

                <p>
                    <strong>Note:</strong>
                    Prices are historical averages for the selected period.
                    They are not guaranteed current market prices.
                    Transport costs are displayed only when available.
                </p>

            </div>

        </div>

    </section>

</main>


<footer class="footer">

    <div class="container">

        <p>
            &copy; <?php echo date('Y'); ?> Rwanda AgroConnect.
            Supporting informed agricultural decisions.
        </p>

    </div>

</footer>


<script>

// ==========================================
// MARKET COMPARISON FORM
// ==========================================

const comparisonForm = document.getElementById('comparisonForm');

const compareButton = document.getElementById('compareButton');

const resultMessage = document.getElementById('resultMessage');

const comparisonResults = document.getElementById('comparisonResults');

const marketResultsBody = document.getElementById('marketResultsBody');

const marketCount = document.getElementById('marketCount');

const csrfToken = document.getElementById('csrf_token').value;


comparisonForm.addEventListener('submit', async function(event) {

    event.preventDefault();

    resultMessage.textContent = '';

    comparisonResults.style.display = 'none';

    marketResultsBody.replaceChildren();

    const formData = new FormData(comparisonForm);

    const fromDate = formData.get('from_date');

    const toDate = formData.get('to_date');


    if (fromDate > toDate) {

        resultMessage.textContent =
            'Start date cannot be after end date.';

        return;

    }


    compareButton.disabled = true;

    compareButton.textContent = 'Comparing Markets...';

    resultMessage.textContent = 'Retrieving market information...';


    try {

        const response = await fetch('../api/compare_markets.php', {

            method: 'POST',

            headers: {
                'X-CSRF-TOKEN': csrfToken
            },

            body: formData

        });


        const data = await response.json();


        if (!response.ok || !data.success) {

            throw new Error(
                data.message || 'Market comparison failed.'
            );

        }


        resultMessage.textContent = '';

        comparisonResults.style.display = 'block';

        marketCount.textContent =
            data.total_markets + ' markets found.';


        if (data.markets.length === 0) {

            marketCount.textContent =
                'No markets have price records for this product and period.';

        }


        data.markets.forEach(function(market) {

            const row = document.createElement('tr');


            function addCell(value) {

                const cell = document.createElement('td');

                cell.textContent = value;

                row.appendChild(cell);

            }


            const averagePrice = market.average_price !== null

                ? Number(market.average_price).toLocaleString(
                    undefined,
                    {
                        minimumFractionDigits: 2,
                        maximumFractionDigits: 2
                    }
                )

                : 'Not available';


            const transportCost = market.transport_cost_per_kg !== null

                ? Number(market.transport_cost_per_kg).toLocaleString(
                    undefined,
                    {
                        minimumFractionDigits: 2,
                        maximumFractionDigits: 2
                    }
                )

                : 'Not available';


            addCell(market.market_name);

            addCell(market.district);

            addCell(market.province);

            addCell(averagePrice);

            addCell(transportCost);


            marketResultsBody.appendChild(row);

        });


    } catch (error) {

        resultMessage.textContent = error.message;

    } finally {

        compareButton.disabled = false;

        compareButton.textContent = 'Compare Markets';

    }

});

</script>

</body>

</html>