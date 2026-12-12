<?php
session_start();
if (!isset($_SESSION['user_id'])) {
    header("Location: login_form.php");
    exit();
}
require 'connection.php';
$msg = "";

// 1. Handle form submission
if ($_SERVER["REQUEST_METHOD"] === "POST") {
    $model_id           = (int)($_POST['MODEL_ID'] ?? 0);
    $seller_id          = ($_POST['SELLER_ID'] !== '') ? (int)$_POST['SELLER_ID'] : null;
    $manufacture_year   = ($_POST['MANUFACTURE_YEAR'] !== '') ? (int)$_POST['MANUFACTURE_YEAR'] : null;
    $registration_year  = ($_POST['REGISTRATION_YEAR'] !== '') ? (int)$_POST['REGISTRATION_YEAR'] : null;
    $engine_capacity_cc = ($_POST['ENGINE_CAPACITY_CC'] !== '') ? (int)$_POST['ENGINE_CAPACITY_CC'] : null;
    $mileage_km_per_l   = ($_POST['MILEAGE_KM_PER_L'] !== '') ? (float)$_POST['MILEAGE_KM_PER_L'] : null;
    $fuel_type          = $_POST['FUEL_TYPE'] ?? null;
    $owner_type         = $_POST['OWNER_TYPE'] ?? null;
    $insurance_status   = $_POST['INSURANCE_STATUS'] ?? null;
    $seller_type        = $_POST['SELLER_TYPE'] ?? null;
    $buying_price       = (float)($_POST['BUYING_PRICE'] ?? 0);
    $resale_price       = (float)($_POST['RESALE_PRICE'] ?? 0);

    $sql = "INSERT INTO motorcycles (
                model_id, seller_id, manufacture_year, registration_year,
                engine_capacity_cc, mileage_km_per_l, fuel_type, owner_type,
                insurance_status, seller_type, buying_price, resale_price
            ) VALUES (
                :model_id, :seller_id, :manufacture_year, :registration_year,
                :engine_capacity_cc, :mileage_km_per_l, :fuel_type, :owner_type,
                :insurance_status, :seller_type, :buying_price, :resale_price
            )";

    $stmt = oci_parse($conn, $sql);
    oci_bind_by_name($stmt, ":model_id", $model_id);
    oci_bind_by_name($stmt, ":seller_id", $seller_id);
    oci_bind_by_name($stmt, ":manufacture_year", $manufacture_year);
    oci_bind_by_name($stmt, ":registration_year", $registration_year);
    oci_bind_by_name($stmt, ":engine_capacity_cc", $engine_capacity_cc);
    oci_bind_by_name($stmt, ":mileage_km_per_l", $mileage_km_per_l);
    oci_bind_by_name($stmt, ":fuel_type", $fuel_type);
    oci_bind_by_name($stmt, ":owner_type", $owner_type);
    oci_bind_by_name($stmt, ":insurance_status", $insurance_status);
    oci_bind_by_name($stmt, ":seller_type", $seller_type);
    oci_bind_by_name($stmt, ":buying_price", $buying_price);
    oci_bind_by_name($stmt, ":resale_price", $resale_price);

    if (@oci_execute($stmt)) {
        oci_commit($conn);
        $msg = "Motorcycle saved successfully!";
    } else {
        $e = oci_error($stmt);
        $msg = "Error: " . htmlentities($e['message']);
    }

    oci_free_statement($stmt);
}

// 2. Fetch available Models with Brand names for dropdown
$models = [];
$sqlModels = "
    SELECT m.model_id, b.brand_name, m.model_name
    FROM models m
    JOIN brands b ON m.brand_id = b.brand_id
    ORDER BY b.brand_name ASC, m.model_name ASC
";
$stmtModels = oci_parse($conn, $sqlModels);
oci_execute($stmtModels);
while ($row = oci_fetch_assoc($stmtModels)) {
    $models[] = $row;
}
oci_free_statement($stmtModels);

// 3. Fetch Sellers (ROLE_ID = 2) for dropdown
$sellers = [];
$sqlSellers = "
    SELECT user_id, full_name
    FROM users
    WHERE role_id = 2
    ORDER BY full_name ASC
";
$stmtSellers = oci_parse($conn, $sqlSellers);
oci_execute($stmtSellers);
while ($row = oci_fetch_assoc($stmtSellers)) {
    $sellers[] = $row;
}
oci_free_statement($stmtSellers);

