<?php
require 'connection.php';
$msg = "";

if ($_SERVER["REQUEST_METHOD"] === "POST") {
    $sql = "INSERT INTO sales (listing_id, buyer_id, seller_id, sale_price, sale_date, sale_status)
            VALUES (:listing_id, :buyer_id, :seller_id, :sale_price,
                    TO_TIMESTAMP(:sale_date, 'YYYY-MM-DD\"T\"HH24:MI:SS'), :sale_status)";
    $stmt = oci_parse($conn, $sql);
    oci_bind_by_name($stmt, ":listing_id", $_POST['LISTING_ID']);
    oci_bind_by_name($stmt, ":buyer_id", $_POST['BUYER_ID']);
    oci_bind_by_name($stmt, ":seller_id", $_POST['SELLER_ID']);
    oci_bind_by_name($stmt, ":sale_price", $_POST['SALE_PRICE']);
    oci_bind_by_name($stmt, ":sale_date", $_POST['SALE_DATE']);
    oci_bind_by_name($stmt, ":sale_status", $_POST['SALE_STATUS']);

    if (oci_execute($stmt)) {
        oci_commit($conn);
        $msg = "Sale recorded successfully!";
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
    <title>Record Sale - Mecheop</title>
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
    <h2>Record Motorcycle Sale</h2>
    <?php if ($msg): ?><div class="msg"><?= $msg ?></div><?php endif; ?>
    <form method="POST">
        <label>LISTING_ID *</label><input type="number" name="LISTING_ID" required>
        <label>BUYER_ID *</label><input type="number" name="BUYER_ID" required>
        <label>SELLER_ID *</label><input type="number" name="SELLER_ID" required>
        <label>SALE_PRICE *</label><input type="number" name="SALE_PRICE" step="0.01" required>
        <label>SALE_DATE *</label><input type="datetime-local" name="SALE_DATE" step="1" required>
        <label>SALE_STATUS *</label>
        <select name="SALE_STATUS" required>
            <option value="PENDING">PENDING</option>
            <option value="COMPLETED">COMPLETED</option>
            <option value="CANCELLED">CANCELLED</option>
        </select>
        <button type="submit">Save Sale</button>
    </form>
    <div class="links"><a href="sales_view.php">View Sales</a> | <a href="index2.php">Home</a></div>
</div>
</body>
</html>
