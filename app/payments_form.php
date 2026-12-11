<?php
session_start();
if (!isset($_SESSION['user_id'])) {
    header("Location: login.php");
    exit();
}
require 'connection.php';
$msg = "";

if ($_SERVER["REQUEST_METHOD"] === "POST") {
    $sql = "INSERT INTO payments (sale_id, amount, payment_date, payment_method, payment_reference, payment_status)
            VALUES (:sale_id, :amount, TO_TIMESTAMP(:payment_date, 'YYYY-MM-DD\"T\"HH24:MI:SS'),
                    :payment_method, :payment_reference, :payment_status)";
    $stmt = oci_parse($conn, $sql);
    oci_bind_by_name($stmt, ":sale_id", $_POST['SALE_ID']);
    oci_bind_by_name($stmt, ":amount", $_POST['AMOUNT']);
    oci_bind_by_name($stmt, ":payment_date", $_POST['PAYMENT_DATE']);
    oci_bind_by_name($stmt, ":payment_method", $_POST['PAYMENT_METHOD']);
    oci_bind_by_name($stmt, ":payment_reference", $_POST['PAYMENT_REFERENCE']);
    oci_bind_by_name($stmt, ":payment_status", $_POST['PAYMENT_STATUS']);

    if (oci_execute($stmt)) {
        oci_commit($conn);
        $msg = "Payment recorded successfully!";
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
    <title>Record Payment - Mecheop</title>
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
    <h2>Record Payment</h2>
    <?php if ($msg): ?><div class="msg"><?= $msg ?></div><?php endif; ?>
    <form method="POST">
        <label>SALE_ID *</label><input type="number" name="SALE_ID" required>
        <label>AMOUNT *</label><input type="number" name="AMOUNT" step="0.01" required>
        <label>PAYMENT_DATE *</label><input type="datetime-local" name="PAYMENT_DATE" step="1" required>
        <label>PAYMENT_METHOD</label>
        <select name="PAYMENT_METHOD">
            <option value="Bank Transfer">Bank Transfer</option>
            <option value="UPI">UPI</option>
            <option value="Credit Card">Credit Card</option>
            <option value="Cash">Cash</option>
        </select>
        <label>PAYMENT_REFERENCE</label><input type="text" name="PAYMENT_REFERENCE" maxlength="100">
        <label>PAYMENT_STATUS *</label>
        <select name="PAYMENT_STATUS" required>
            <option value="PENDING">PENDING</option>
            <option value="PAID">PAID</option>
            <option value="COMPLETED">COMPLETED</option>
            <option value="FAILED">FAILED</option>
        </select>
        <button type="submit">Save Payment</button>
    </form>
    <div class="links"><a href="payments_view.php">View Payments</a> | <a href="index.php">Home</a></div>
</div>
</body>
</html>
