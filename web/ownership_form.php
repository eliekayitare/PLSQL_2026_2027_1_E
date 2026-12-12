<?php
session_start();
if (!isset($_SESSION['user_id'])) {
    header("Location: login_form.php");
    exit();
}
require 'connection.php';
$msg = "";

if ($_SERVER["REQUEST_METHOD"] === "POST") {
    $checked_at = !empty($_POST['CHECKED_AT']) ? $_POST['CHECKED_AT'] : null;
    $sql = "INSERT INTO ownership_documents (
                motorcycle_id, checked_by, document_type, document_number, check_status, checked_at, notes
            ) VALUES (
                :motorcycle_id, :checked_by, :document_type, :document_number, :check_status,
                TO_TIMESTAMP(:checked_at, 'YYYY-MM-DD\"T\"HH24:MI:SS'), :notes
            )";
    $stmt = oci_parse($conn, $sql);
    oci_bind_by_name($stmt, ":motorcycle_id", $_POST['MOTORCYCLE_ID']);
    oci_bind_by_name($stmt, ":checked_by", $_POST['CHECKED_BY']);
    oci_bind_by_name($stmt, ":document_type", $_POST['DOCUMENT_TYPE']);
    oci_bind_by_name($stmt, ":document_number", $_POST['DOCUMENT_NUMBER']);
    oci_bind_by_name($stmt, ":check_status", $_POST['CHECK_STATUS']);
    oci_bind_by_name($stmt, ":checked_at", $checked_at);
    oci_bind_by_name($stmt, ":notes", $_POST['NOTES']);

    if (oci_execute($stmt)) {
        oci_commit($conn);
        $msg = "Ownership document saved successfully!";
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
    <title>Add Ownership Document </title>
    <style>
        body { font-family: Arial, sans-serif; background: #f4f6f9; padding: 20px; }
        .box { max-width: 550px; margin: auto; background: #fff; padding: 25px; border-radius: 8px; box-shadow: 0 2px 8px rgba(0,0,0,0.1); }
        h2 { color: #0b2626; border-bottom: 2px solid #e2e8f0; padding-bottom: 10px; margin-top: 0; }
        label { display: block; font-weight: bold; margin: 12px 0 5px; font-size: 14px; }
        input, select, textarea { width: 100%; padding: 10px; border: 1px solid #cbd5e1; border-radius: 5px; box-sizing: border-box; }
        button { width: 100%; margin-top: 20px; padding: 12px; background: #2ecc3b; color: #fff; border: none; border-radius: 5px; font-weight: bold; cursor: pointer; }
        .msg { padding: 10px; background: #e0f2fe; color: #0369a1; border-radius: 5px; margin-bottom: 15px; font-weight: bold; }
        .links { margin-top: 15px; text-align: center; font-size: 14px; }
    </style>
</head>
<body>
<div class="box">
    <h2>Add Ownership Document</h2>
    <?php if ($msg): ?><div class="msg"><?= $msg ?></div><?php endif; ?>
    <form method="POST">
        <label>MOTORCYCLE_ID *</label><input type="number" name="MOTORCYCLE_ID" required>
        <label>CHECKED_BY</label><input type="number" name="CHECKED_BY">
        <label>DOCUMENT_TYPE *</label><input type="text" name="DOCUMENT_TYPE" placeholder="e.g., Registration Certificate" required>
        <label>DOCUMENT_NUMBER</label><input type="text" name="DOCUMENT_NUMBER" maxlength="100">
        <label>CHECK_STATUS *</label>
        <select name="CHECK_STATUS" required>
            <option value="PENDING">PENDING</option>
            <option value="VERIFIED">VERIFIED</option>
            <option value="REJECTED">REJECTED</option>
        </select>
        <label>CHECKED_AT</label><input type="datetime-local" name="CHECKED_AT" step="1">
        <label>NOTES</label><textarea name="NOTES" maxlength="500"></textarea>
        <button type="submit">Save Document</button>
    </form>
    <div class="links"><a href="index.html">Home</a></div>
</div>
</body>
</html>
