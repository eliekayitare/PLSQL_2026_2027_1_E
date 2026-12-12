<?php
session_start();
if (!isset($_SESSION['user_id'])) {
    header("Location: login_form.php");
    exit();
}
require 'connection.php';
$keyword = isset($_GET['q']) ? trim($_GET['q']) : '';
$sql = "
    SELECT 
        brand,
 model, price_inr,
 manufacture_year, engine_capacity,
     fuel_type, mileage,
 owner_type, insurance_status, seller_type,
 resale_price,
        registration_year
FROM bike_sales_data
    WHERE :keyword IS NULL
     OR UPPER(brand) LIKE '%' || UPPER(:keyword) || '%'
 OR UPPER(model) LIKE '%' || UPPER(:keyword) || '%'
 OR TO_CHAR(price_inr) LIKE '%' || :keyword || '%'
 OR TO_CHAR(manufacture_year) LIKE '%' || :keyword || '%'
OR TO_CHAR(engine_capacity) LIKE '%' || :keyword || '%'
 OR UPPER(fuel_type) LIKE '%' || UPPER(:keyword) || '%'
     OR TO_CHAR(mileage) LIKE '%' || :keyword || '%'
 OR UPPER(owner_type) LIKE '%' || UPPER(:keyword) || '%'
 OR UPPER(insurance_status) LIKE '%' || UPPER(:keyword) || '%'
 OR UPPER(seller_type) LIKE '%' || UPPER(:keyword) || '%'
 OR TO_CHAR(resale_price) LIKE '%' || :keyword || '%'
 OR TO_CHAR(registration_year) LIKE '%' || :keyword || '%'
    FETCH FIRST 50 ROWS ONLY
";

$stmt = oci_parse($conn, $sql);
$keyword_param = ($keyword !== '') ? $keyword : null;

oci_bind_by_name($stmt, ":keyword", $keyword_param);
oci_execute($stmt);
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>Bike Sales Search Results - Mecheop</title>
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

    <h2>Search Results<?= $keyword !== '' ? ' for "' . htmlspecialchars($keyword) . '"' : '' ?></h2>

    <div class="table-wrapper">
        <table>
            <tr>
                <th>BRANDS</th>
                <th>MODEL</th>
                <th>PRICE INR</th>
                <th>MANUFACTURE YEAR</th>
                <th>ENGINE CAPACITY</th>
                <th>FUEL TYPE</th>
                <th>MILEAGE</th>
                <th>OWNER TYPE</th>
                <th>INSURANCE STATUS</th>
                <th>SELLER TYPE</th>
                <th>RESALE PRICE</th>
                <th>REGISTRATION YEAR</th>
            </tr>
            <?php while ($row = oci_fetch_assoc($stmt)): ?>
            <tr>
                <td><?= htmlspecialchars($row['BRAND'] ?? '—') ?></td>
                <td><?= htmlspecialchars($row['MODEL'] ?? '—') ?></td>
                <td><?= htmlspecialchars($row['PRICE_INR'] ?? '—') ?></td>
                <td><?= htmlspecialchars($row['MANUFACTURE_YEAR'] ?? '—') ?></td>
                <td><?= htmlspecialchars($row['ENGINE_CAPACITY'] ?? '—') ?></td>
                <td><?= htmlspecialchars($row['FUEL_TYPE'] ?? '—') ?></td>
                <td><?= htmlspecialchars($row['MILEAGE'] ?? '—') ?></td>
                <td><?= htmlspecialchars($row['OWNER_TYPE'] ?? '—') ?></td>
                <td><?= htmlspecialchars($row['INSURANCE_STATUS'] ?? '—') ?></td>
                <td><?= htmlspecialchars($row['SELLER_TYPE'] ?? '—') ?></td>
                <td><?= htmlspecialchars($row['RESALE_PRICE'] ?? '—') ?></td>
                <td><?= htmlspecialchars($row['REGISTRATION_YEAR'] ?? '—') ?></td>
            </tr>
            <?php endwhile; ?>
        </table>
    </div>

    <a href="index4.php" class="back">Back to Home</a>

</body>
</html>

<?php
oci_free_statement($stmt);
oci_close($conn);
?>
