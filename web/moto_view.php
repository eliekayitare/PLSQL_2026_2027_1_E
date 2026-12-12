<?php
session_start();
if (!isset($_SESSION['user_id'])) {
    header("Location: login_form.php");
    exit();
}
require 'connection.php';
$sql = "
    SELECT 
        mc.motorcycle_id,
        b.brand_name,
        m.model_name,
        u.full_name AS seller_name,
        mc.manufacture_year,
        mc.registration_year,
        mc.engine_capacity_cc,
        mc.mileage_km_per_l,
        mc.fuel_type,
        mc.owner_type,
        mc.insurance_status,
        mc.seller_type,
        mc.buying_price,
        mc.resale_price
    FROM motorcycles mc
    JOIN models m      ON mc.model_id = m.model_id
    JOIN brands b      ON m.brand_id = b.brand_id
    LEFT JOIN users u  ON mc.seller_id = u.user_id
    ORDER BY mc.motorcycle_id ASC
";

$stmt = oci_parse($conn, $sql);
oci_execute($stmt);
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>Motorcycles Inventory - Mecheop</title>
    <style>
        body { font-family: Arial, sans-serif; background: #f4f6f9; padding: 25px; }
        h2 { color: #0b2626; }
        .table-wrapper { overflow-x: auto; }
        table { width: 100%; border-collapse: collapse; background: #ffffff; margin-top: 15px; }
        th, td { border: 1px solid #cbd5e1; padding: 9px 10px; text-align: left; font-size: 13px; white-space: nowrap; }
        th { background: #0b2626; color: #c6e600; }
        tr:nth-child(even) { background: #f8fafc; }
        a.back { display: inline-block; margin-top: 15px; padding: 10px 16px; background: #2ecc3b; color: #fff; text-decoration: none; border-radius: 5px; font-weight: bold; }
    </style>
</head>
<body>

    <h2>Motorcycles Inventory</h2>

    <div class="table-wrapper">
        <table>
            <tr>
                <th>ID</th>
                <th>BRAND</th>
                <th>MODEL</th>
                <th>SELLER</th>
                <th>MFG YEAR</th>
                <th>REG YEAR</th>
                <th>ENG CAP</th>
                <th>MILEAGE (KM/L)</th>
                <th>FUEL</th>
                <th>OWNER</th>
                <th>INSURANCE</th>
                <th>SELLER TYPE</th>
                <th>BUYING PRICE</th>
                <th>RESALE PRICE</th>
            </tr>
            <?php while ($row = oci_fetch_assoc($stmt)): ?>
            <tr>
                <td><?= htmlspecialchars($row['MOTORCYCLE_ID']) ?></td>
                <td><?= htmlspecialchars($row['BRAND_NAME']) ?></td>
                <td><?= htmlspecialchars($row['MODEL_NAME']) ?></td>
                <td><?= htmlspecialchars($row['SELLER_NAME'] ?? 'N/A') ?></td>
                <td><?= htmlspecialchars($row['MANUFACTURE_YEAR']) ?></td>
                <td><?= htmlspecialchars($row['REGISTRATION_YEAR']) ?></td>
                <td><?= htmlspecialchars($row['ENGINE_CAPACITY_CC']) ?></td>
                <td><?= htmlspecialchars($row['MILEAGE_KM_PER_L']) ?></td>
                <td><?= htmlspecialchars($row['FUEL_TYPE']) ?></td>
                <td><?= htmlspecialchars($row['OWNER_TYPE']) ?></td>
                <td><?= htmlspecialchars($row['INSURANCE_STATUS']) ?></td>
                <td><?= htmlspecialchars($row['SELLER_TYPE']) ?></td>
                <td><?= htmlspecialchars($row['BUYING_PRICE']) ?></td>
                <td><?= htmlspecialchars($row['RESALE_PRICE']) ?></td>
            </tr>
            <?php endwhile; ?>
        </table>
    </div>

    <a href="index2.php" class="back">Back to Home</a>

</body>
</html>

<?php
oci_free_statement($stmt);
oci_close($conn);
?>
