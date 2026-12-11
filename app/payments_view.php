<?php
session_start();
if (!isset($_SESSION['user_id'])) {
    header("Location: login_form.php");
    exit();
}
require 'connection.php';

// Retrieve all payment records joined with sale, listing, and buyer details
$sql = "
    SELECT 
        p.payment_id,
        p.sale_id,
        l.listing_title,
        u.full_name AS buyer_name,
        p.amount,
        p.payment_method,
        p.payment_reference,
        p.payment_status,
        TO_CHAR(p.payment_date, 'YYYY-MM-DD HH24:MI:SS') AS payment_date
    FROM payments p
    JOIN sales s     ON p.sale_id = s.sale_id
    JOIN listings l  ON s.listing_id = l.listing_id
    JOIN users u     ON s.buyer_id = u.user_id
    ORDER BY p.payment_date DESC
";

$stmt = oci_parse($conn, $sql);
oci_execute($stmt);
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>Payments Records</title>
    <style>
        body { font-family: Arial, sans-serif; background: #f4f6f9; padding: 25px; }
        h2 { color: #0b2626; }
        .table-wrapper { overflow-x: auto; }
        table { width: 100%; border-collapse: collapse; background: #ffffff; margin-top: 15px; }
        th, td { border: 1px solid #cbd5e1; padding: 10px; text-align: left; font-size: 14px; }
        th { background: #0b2626; color: #c6e600; }
        tr:nth-child(even) { background: #f8fafc; }
        .status-paid { color: #15803d; font-weight: bold; }
        .status-pending { color: #b45309; font-weight: bold; }
        .status-failed { color: #dc2626; font-weight: bold; }
        a.back { display: inline-block; margin-top: 15px; padding: 10px 16px; background: #2ecc3b; color: #fff; text-decoration: none; border-radius: 5px; font-weight: bold; }
    </style>
</head>
<body>

    <h2>Payments Records</h2>

    <div class="table-wrapper">
        <table>
            <tr>
                <th>PAYMENT_ID</th>
                <th>SALE_ID</th>
                <th>LISTING_SUMMARY</th>
                <th>BUYER</th>
                <th>AMOUNT</th>
                <th>METHOD</th>
                <th>REFERENCE</th>
                <th>STATUS</th>
                <th>PAYMENT_DATE</th>
            </tr>
            <?php while ($row = oci_fetch_assoc($stmt)): ?>
            <tr>
                <td><?= htmlspecialchars($row['PAYMENT_ID']) ?></td>
                <td><?= htmlspecialchars($row['SALE_ID']) ?></td>
                <td><?= htmlspecialchars($row['LISTING_TITLE']) ?></td>
                <td><?= htmlspecialchars($row['BUYER_NAME']) ?></td>
                <td><?= htmlspecialchars($row['AMOUNT']) ?></td>
                <td><?= htmlspecialchars($row['PAYMENT_METHOD'] ?? '—') ?></td>
                <td><?= htmlspecialchars($row['PAYMENT_REFERENCE'] ?? '—') ?></td>
                <td class="<?= ($row['PAYMENT_STATUS'] === 'PAID' || $row['PAYMENT_STATUS'] === 'COMPLETED') ? 'status-paid' : ($row['PAYMENT_STATUS'] === 'FAILED' ? 'status-failed' : 'status-pending') ?>">
                    <?= htmlspecialchars($row['PAYMENT_STATUS']) ?>
                </td>
                <td><?= htmlspecialchars($row['PAYMENT_DATE']) ?></td>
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
