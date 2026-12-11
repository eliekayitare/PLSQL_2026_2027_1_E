<?php
require 'connection.php';
$msg = "";

if ($_SERVER["REQUEST_METHOD"] === "POST") {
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
    oci_bind_by_name($stmt, ":model_id", $_POST['MODEL_ID']);
    oci_bind_by_name($stmt, ":seller_id", $_POST['SELLER_ID']);
    oci_bind_by_name($stmt, ":manufacture_year", $_POST['MANUFACTURE_YEAR']);
    oci_bind_by_name($stmt, ":registration_year", $_POST['REGISTRATION_YEAR']);
    oci_bind_by_name($stmt, ":engine_capacity_cc", $_POST['ENGINE_CAPACITY_CC']);
    oci_bind_by_name($stmt, ":mileage_km_per_l", $_POST['MILEAGE_KM_PER_L']);
    oci_bind_by_name($stmt, ":fuel_type", $_POST['FUEL_TYPE']);
    oci_bind_by_name($stmt, ":owner_type", $_POST['OWNER_TYPE']);
    oci_bind_by_name($stmt, ":insurance_status", $_POST['INSURANCE_STATUS']);
    oci_bind_by_name($stmt, ":seller_type", $_POST['SELLER_TYPE']);
    oci_bind_by_name($stmt, ":buying_price", $_POST['BUYING_PRICE']);
    oci_bind_by_name($stmt, ":resale_price", $_POST['RESALE_PRICE']);

    if (oci_execute($stmt)) {
        oci_commit($conn);
        $msg = "Motorcycle saved successfully!";
    } else {
        $e = oci_error($stmt);
        $msg = "Error: " . htmlentities($e['message']);
    }
    oci_free_statement($stmt);
}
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
            <div><label>MODEL_ID *</label><input type="number" name="MODEL_ID" required></div>
            <div><label>SELLER_ID</label><input type="number" name="SELLER_ID"></div>
            <div><label>MANUFACTURE_YEAR</label><input type="number" name="MANUFACTURE_YEAR" min="1950" max="2026"></div>
            <div><label>REGISTRATION_YEAR</label><input type="number" name="REGISTRATION_YEAR" min="1950" max="2026"></div>
            <div><label>ENGINE_CAPACITY_CC</label><input type="number" name="ENGINE_CAPACITY_CC"></div>
            <div><label>MILEAGE_KM_PER_L</label><input type="number" name="MILEAGE_KM_PER_L" step="0.01"></div>
            <div>
                <label>FUEL_TYPE</label>
                <select name="FUEL_TYPE"><option value="Petrol">Petrol</option><option value="Electric">Electric</option></select>
            </div>
            <div>
                <label>OWNER_TYPE</label>
                <select name="OWNER_TYPE"><option value="First Owner">First Owner</option><option value="Second Owner">Second Owner</option><option value="Third Owner">Third Owner</option></select>
            </div>
            <div>
                <label>INSURANCE_STATUS</label>
                <select name="INSURANCE_STATUS"><option value="Active">Active</option><option value="Expired">Expired</option><option value="Third Party">Third Party</option></select>
            </div>
            <div>
                <label>SELLER_TYPE</label>
                <select name="SELLER_TYPE"><option value="Individual">Individual</option><option value="Dealer">Dealer</option></select>
            </div>
            <div><label>BUYING_PRICE *</label><input type="number" name="BUYING_PRICE" step="0.01" required></div>
            <div><label>RESALE_PRICE *</label><input type="number" name="RESALE_PRICE" step="0.01" required></div>
        </div>
        <button type="submit">Save Motorcycle</button>
    </form>
    <div class="links"><a href="moto_view.php">View Motorcycles</a> | <a href="index2.php">Home</a></div>
</div>
</body>
</html>
