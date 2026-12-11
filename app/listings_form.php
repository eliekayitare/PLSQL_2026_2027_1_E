<?php
require 'connection.php';
$msg = "";

if ($_SERVER["REQUEST_METHOD"] === "POST") {
    $approved_at = !empty($_POST['APPROVED_AT']) ? $_POST['APPROVED_AT'] : null;
    $sql = "INSERT INTO listings (
                motorcycle_id, approved_by, listing_title, listing_price, listing_status, created_at, approved_at
            ) VALUES (
                :motorcycle_id, :approved_by, :listing_title, :listing_price, :listing_status,
                TO_TIMESTAMP(:created_at, 'YYYY-MM-DD\"T\"HH24:MI:SS'),
                TO_TIMESTAMP(:approved_at, 'YYYY-MM-DD\"T\"HH24:MI:SS')
            )";
    $stmt = oci_parse($conn, $sql);
    oci_bind_by_name($stmt, ":motorcycle_id", $_POST['MOTORCYCLE_ID']);
    oci_bind_by_name($stmt, ":approved_by", $_POST['APPROVED_BY']);
    oci_bind_by_name($stmt, ":listing_title", $_POST['LISTING_TITLE']);
    oci_bind_by_name($stmt, ":listing_price", $_POST['LISTING_PRICE']);
    oci_bind_by_name($stmt, ":listing_status", $_POST['LISTING_STATUS']);
    oci_bind_by_name($stmt, ":created_at", $_POST['CREATED_AT']);
    oci_bind_by_name($stmt, ":approved_at", $approved_at);

    if (oci_execute($stmt)) {
        oci_commit($conn);
        $msg = "Listing saved successfully!";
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
    <title>Create Listing - Mecheop</title>
    <style>
        body { font-family: Arial, sans-serif; background: #f4f6f9; padding: 20px; }
        .box { max-width: 550px; margin: auto; background: #fff; padding: 25px; border-radius: 8px; box-shadow: 0 2px 8px rgba(0,0,0,0.1); }
        h2 { color: #0b2626; border-bottom: 2px solid #e2e8f0; padding-bottom: 10px; margin-top: 0; }
        label { display: block; font-weight: bold; margin: 12px 0 5px; font-size: 14px; }
        input, select { width: 100%; padding: 10px; border: 1px solid #cbd5e1; border-radius: 5px; box-sizing: border-box; }
        button { width: 100%; margin-top: 20px; padding: 12px; background: #2ecc3b; color: #fff; border: none; border-radius: 5px; font-weight: bold; cursor: pointer; }
        .msg { padding: 10px; background: #e0f2fe; color: #0369a1; border-radius: 5px; margin-bottom: 15px; font-weight: bold; }
        .links { margin-top: 15px; text-align: center; font-size: 14px; }
    </style>
</head>
<body>
<div class="box">
    <h2>Create Motorcycle Listing</h2>
    <?php if ($msg): ?><div class="msg"><?= $msg ?></div><?php endif; ?>
    <form method="POST">
        <label>MOTORCYCLE_ID *</label><input type="number" name="MOTORCYCLE_ID" required>
        <label>APPROVED_BY</label><input type="number" name="APPROVED_BY">
        <label>LISTING_TITLE *</label><input type="text" name="LISTING_TITLE" maxlength="150" required>
        <label>LISTING_PRICE *</label><input type="number" name="LISTING_PRICE" step="0.01" required>
        <label>LISTING_STATUS *</label>
        <select name="LISTING_STATUS" required>
            <option value="PENDING">PENDING</option>
            <option value="APPROVED">APPROVED</option>
        </select>
        <label>CREATED_AT *</label><input type="datetime-local" name="CREATED_AT" step="1" required>
        <label>APPROVED_AT</label><input type="datetime-local" name="APPROVED_AT" step="1">
        <button type="submit">Save Listing</button>
    </form>
    <div class="links"><a href="view_listings.php">View Listings</a> | <a href="index.html">Home</a></div>
</div>
</body>
</html>
