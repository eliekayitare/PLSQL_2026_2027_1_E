<?php
session_start();
if (!isset($_SESSION['user_id'])) {
    header("Location: login_form.php");
    exit();
}
require 'connection.php';
$sql = "
    SELECT 
        s.sale_id, l.listing_title,
        b.brand_name,
 m.model_name,
    buyer.full_name  AS buyer_name,
        seller.full_name AS seller_name,
s.sale_price,
        s.sale_status,
        TO_CHAR(s.sale_date, 'YYYY-MM-DD HH24:MI:SS') AS sale_date
    FROM sales s
    JOIN listings l     ON s.listing_id = l.listing_id
    JOIN motorcycles mc ON l.motorcycle_id = mc.motorcycle_id
    JOIN models m       ON mc.model_id = m.model_id
    JOIN brands b       ON m.brand_id = b.brand_id
    JOIN users buyer    ON s.buyer_id = buyer.user_id
    JOIN users seller   ON s.seller_id = seller.user_id
    ORDER BY s.sale_date DESC
";

$stmt = oci_parse($conn, $sql);
oci_execute($stmt);
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>Sales Records - Mecheop</title>
    <style>
        body { font-family: Arial, sans-serif; background: #f4f6f9; padding: 25px; }
        h2 { color: #0b2626; }
        .table-wrapper { overflow-x: auto; }
        table { width: 100%; border-collapse: collapse; background: #ffffff; margin-top: 15px; }
        th, td { border: 1px solid #cbd5e1; padding: 10px; text-align: left; font-size: 14px; }
        th { background: #0b2626; color: #c6e600; }
        tr:nth-child(even) { background: #f8fafc; }
        .status-completed { color: #15803d; font-weight: bold; }
        .status-pending { color: #b45309; font-weight: bold; }
        .status-cancelled { color: #dc2626; font-weight: bold; }
        a.back { display: inline-block; margin-top: 15px; padding: 10px 16px; background: #2ecc3b; color: #fff; text-decoration: none; border-radius: 5px; font-weight: bold; }
    </style>
</head>
<body>

    <h2>Sales Records</h2>

    <div class="table-wrapper">
        <table>
            <tr>
                <th>SALE ID</th>
                <th>LISTING TITLE</th>
                <th>BRAND</th>
                <th>MODEL</th>
                <th>BUYER</th>
                <th>SELLER</th>
                <th>SALE PRICE</th>
                <th>STATUS</th>
                <th>SALE_DATE</th>
            </tr>
            <?php while ($row = oci_fetch_assoc($stmt)): ?>
            <tr>
                <td><?= htmlspecialchars($row['SALE_ID']) ?></td>
                <td><?= htmlspecialchars($row['LISTING_TITLE']) ?></td>
                <td><?= htmlspecialchars($row['BRAND_NAME']) ?></td>
                <td><?= htmlspecialchars($row['MODEL_NAME']) ?></td>
                <td><?= htmlspecialchars($row['BUYER_NAME']) ?></td>
                <td><?= htmlspecialchars($row['SELLER_NAME']) ?></td>
                <td><?= htmlspecialchars($row['SALE_PRICE']) ?></td>
                <td class="<?= $row['SALE_STATUS'] === 'COMPLETED' ? 'status-completed' : ($row['SALE_STATUS'] === 'CANCELLED' ? 'status-cancelled' : 'status-pending') ?>">
                    <?= htmlspecialchars($row['SALE_STATUS']) ?>
                </td>
                <td><?= htmlspecialchars($row['SALE_DATE']) ?></td>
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