oci_close($conn);
?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>Add Motorcycle - Mecheop</title>
    <style>
        body { font-family: Arial, sans-serif; background: #f4f6f9; padding: 20px; }
        .box { max-width: 600px; margin: auto; background: #fff; padding: 25px; border-radius: 8px; box-shadow: 0 2px 8px rgba(0,0,0,0.1); }
        h2 { color: #0b2626; border-bottom: 2px solid #e2e8f0; padding-bottom: 10px; margin-top: 0; }
        .grid { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; }
        label { display: block; font-weight: bold; margin-bottom: 4px; font-size: 13px; }
        input, select { width: 100%; padding: 9px; border: 1px solid #cbd5e1; border-radius: 5px; box-sizing: border-box; }
        button { width: 100%; margin-top: 20px; padding: 12px; background: #2ecc3b; color: #fff; border: none; border-radius: 5px; font-weight: bold; cursor: pointer; }
        button:hover { background: #25a830; }
        .msg { padding: 10px; background: #e0f2fe; color: #0369a1; border-radius: 5px; margin-bottom: 15px; font-weight: bold; }
        .links { margin-top: 15px; text-align: center; font-size: 14px; }
    </style>
</head>
<body>
<div class="box">
    <h2>Add Motorcycle</h2>
    <?php if ($msg): ?><div class="msg"><?= $msg ?></div><?php endif; ?>
    <form method="POST">
        <div class="grid">
            <div>
                <label>MODEL *</label>
                <select name="MODEL_ID" required>
                    <option value="">-- Select Brand & Model --</option>
                    <?php foreach ($models as $m): ?>
                        <option value="<?= htmlspecialchars($m['MODEL_ID']) ?>">
                            <?= htmlspecialchars($m['BRAND_NAME'] . ' - ' . $m['MODEL_NAME'] . ' (ID: ' . $m['MODEL_ID'] . ')') ?>
                        </option>
                    <?php endforeach; ?>
                </select>
            </div>

            <div>
                <label>SELLER</label>
                <select name="SELLER_ID">
                    <option value="">-- Select Seller (Optional) --</option>
                    <?php foreach ($sellers as $s): ?>
                        <option value="<?= htmlspecialchars($s['USER_ID']) ?>">
                            <?= htmlspecialchars($s['FULL_NAME'] . ' (ID: ' . $s['USER_ID'] . ')') ?>
                        </option>
                    <?php endforeach; ?>
                </select>
            </div>

            <div><label>MANUFACTURE_YEAR</label><input type="number" name="MANUFACTURE_YEAR" min="1950" max="2026"></div>
            <div><label>REGISTRATION_YEAR</label><input type="number" name="REGISTRATION_YEAR" min="1950" max="2026"></div>
            <div><label>ENGINE_CAPACITY_CC</label><input type="number" name="ENGINE_CAPACITY_CC" min="1"></div>
            <div><label>MILEAGE_KM_PER_L</label><input type="number" name="MILEAGE_KM_PER_L" step="0.01" min="0"></div>
            <div>
                <label>FUEL_TYPE</label>
                <select name="FUEL_TYPE">
                    <option value="Petrol">Petrol</option>
                    <option value="Electric">Electric</option>
                </select>
            </div>
            <div>
                <label>OWNER_TYPE</label>
                <select name="OWNER_TYPE">
                    <option value="First Owner">First Owner</option>
                    <option value="Second Owner">Second Owner</option>
                    <option value="Third Owner">Third Owner</option>
                </select>
            </div>
            <div>
                <label>INSURANCE_STATUS</label>
                <select name="INSURANCE_STATUS">
                    <option value="Active">Active</option>
                    <option value="Expired">Expired</option>
                    <option value="Third Party">Third Party</option>
                </select>
            </div>
            <div>
                <label>SELLER_TYPE</label>
                <select name="SELLER_TYPE">
                    <option value="Individual">Individual</option>
                    <option value="Dealer">Dealer</option>
                </select>
            </div>
            <div><label>BUYING_PRICE *</label><input type="number" name="BUYING_PRICE" step="0.01" min="0" required></div>
            <div><label>RESALE_PRICE *</label><input type="number" name="RESALE_PRICE" step="0.01" min="0" required></div>
        </div>
        <button type="submit">Save Motorcycle</button>
    </form>
    <div class="links"><a href="moto_view.php">View Motorcycles</a> | <a href="index2.php">Home</a></div>
</div>
</body>
</html>
