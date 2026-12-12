<?php
session_start();
if (!isset($_SESSION['user_id'])) {
    header("Location: login_form.php");
    exit();
}
require 'connection.php';

// Run Python script to refresh chart PNGs 
$scriptPath = __DIR__ . DIRECTORY_SEPARATOR . "chart.py";
$pythonOutput = "";
if (file_exists($scriptPath)) {
    $pythonOutput = shell_exec("python " . escapeshellarg($scriptPath) . " 2>&1");
}

//  Fetch quick summary totals directly from Oracle for KPI cards
$totalRevenue = 0;
$totalSales   = 0;
$totalBikes   = 0;

$sqlSummary = "
    SELECT 
        (SELECT NVL(SUM(sale_price), 0) FROM sales WHERE UPPER(sale_status) = 'COMPLETED') AS total_rev,
        (SELECT COUNT(*) FROM sales) AS total_sales,
        (SELECT COUNT(*) FROM motorcycles) AS total_bikes
    FROM dual
";
$stmt = oci_parse($conn, $sqlSummary);
oci_execute($stmt);
if ($row = oci_fetch_assoc($stmt)) {
    $totalRevenue = (float)$row['TOTAL_REV'];
    $totalSales   = (int)$row['TOTAL_SALES'];
    $totalBikes   = (int)$row['TOTAL_BIKES'];
}
oci_free_statement($stmt);
oci_close($conn);

// Cache-buster timestamp so browser always shows the newest PNG image
$version = time();
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Sales & Listings Analytics - Mecheop</title>
    <style>
        body {
            font-family: Arial, sans-serif;
            background-color: #f4f6f9;
            margin: 0;
            padding: 25px;
            color: #1e293b;
        }
        .header-bar {
            display: flex;
            flex-wrap: wrap;
            justify-content: space-between;
            align-items: center;
            margin-bottom: 20px;
            gap: 10px;
        }
        h2 {
            margin: 0;
            color: #0b2626;
        }
        .btn-group {
            display: flex;
            gap: 10px;
        }
        .btn {
            padding: 10px 18px;
            border-radius: 5px;
            text-decoration: none;
            font-weight: bold;
            font-size: 14px;
            color: #ffffff;
        }
        .btn-refresh {
            background-color: #0b7577;
        }
        .btn-refresh:hover {
            background-color: #0b3332;
        }
        .btn-back {
            background-color: #2ecc3b;
        }
        .btn-back:hover {
            background-color: #25a830;
        }
        .kpi-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
            gap: 15px;
            margin-bottom: 22px;
        }
        .kpi-card {
            background: #ffffff;
            padding: 18px 20px;
            border-radius: 8px;
            border-left: 5px solid #2ecc3b;
            box-shadow: 0 2px 8px rgba(0, 0, 0, 0.08);
        }
        .kpi-card span {
            display: block;
            font-size: 13px;
            color: #64748b;
            font-weight: bold;
            text-transform: uppercase;
        }
        .kpi-card strong {
            display: block;
            font-size: 24px;
            color: #0b2626;
            margin-top: 6px;
        }
        .charts-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(420px, 1fr));
            gap: 20px;
        }
        .chart-card {
            background: #ffffff;
            padding: 20px;
            border-radius: 8px;
            box-shadow: 0 2px 8px rgba(0, 0, 0, 0.08);
        }
        .chart-card h3 {
            margin-top: 0;
            color: #0b2626;
            font-size: 16px;
            border-bottom: 2px solid #e2e8f0;
            padding-bottom: 10px;
        }
        .chart-card img {
            width: 100%;
            height: auto;
            display: block;
            border-radius: 4px;
        }
        .error-note {
            background: #fef3c7;
            color: #92400e;
            padding: 12px;
            border-radius: 5px;
            font-size: 13px;
            margin-top: 10px;
        }
    </style>
</head>
<body>

    <div class="header-bar">
        <h2>Sales & Listings Analytics</h2>
        <div class="btn-group">
            <a href="analytics.php" class="btn btn-refresh">Refresh Charts</a>
            <a href="index.php" class="btn btn-back">Back to Home</a>
        </div>
    </div>

    <!-- Summary KPI Cards -->
    <div class="kpi-grid">
        <div class="kpi-card">
            <span>Completed Sales Revenue</span>
            <strong><?= number_format($totalRevenue, 2) ?> INR</strong>
        </div>
        <div class="kpi-card">
            <span>Total Sales Recorded</span>
            <strong><?= $totalSales ?></strong>
        </div>
        <div class="kpi-card">
            <span>Motorcycles in Inventory</span>
            <strong><?= $totalBikes ?></strong>
        </div>
    </div>

    <!-- Python-Generated Charts -->
    <div class="charts-grid">
        <div class="chart-card">
            <h3>Total Sales Revenue by Brand (INR)</h3>
            <?php if (file_exists(__DIR__ . "/brand_revenue.png")): ?>
                <img src="brand_revenue.png?v=<?= $version ?>" alt="Total Sales Revenue by Brand">
            <?php else: ?>
                <div class="error-note">
                    Chart image not found now. Make sure <strong>charts.py</strong> has your Oracle password and Python has <code>oracledb</code> and <code>matplotlib</code> installed.<br>
                    <small><?= htmlspecialchars($pythonOutput) ?></small>
                </div>
            <?php endif; ?>
        </div>

        <div class="chart-card">
            <h3>Listings by Status</h3>
            <?php if (file_exists(__DIR__ . "/listing_status.png")): ?>
                <img src="listing_status.png?v=<?= $version ?>" alt="Listings by Status">
            <?php else: ?>
                <div class="error-note">
                    Chart image not found yet. Run <code>python chart.py</code> once in Command Prompt to test.
                </div>
            <?php endif; ?>
        </div>
    </div>

</body>
</html>
