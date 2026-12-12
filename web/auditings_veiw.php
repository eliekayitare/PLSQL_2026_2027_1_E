<?php
require 'connection.php';
$sql = "
    SELECT a.audit_id,
        a.user_id, u.full_name AS user_name,
        a.action_type,
    a.table_name,
    a.record_id,
        TO_CHAR(a.action_timestamp, 'YYYY-MM-DD HH24:MI:SS') AS action_timestamp,
    a.old_value, a.new_value,
        a.ip_address
    FROM audit_log a
    LEFT JOIN users u ON a.user_id = u.user_id
    ORDER BY a.action_timestamp DESC
";

$stmt = oci_parse($conn, $sql);
oci_execute($stmt);
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>Auditing History</title>
    <style>
        body { font-family: Arial, sans-serif; background: #f4f6f9; padding: 25px; }
        h2 { color: #0b2626; }
        .table-wrapper { overflow-x: auto; }
        table { width: 100%; border-collapse: collapse; background: #ffffff; margin-top: 15px; }
        th, td { border: 1px solid #cbd5e1; padding: 9px 10px; text-align: left; font-size: 13px; }
        th { background: #0b2626; color: #c6e600; white-space: nowrap; }
        tr:nth-child(even) { background: #f8fafc; }
        .badge { padding: 3px 8px; border-radius: 4px; font-size: 12px; font-weight: bold; }
        .action-insert { background: #dcfce7; color: #166534; }
        .action-update { background: #fef3c7; color: #92400e; }
        .action-delete { background: #fee2e2; color: #991b1b; }
        .action-other  { background: #e0f2fe; color: #075985; }
        a.back { display: inline-block; margin-top: 15px; padding: 10px 16px; background: #2ecc3b; color: #fff; text-decoration: none; border-radius: 5px; font-weight: bold; }
    </style>
</head>
<body>

    <h2>Auditing History</h2>

    <div class="table-wrapper">
        <table>
            <tr>
                <th>AUDIT_ID</th>
                <th>USERNAME</th>
                <th>ACTION TYPE</th>
                <th>TABLE NAME</th>
                <th>RECORD ID</th>
                <th>ACTION TIMESTAMP</th>
                <th>OLD VALUE</th>
                <th>NEW VALUE</th>
                <th>IP ADDRESS</th>
            </tr>
            <?php while ($row = oci_fetch_assoc($stmt)): ?>
            <?php
                $action = strtoupper($row['ACTION_TYPE'] ?? '');
                $badgeClass = 'action-other';
                if ($action === 'INSERT') $badgeClass = 'action-insert';
                elseif ($action === 'UPDATE') $badgeClass = 'action-update';
                elseif ($action === 'DELETE') $badgeClass = 'action-delete';
            ?>
            <tr>
                <td><?= htmlspecialchars($row['AUDIT_ID']) ?></td>
                <td><?= htmlspecialchars($row['USER_NAME']) ?></td>
                <td><span class="badge <?= $badgeClass ?>"><?= htmlspecialchars($row['ACTION_TYPE']) ?></span></td>
                <td><?= htmlspecialchars($row['TABLE_NAME'] ?? '—') ?></td>
                <td><?= htmlspecialchars($row['RECORD_ID'] ?? '—') ?></td>
                <td><?= htmlspecialchars($row['ACTION_TIMESTAMP']) ?></td>
                <td><?= htmlspecialchars($row['OLD_VALUE'] ?? '—') ?></td>
                <td><?= htmlspecialchars($row['NEW_VALUE'] ?? '—') ?></td>
                <td><?= htmlspecialchars($row['IP_ADDRESS'] ?? '—') ?></td>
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
