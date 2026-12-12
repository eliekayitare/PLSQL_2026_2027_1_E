<?php
session_start();
if (!isset($_SESSION['user_id'])) {
    header("Location: login_form.php");
    exit();
}
require 'connection.php';
$msg = "";

if ($_SERVER["REQUEST_METHOD"] === "POST") {
    $sql = "INSERT INTO models (brand_id, model_name) VALUES (:brand_id, :model_name)";
    $stmt = oci_parse($conn, $sql);
    oci_bind_by_name($stmt, ":brand_id", $_POST['BRAND_ID']);
    oci_bind_by_name($stmt, ":model_name", $_POST['MODEL_NAME']);

    if (oci_execute($stmt)) {
        oci_commit($conn);
        $msg = "Model saved successfully!";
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
    <title>Add Model</title>
    <style>
        body { font-family: Arial, sans-serif; background: #f4f6f9; padding: 20px; }
        .box { max-width: 500px; margin: auto; background: #fff; padding: 25px; border-radius: 8px; box-shadow: 0 2px 8px rgba(0,0,0,0.1); }
        h2 { color: #0b2626; border-bottom: 2px solid #e2e8f0; padding-bottom: 10px; margin-top: 0; }
        label { display: block; font-weight: bold; margin: 12px 0 5px; font-size: 14px; }
        input { width: 100%; padding: 10px; border: 1px solid #cbd5e1; border-radius: 5px; box-sizing: border-box; }
        button { width: 100%; margin-top: 20px; padding: 12px; background: #2ecc3b; color: #fff; border: none; border-radius: 5px; font-weight: bold; cursor: pointer; }
        .msg { padding: 10px; background: #e0f2fe; color: #0369a1; border-radius: 5px; margin-bottom: 15px; font-weight: bold; }
        .links { margin-top: 15px; text-align: center; font-size: 14px; }
    </style>
</head>
<body>
<div class="box">
    <h2>Add Brand Model</h2>
    <?php if ($msg): ?><div class="msg"><?= $msg ?></div><?php endif; ?>
    <form method="POST">
        <label>BRAND ID </label><input type="number" name="BRAND_ID" min="1" required>
        <label>MODEL NAME </label><input type="text" name="MODEL_NAME" maxlength="100" required>
        <button type="submit">Save Model</button>
    </form>
    <div class="links"><a href="view_models.php">View Models</a> | <a href="index.php">Home</a></div>
</div>
</body>
</html>
