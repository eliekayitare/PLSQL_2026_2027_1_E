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
    $motorcycle_id  = (int)($_POST['MOTORCYCLE_ID'] ?? 0);
    $approved_by    = ($_POST['APPROVED_BY'] !== '') ? (int)$_POST['APPROVED_BY'] : null;
    $listing_title  = trim($_POST['LISTING_TITLE'] ?? '');
    $listing_price  = (float)($_POST['LISTING_PRICE'] ?? 0);
    $listing_status = trim($_POST['LISTING_STATUS'] ?? 'PENDING');
    $created_at     = trim($_POST['CREATED_AT'] ?? '');
    $approved_at    = !empty($_POST['APPROVED_AT']) ? trim($_POST['APPROVED_AT']) : null;

    // Get next available LISTING_ID safely
    $stmtId = oci_parse($conn, "SELECT NVL(MAX(listing_id), 0) + 1 AS next_id FROM listings");
    oci_execute($stmtId);
    $rowId = oci_fetch_assoc($stmtId);
    $next_listing_id = (int)$rowId['NEXT_ID'];
    oci_free_statement($stmtId);

    $sql = "INSERT INTO listings (
                listing_id, motorcycle_id, approved_by, listing_title,
                listing_price, listing_status, created_at, approved_at
            ) VALUES (
                :listing_id, :motorcycle_id, :approved_by, :listing_title,
                :listing_price, :listing_status,
                TO_TIMESTAMP(:created_at, 'YYYY-MM-DD\"T\"HH24:MI:SS'),
                TO_TIMESTAMP(:approved_at, 'YYYY-MM-DD\"T\"HH24:MI:SS')
            )";

    $stmt = oci_parse($conn, $sql);
    oci_bind_by_name($stmt, ":listing_id", $next_listing_id);
    oci_bind_by_name($stmt, ":motorcycle_id", $motorcycle_id);
    oci_bind_by_name($stmt, ":approved_by", $approved_by);
    oci_bind_by_name($stmt, ":listing_title", $listing_title);
    oci_bind_by_name($stmt, ":listing_price", $listing_price);
    oci_bind_by_name($stmt, ":listing_status", $listing_status);
    oci_bind_by_name($stmt, ":created_at", $created_at);
    oci_bind_by_name($stmt, ":approved_at", $approved_at);

    if (@oci_execute($stmt)) {
        oci_commit($conn);
        $msg = "Listing saved successfully!";
    } else {
        $e = oci_error($stmt);
        $msg = "Error: " . htmlentities($e['message']);
    }

    oci_free_statement($stmt);
}

// 2. Fetch Motorcycles with Brand & Model names for dropdown
$motorcycles = [];
$sqlMotos = "
    SELECT mc.motorcycle_id, b.brand_name, m.model_name, mc.manufacture_year, mc.resale_price
    FROM motorcycles mc
    JOIN models m ON mc.model_id = m.model_id
    JOIN brands b ON m.brand_id = b.brand_id
    ORDER BY mc.motorcycle_id ASC
";
$stmtMotos = oci_parse($conn, $sqlMotos);
oci_execute($stmtMotos);
while ($row = oci_fetch_assoc($stmtMotos)) {
    $motorcycles[] = $row;
}
oci_free_statement($stmtMotos);

// 3. Fetch Admins (1) and Verifiers (4) for APPROVED_BY dropdown
$approvers = [];
$sqlApprovers = "
    SELECT user_id, full_name, role_id
    FROM users
    WHERE role_id IN (1, 4)
    ORDER BY role_id ASC, full_name ASC
";
$stmtApprovers = oci_parse($conn, $sqlApprovers);
oci_execute($stmtApprovers);
while ($row = oci_fetch_assoc($stmtApprovers)) {
    $approvers[] = $row;
}
oci_free_statement($stmtApprovers);

