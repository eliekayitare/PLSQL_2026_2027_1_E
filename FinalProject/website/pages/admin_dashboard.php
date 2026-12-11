<?php

// ==========================================
// RWANDA AGROCONNECT - ADMIN DASHBOARD
// ==========================================

require_once __DIR__ . '/../includes/auth.php';
require_once __DIR__ . '/../config/database.php';

requireRole('ADMINISTRATOR');

$user = currentUser();


// ==========================================
// FETCH SYSTEM STATISTICS
// ==========================================

function getAdminCount($conn, $sql): int
{
    $statement = oci_parse($conn, $sql);

    if (!$statement || !oci_execute($statement)) {
        error_log('Admin dashboard query failed.');
        return 0;
    }

    $row = oci_fetch_assoc($statement);

    oci_free_statement($statement);

    return (int) ($row['TOTAL'] ?? 0);
}

$totalUsers = getAdminCount(
    $conn,
    "SELECT COUNT(*) AS TOTAL FROM AGRO_USERS"
);

$totalMarkets = getAdminCount(
    $conn,
    "SELECT COUNT(*) AS TOTAL FROM AGRO_MARKETS"
);

$totalPrices = getAdminCount(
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

    <title>Administrator Dashboard | Rwanda AgroConnect</title>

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
                Administrator Dashboard
            </p>


            <h2>System Overview</h2>

            <div class="stats-grid">

                <div class="stat-card">

                    <div class="stat-icon">👥</div>

                    <h3>Registered Users</h3>

                    <div class="number">
                        <?php echo number_format($totalUsers); ?>
                    </div>

                </div>


                <div class="stat-card">

                    <div class="stat-icon">🏪</div>

                    <h3>Available Markets</h3>

                    <div class="number">
                        <?php echo number_format($totalMarkets); ?>
                    </div>

                </div>


                <div class="stat-card">

                    <div class="stat-icon">📊</div>

                    <h3>Price Records</h3>

                    <div class="number">
                        <?php echo number_format($totalPrices); ?>
                    </div>

                </div>

            </div>


            <h2>System Administration</h2>

<p>
    Monitor agricultural market information and access
    the main Rwanda AgroConnect features.
</p>

<div class="features-grid">



    <div class="feature-card">
        <h3>Price Analysis</h3>
        <p>Analyze historical agricultural prices and trends.</p>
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
        <div class="feature-card">

    <h3>User Management</h3>

    <p>
        View registered users and manage
        Agriculture Officer permissions.
    </p>

    <a href="manage_users.php" class="btn btn-primary">
        Manage Users
    </a>

</div>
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
