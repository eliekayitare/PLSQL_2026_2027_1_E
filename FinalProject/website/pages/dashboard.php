<?php

// ==========================================
// RWANDA AGROCONNECT - FARMER DASHBOARD
// ==========================================

require_once __DIR__ . '/../includes/auth.php';
require_once __DIR__ . '/../config/database.php';

requireRole('FARMER');

$user = currentUser();


// ==========================================
// FETCH DASHBOARD STATISTICS
// ==========================================

function getDashboardCount($conn, $sql): int
{
    $statement = oci_parse($conn, $sql);

    if (!$statement || !oci_execute($statement)) {
        error_log('Dashboard query failed: ' . oci_error($conn)['message']);
        return 0;
    }

    $row = oci_fetch_assoc($statement);

    oci_free_statement($statement);

    return (int) ($row['TOTAL'] ?? 0);
}


$totalMarkets = getDashboardCount(
    $conn,
    "SELECT COUNT(*) AS TOTAL FROM AGRO_MARKETS"
);

$totalProducts = getDashboardCount(
    $conn,
    "SELECT COUNT(*) AS TOTAL FROM AGRO_PRODUCTS"
);

$totalPrices = getDashboardCount(
    $conn,
    "SELECT COUNT(*) AS TOTAL FROM AGRO_MARKET_PRICES"
);

oci_close($conn);

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Farmer Dashboard | Rwanda AgroConnect</title>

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

                <a href="../index.php">
                    Home
                </a>

               <span>
                    Farmer Dashboard
                </span>

                <a href="logout.php">
                     Logout
                </a>

            </div>

        </nav>

    </div>

</header>


<main>

    <section class="section">

        <div class="container">

            <h1>
                Welcome, <?php echo htmlspecialchars($user['full_name'], ENT_QUOTES, 'UTF-8'); ?>!
            </h1>

            <p class="section-description">
                Your agricultural market intelligence dashboard.
                Explore market information and make informed selling decisions.
            </p>


            <!-- DASHBOARD STATISTICS -->

            <div class="stats-grid">

                <div class="stat-card">

                    <div class="stat-icon">
                        🏪
                    </div>

                    <h3>Available Markets</h3>

                    <div class="number">
                        <?php echo number_format($totalMarkets); ?>
                    </div>

                </div>


                <div class="stat-card">

                    <div class="stat-icon">
                        🌱
                    </div>

                    <h3>Agricultural Products</h3>

                    <div class="number">
                        <?php echo number_format($totalProducts); ?>
                    </div>

                </div>


                <div class="stat-card">

                    <div class="stat-icon">
                        📊
                    </div>

                    <h3>Historical Price Records</h3>

                    <div class="number">
                        <?php echo number_format($totalPrices); ?>
                    </div>

                </div>

            </div>


            <!-- FARMER FEATURES -->

            <div class="section-header">

                <h2>Explore AgroConnect</h2>

                <p>
                    Tools designed to support better agricultural decisions.
                </p>

            </div>

        <div class="feature-card">

                 <h3>Market Intelligence</h3>

            <p>
        Explore agricultural markets and compare historical
        prices across different markets in Rwanda.
             </p>

             <a href="market_intelligence.php" class="btn btn-primary">
        Explore Markets
                 </a>

            </div>


               <div class="feature-card">


    <div class="feature-card">

    <h3>Price Analysis</h3>

    <p>
        Understand historical agricultural prices
        and explore market price trends.
    </p>

    <a href="price_analysis.php" class="btn btn-primary">
        Explore Price Analysis
    </a>

             </div>



                <div class="feature-card">

                    <h3>Price Forecasting</h3>

                    <p>
                        Explore experimental agricultural price
                        forecasts to support planning.
                    </p>

                    <a href="price_forecast.php" class="btn btn-primary">
    Explore Price Forecasting
</a>

                </div>


                <div class="feature-card">

    <h3>AI Agricultural Assistant</h3>

    <p>
        Get agricultural market information and
        practical farming advice through an AI-powered assistant.
    </p>

    <a href="ai_assistant.php" class="btn btn-primary">
        Ask AI Assistant
    </a>

</div>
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

</body>

</html>