<?php
require_once __DIR__ . '/includes/auth.php';
require_once __DIR__ . '/config/database.php';


// ==========================================
// RETRIEVE PLATFORM STATISTICS
// ==========================================

function getCount($conn, $sql)
{
    $statement = oci_parse($conn, $sql);

    if (!$statement) {
        error_log('Statistics query preparation failed: ' . oci_error($conn)['message']);
        return 'Unavailable';
    }

    if (!oci_execute($statement)) {
        error_log('Statistics query failed: ' . oci_error($statement)['message']);

        oci_free_statement($statement);

        return 'Unavailable';
    }

    $row = oci_fetch_assoc($statement);

    oci_free_statement($statement);

    if (!$row) {
        return 'Unavailable';
    }

    return number_format((int) $row['TOTAL']);
}


// Retrieve statistics from Oracle

$totalMarkets = getCount(
    $conn,
    "SELECT COUNT(*) AS TOTAL FROM AGRO_MARKETS"
);

$totalProducts = getCount(
    $conn,
    "SELECT COUNT(*) AS TOTAL FROM AGRO_PRODUCTS"
);

$totalPrices = getCount(
    $conn,
    "SELECT COUNT(*) AS TOTAL FROM AGRO_MARKET_PRICES"
);


// Close Oracle connection

oci_close($conn);

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Rwanda AgroConnect | Agricultural Market Intelligence</title>

    <link rel="stylesheet" href="assets/css/style.css">

</head>

<body>


<!-- ========================================== -->
<!-- NAVIGATION -->
<!-- ========================================== -->

<header class="navbar">

    <div class="container navbar-content">

        <a href="index.php" class="logo">
            Rwanda AgroConnect
        </a>

        <nav>

    <ul class="nav-links">

        <li>
            <a href="index.php">Home</a>
        </li>

        <li>
            <a href="#about">About</a>
        </li>

        <li>
            <a href="#features">Features</a>
        </li>

        <li>
            <a href="#statistics">Market Data</a>
        </li>

        <?php if (isLoggedIn()): ?>

            <?php
            $dashboard = match ($_SESSION['role'] ?? '') {
                'FARMER' => 'pages/dashboard.php',
                'AGRICULTURE_OFFICER' => 'pages/officer_dashboard.php',
                'ADMINISTRATOR' => 'pages/admin_dashboard.php',
                default => 'index.php'
            };
            ?>

            <li>
                <a href="<?php echo $dashboard; ?>" class="btn btn-primary">
                    Dashboard
                </a>
            </li>

            <li>
                <a href="pages/logout.php">
                    Logout
                </a>
            </li>

        <?php else: ?>

            <li>
                <a href="pages/register.php">
                    Register
                </a>
            </li>

            <li>
                <a href="pages/login.php" class="btn btn-primary">
                    Login
                </a>
            </li>

        <?php endif; ?>

    </ul>

</nav>

    </div>

</header>


<!-- ========================================== -->
<!-- HERO SECTION -->
<!-- ========================================== -->

<section class="hero">

    <div class="container">

        <div class="hero-content">

            <h1>
                Smarter Agricultural Decisions for
                <span class="highlight">Rwandan Farmers</span>
            </h1>

            <p>
                Rwanda AgroConnect helps farmers explore agricultural
                markets, understand historical price trends, compare
                market opportunities and make informed selling decisions.
            </p>

            <div class="hero-buttons">

                <a href="pages/login.php" class="btn btn-primary">
                    Get Started
                </a>

                <a href="#about" class="btn btn-outline">
                    Learn More
                </a>

            </div>

        </div>

    </div>

</section>


<!-- ========================================== -->
<!-- ABOUT SECTION -->
<!-- ========================================== -->

<section class="section" id="about">

    <div class="container">

        <h2 class="section-title">
            About Rwanda AgroConnect
        </h2>

        <p class="section-description">

            Agricultural market intelligence and decision support
            designed to help farmers make better-informed decisions.

            By providing access to market information, historical
            agricultural prices and analytical insights, the platform
            helps reduce information gaps between farmers and markets.

        </p>

    </div>

