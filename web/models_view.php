<?php
session_start();
if (!isset($_SESSION['user_id'])) {
    header("Location: login_form.php");
    exit();
}
require 'connection.php';
$sql = "
    SELECT 
        m.model_id, m.brand_id,
m.model_name
    FROM models m
    JOIN brands b ON m.brand_id = b.brand_id
    ORDER BY m.model_id ASC
";

$stmt = oci_parse($conn, $sql);
oci_execute($stmt);
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>Motorcycle Models - Mecheop</title>
    <style>
        body { font-family: Arial, sans-serif; background: #f4f6f9; padding: 25px; }
        h2 { color: #0b2626; }
        .table-wrapper { overflow-x: auto; max-width: 750px; }
        table { width: 100%; border-collapse: collapse; background: #ffffff; margin-top: 15px; }
        th, td { border: 1px solid #cbd5e1; padding: 10px; text-align: left; font-size: 14px; }
        th { background: #0b2626; color: #c6e600; }
        tr:nth-child(even) { background: #f8fafc; }
        a.back { display: inline-block; margin-top: 15px; padding: 10px 16px; background: #2ecc3b; color: #fff; text-decoration: none; border-radius: 5px; font-weight: bold; }
    </style>
</head>
<body>

    <h2>Models list</h2>

    <div class="table-wrapper">
        <table>
            <tr>
                <th>MODEL ID</th>
                <th>BRAND ID</th>
                <th>MODEL NAME</th>
            </tr>
            <?php while ($row = oci_fetch_assoc($stmt)): ?>
            <tr>
                <td><?= htmlspecialchars($row['MODEL_ID']) ?></td>
                <td><?= htmlspecialchars($row['BRAND_ID']) ?></td>
                <td><?= htmlspecialchars($row['MODEL_NAME']) ?></td>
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
