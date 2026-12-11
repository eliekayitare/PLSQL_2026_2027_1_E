<?php

// ==========================================
// RWANDA AGROCONNECT - OFFICER DASHBOARD
// ==========================================

require_once __DIR__ . '/../includes/auth.php';
require_once __DIR__ . '/../config/database.php';

requireRole('AGRICULTURE_OFFICER');

$user = currentUser();

oci_close($conn);

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Agriculture Officer Dashboard | Rwanda AgroConnect</title>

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

                <a href="logout.php">Logout</a>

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
                Agriculture Officer Dashboard
            </p>

            <h2>Market Monitoring and Agricultural Support</h2>

<p>
    Access agricultural market information, analyze price trends,
    explore forecasts, and receive AI-powered farming assistance.
</p>



    <div class="feature-card">
        <h3>Price Analysis</h3>
        <p>Analyze historical prices and identify market trends.</p>
        <a href="price_analysis.php" class="btn btn-primary">
            Explore Price Analysis
        </a>
    </div>

    <div class="feature-card">
        <h3>Price Forecasting</h3>
        <p>Explore experimental agricultural price forecasts.</p>
        <a href="price_forecast.php" class="btn btn-primary">
            Explore Forecasts
        </a>
    </div>

    <div class="feature-card">
        <h3>AI Agricultural Assistant</h3>
        <p>Get agricultural information and practical farming advice.</p>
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
        </p>

    </div>

</footer>

</body>

</html>