</section>


<!-- ========================================== -->
<!-- STATISTICS SECTION -->
<!-- ========================================== -->

<section class="section" id="statistics">

    <div class="container">

        <h2 class="section-title">
            Our Market Data at a Glance
        </h2>

        <p class="section-description">
            Explore the agricultural data available in our platform.
        </p>

        <div class="stats-grid">


            <!-- REGISTERED MARKETS -->

            <div class="stat-card">

                <div class="stat-icon">

                    <svg viewBox="0 0 24 24"
                         fill="none"
                         stroke="currentColor"
                         stroke-width="2"
                         stroke-linecap="round"
                         stroke-linejoin="round">

                        <path d="M3 10h18"/>

                        <path d="M5 10V20H19V10"/>

                        <path d="M3 10L5 4H19L21 10"/>

                        <path d="M9 20V14H15V20"/>

                    </svg>

                </div>

                <h3>
                    Registered Markets
                </h3>

                <div class="number">
                    <?php echo htmlspecialchars($totalMarkets); ?>
                </div>

            </div>


            <!-- AGRICULTURAL PRODUCTS -->

            <div class="stat-card">

                <div class="stat-icon">

                    <svg viewBox="0 0 24 24"
                         fill="none"
                         stroke="currentColor"
                         stroke-width="2"
                         stroke-linecap="round"
                         stroke-linejoin="round">

                        <path d="M12 22V12"/>

                        <path d="M12 12C12 6 7 3 3 3C3 9 6 13 12 12Z"/>

                        <path d="M12 12C12 6 17 3 21 3C21 9 18 13 12 12Z"/>

                        <path d="M5 22H19"/>

                    </svg>

                </div>

                <h3>
                    Agricultural Products
                </h3>

                <div class="number">
                    <?php echo htmlspecialchars($totalProducts); ?>
                </div>

            </div>


            <!-- MARKET PRICE RECORDS -->

            <div class="stat-card">

                <div class="stat-icon">

                    <svg viewBox="0 0 24 24"
                         fill="none"
                         stroke="currentColor"
                         stroke-width="2"
                         stroke-linecap="round"
                         stroke-linejoin="round">

                        <path d="M3 3V21H21"/>

                        <path d="M7 14L12 9L16 13L22 6"/>

                        <path d="M17 6H22V11"/>

                    </svg>

                </div>

                <h3>
                    Market Price Records
                </h3>

                <div class="number">
                    <?php echo htmlspecialchars($totalPrices); ?>
                </div>

            </div>


        </div>

    </div>

</section>


<!-- ========================================== -->
<!-- FEATURES SECTION -->
<!-- ========================================== -->

<section class="section" id="features">

    <div class="container">

        <h2 class="section-title">
            What Rwanda AgroConnect Offers
        </h2>

        <p class="section-description">
            Tools and insights to support agricultural market decisions.
        </p>

        <div class="features-grid">


            <!-- MARKET INTELLIGENCE -->

            <div class="feature-card">

                <h3>
                    Market Intelligence
                </h3>

                <p>
                    Explore agricultural market information and
                    compare historical prices across different markets.
                </p>

            </div>


            <!-- PRICE ANALYSIS -->

            <div class="feature-card">

                <h3>
                    Price Analysis and Forecasting
                </h3>

                <p>
                    Understand historical price movements and explore
                    experimental machine-learning price forecasts.
                </p>

            </div>


            <!-- AI ASSISTANT -->

            <div class="feature-card">

                <h3>
                    AI Agricultural Assistant
                </h3>

                <p>
                    Get assistance understanding agricultural market
                    information through an AI-powered assistant.
                </p>

            </div>


        </div>

    </div>

</section>


<!-- ========================================== -->
<!-- FOOTER -->
<!-- ========================================== -->

<footer class="footer">

    <div class="container">

        <p>

            &copy; <?php echo date('Y'); ?> Rwanda AgroConnect.

            Agricultural Market Intelligence and Decision Support System.

        </p>

    </div>

</footer>


</body>

</html>