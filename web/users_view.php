<?php
session_start();
if (!isset($_SESSION['user_id'])) {
    header("Location: login_form.php");
    exit();
}
require 'connection.php';
$sql = "
    SELECT 
    user_id,role_id,
    full_name,
    username,email,
    phone,TO_CHAR(created_at, 'YYYY-MM-DD HH24:MI:SS') AS created_at
    FROM users
    ORDER BY user_id ASC
";

$stmt = oci_parse($conn, $sql);
oci_execute($stmt);
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>Users Directory - Mecheop</title>
    <style>
        body { font-family: Arial, sans-serif; background: #f4f6f9; padding: 25px; }
        h2 { color: #0b2626; }
        .table-wrapper { overflow-x: auto; }
        table { width: 100%; border-collapse: collapse; background: #ffffff; margin-top: 15px; }
        th, td { border: 1px solid #cbd5e1; padding: 10px; text-align: left; font-size: 14px; }
        th { background: #0b2626; color: #c6e600; }
        tr:nth-child(even) { background: #f8fafc; }
        .badge { padding: 3px 8px; border-radius: 12px; font-size: 12px; font-weight: bold; background: #e0f2fe; color: #0369a1; }
        a.back { display: inline-block; margin-top: 15px; padding: 10px 16px; background: #2ecc3b; color: #fff; text-decoration: none; border-radius: 5px; font-weight: bold; }
    </style>
</head>
<body>

    <h2>Registered Users</h2>

    <div class="table-wrapper">
        <table>
            <tr>
                <th>USER ID</th>
                <th>ROLE</th>
                <th>FULL NAME</th>
                <th>USERNAME</th>
                <th>EMAIL</th>
                <th>PHONE</th>
                <th>CREATED_AT</th>
            </tr>
            <?php while ($row = oci_fetch_assoc($stmt)): ?>
            <tr>
                <td><?= htmlspecialchars($row['USER_ID']) ?></td>
            <td>
            <span class="badge">
                <?php
                 $roles = ['1' => '1 - Admin', '2' => '2 - Seller', '3' => '3 - Buyer', '4' => '4 - Staff'];
                         echo htmlspecialchars($roles[$row['ROLE_ID']] ?? $row['ROLE_ID']);
                        ?>
                    </span>
                </td>
                <td><?= htmlspecialchars($row['FULL_NAME']) ?></td>
                <td><?= htmlspecialchars($row['USERNAME']) ?></td>
                <td><?= htmlspecialchars($row['EMAIL']) ?></td>
                <td><?= htmlspecialchars($row['PHONE'] ?? '—') ?></td>
                <td><?= htmlspecialchars($row['CREATED_AT']) ?></td>
            </tr>
            <?php endwhile; ?>
        </table>
    </div>

    <a href="index.php" class="back">Back to Home</a>

</body>
</html>

<?php
oci_free_statement($stmt);
oci_close($conn);
?>