oci_close($conn);
?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>Create Listing - Mecheop</title>
    <style>
        body { font-family: Arial, sans-serif; background: #f4f6f9; padding: 20px; }
        .box { max-width: 550px; margin: auto; background: #fff; padding: 25px; border-radius: 8px; box-shadow: 0 2px 8px rgba(0,0,0,0.1); }
        h2 { color: #0b2626; border-bottom: 2px solid #e2e8f0; padding-bottom: 10px; margin-top: 0; }
        label { display: block; font-weight: bold; margin: 12px 0 5px; font-size: 14px; }
        input, select { width: 100%; padding: 10px; border: 1px solid #cbd5e1; border-radius: 5px; box-sizing: border-box; }
        button { width: 100%; margin-top: 20px; padding: 12px; background: #2ecc3b; color: #fff; border: none; border-radius: 5px; font-weight: bold; cursor: pointer; }
        button:hover { background: #25a830; }
        .msg { padding: 10px; background: #e0f2fe; color: #0369a1; border-radius: 5px; margin-bottom: 15px; font-weight: bold; }
        .links { margin-top: 15px; text-align: center; font-size: 14px; }
    </style>
</head>
<body>
<div class="box">
    <h2>Create Motorcycle Listing</h2>
    <?php if ($msg): ?><div class="msg"><?= $msg ?></div><?php endif; ?>
    <form method="POST">
        <label>MOTORCYCLE *</label>
        <select name="MOTORCYCLE_ID" id="motorcycleSelect" required>
            <option value="">-- Select Motorcycle --</option>
            <?php foreach ($motorcycles as $mc): ?>
                <option value="<?= htmlspecialchars($mc['MOTORCYCLE_ID']) ?>" data-price="<?= htmlspecialchars($mc['RESALE_PRICE']) ?>">
                    <?= htmlspecialchars('#' . $mc['MOTORCYCLE_ID'] . ' - ' . $mc['BRAND_NAME'] . ' ' . $mc['MODEL_NAME'] . ' (' . $mc['MANUFACTURE_YEAR'] . ')') ?>
                </option>
            <?php endforeach; ?>
        </select>

        <label>APPROVED_BY</label>
        <select name="APPROVED_BY">
            <option value="">-- Not Yet Approved --</option>
            <?php foreach ($approvers as $a): ?>
                <option value="<?= htmlspecialchars($a['USER_ID']) ?>">
                    <?= htmlspecialchars($a['FULL_NAME'] . ' (' . ($a['ROLE_ID'] == 1 ? 'Admin' : 'Verifier') . ')') ?>
                </option>
            <?php endforeach; ?>
        </select>

        <label>LISTING_TITLE *</label>
        <input type="text" name="LISTING_TITLE" maxlength="150" placeholder="e.g., 2022 Yamaha R15 V4 - Single Owner" required>

        <label>LISTING_PRICE *</label>
        <input type="number" id="listingPrice" name="LISTING_PRICE" step="0.01" min="0" required>

        <label>LISTING_STATUS *</label>
        <select name="LISTING_STATUS" required>
            <option value="PENDING">PENDING</option>
            <option value="APPROVED">APPROVED</option>
        </select>

        <label>CREATED_AT *</label>
        <input type="datetime-local" id="created_at" name="CREATED_AT" step="1" required>

        <label>APPROVED_AT</label>
        <input type="datetime-local" name="APPROVED_AT" step="1">

        <button type="submit">Save Listing</button>
    </form>
    <div class="links"><a href="listings_view.php">View Listings</a> | <a href="index3.php">Home</a></div>
</div>

<script>
    // Pre-fill CREATED_AT with current timestamp
    const now = new Date();
    now.setMinutes(now.getMinutes() - now.getTimezoneOffset());
    document.getElementById('created_at').value = now.toISOString().slice(0, 19);

    // Auto-fill LISTING_PRICE when a motorcycle is selected
    document.getElementById('motorcycleSelect').addEventListener('change', function() {
        const selected = this.options[this.selectedIndex];
        const price = selected.getAttribute('data-price');
        if (price) {
            document.getElementById('listingPrice').value = price;
        }
    });
</script>
</body>
</html>
