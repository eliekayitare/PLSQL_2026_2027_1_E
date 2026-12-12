<?php
session_start();
if (!isset($_SESSION['user_id'])) {
    header("Location: login_form.php");
    exit();
}
require 'connection.php';
$sql = "
    SELECT 
        l.listing_id,
     l.listing_title,
     b.brand_name,
     m.model_name,
         l.listing_price,
    l.listing_status,
        u.full_name AS approved_by_name,
    TO_CHAR(l.created_at, 'YYYY-MM-DD HH24:MI:SS') AS created_at,
        TO_CHAR(l.approved_at, 'YYYY-MM-DD HH24:MI:SS') AS approved_at
    FROM listings l
    JOIN motorcycles mc ON l.motorcycle_id = mc.motorcycle_id
    JOIN models m ON mc.model_id = m.model_id
    JOIN brands b ON m.brand_id = b.brand_id
    LEFT JOIN users u ON l.approved_by = u.user_id
    ORDER BY l.listing_id ASC
";

$stmt = oci_parse($conn, $sql);
oci_execute($stmt);
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>Motorcycle Listings - Mecheop</title>
    <style>
        body { font-family: Arial, sans-serif; background: #f4f6f9; padding: 25px; }
    h2 { color: #0b2626; }
     .table-wrapper { overflow-x: auto; }
      table { width: 100%; border-collapse: collapse; background: #ffffff; margin-top: 15px; }
    th, td { border: 1px solid #cbd5e1; padding: 10px; text-align: left; font-size: 14px; }
        th { background: #0b2626; color: #c6e600; }
     tr:nth-child(even) { background: #f8fafc; }
          .status-approved { color: #15803d; font-weight: bold; }
        .status-pending { color: #b45309; font-weight: bold; }
        a.back { display: inline-block; margin-top: 15px; padding: 10px 16px; background: #2ecc3b; color: #fff; text-decoration: none; border-radius: 5px; font-weight: bold; }
    </style>
</head>
<body>

    <h2>Listings check list</h2>

    <div class="table-wrapper">
        <table>
            <tr>
                <th>LISTING_ID</th>
                <th>LISTING_TITLE</th>
                <th>BRAND</th>
                <th>MODEL</th>
                <th>LISTING_PRICE</th>
                <th>STATUS</th>
                <th>APPROVED_BY</th>
                <th>CREATED_AT</th>
                <th>APPROVED_AT</th>
            </tr>
            <?php while ($row = oci_fetch_assoc($stmt)): ?>
            <tr>
                <td><?= htmlspecialchars($row['LISTING_ID']) ?></td>
                <td><?= htmlspecialchars($row['LISTING_TITLE']) ?></td>
                <td><?= htmlspecialchars($row['BRAND_NAME']) ?></td>
                <td><?= htmlspecialchars($row['MODEL_NAME']) ?></td>
                <td><?= htmlspecialchars($row['LISTING_PRICE']) ?></td>
                <td class="<?= $row['LISTING_STATUS'] === 'APPROVED' ? 'status-approved' : 'status-pending' ?>">
                    <?= htmlspecialchars($row['LISTING_STATUS']) ?>
                </td>
                <td><?= htmlspecialchars($row['APPROVED_BY_NAME'] ?? 'Pending') ?></td>
                <td><?= htmlspecialchars($row['CREATED_AT']) ?></td>
                <td><?= htmlspecialchars($row['APPROVED_AT'] ?? '—') ?></td>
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
