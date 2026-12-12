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
    $listing_id  = (int)($_POST['LISTING_ID'] ?? 0);
    $buyer_id    = (int)($_POST['BUYER_ID'] ?? 0);
    $seller_id   = (int)($_POST['SELLER_ID'] ?? 0);
    $sale_price  = (float)($_POST['SALE_PRICE'] ?? 0);
    $sale_date   = trim($_POST['SALE_DATE'] ?? '');
    $sale_status = trim($_POST['SALE_STATUS'] ?? 'PENDING');

    $sql = "INSERT INTO sales (listing_id, buyer_id, seller_id, sale_price, sale_date, sale_status)
            VALUES (:listing_id, :buyer_id, :seller_id, :sale_price,
                    TO_TIMESTAMP(:sale_date, 'YYYY-MM-DD\"T\"HH24:MI:SS'), :sale_status)";

    $stmt = oci_parse($conn, $sql);
    oci_bind_by_name($stmt, ":listing_id", $listing_id);
    oci_bind_by_name($stmt, ":buyer_id", $buyer_id);
    oci_bind_by_name($stmt, ":seller_id", $seller_id);
    oci_bind_by_name($stmt, ":sale_price", $sale_price);
    oci_bind_by_name($stmt, ":sale_date", $sale_date);
    oci_bind_by_name($stmt, ":sale_status", $sale_status);

    if (@oci_execute($stmt)) {
        oci_commit($conn);
        $msg = "Sale recorded successfully!";
    } else {
        $e = oci_error($stmt);
        $msg = "Error: " . htmlentities($e['message']);
    }

    oci_free_statement($stmt);
}

// 2. Fetch Approved Listings along with price and motorcycle seller_id
$listings = [];
$sqlListings = "
    SELECT l.listing_id, l.listing_title, l.listing_price, mc.seller_id
    FROM listings l
    JOIN motorcycles mc ON l.motorcycle_id = mc.motorcycle_id
    WHERE UPPER(l.listing_status) = 'APPROVED'
    ORDER BY l.listing_id ASC
";
$stmtListings = oci_parse($conn, $sqlListings);
oci_execute($stmtListings);
while ($row = oci_fetch_assoc($stmtListings)) {
    $listings[] = $row;
}
oci_free_statement($stmtListings);

// 3. Fetch Buyers (ROLE_ID = 3)
$buyers = [];
$sqlBuyers = "
    SELECT user_id, full_name
    FROM users
    WHERE role_id = 3
    ORDER BY full_name ASC
";
$stmtBuyers = oci_parse($conn, $sqlBuyers);
oci_execute($stmtBuyers);
while ($row = oci_fetch_assoc($stmtBuyers)) {
    $buyers[] = $row;
}
oci_free_statement($stmtBuyers);

// 4. Fetch Sellers (ROLE_ID = 2)
$sellers = [];
$sqlSellers = "
    SELECT user_id, full_name
    FROM users
    WHERE role_id = 2
    ORDER BY full_name ASC
";
$stmtSellers = oci_parse($conn, $sqlSellers);
oci_execute($stmtSellers);
while ($row = oci_fetch_assoc($stmtSellers)) {
    $sellers[] = $row;
}
oci_free_statement($stmtSellers);

oci_close($conn);
?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>Record Sale</title>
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
    <h2>Record Motorcycle Sale</h2>
    <?php if ($msg): ?><div class="msg"><?= $msg ?></div><?php endif; ?>
    <form method="POST">
        <label>LISTING *</label>
        <select name="LISTING_ID" id="listingSelect" required>
            <option value="">-- Select Approved Listing --</option>
            <?php foreach ($listings as $l): ?>
                <option 
                    value="<?= htmlspecialchars($l['LISTING_ID']) ?>"
                    data-price="<?= htmlspecialchars($l['LISTING_PRICE']) ?>"
                    data-seller="<?= htmlspecialchars($l['SELLER_ID'] ?? '') ?>"
                >
                    <?= htmlspecialchars('#' . $l['LISTING_ID'] . ' - ' . $l['LISTING_TITLE'] . ' (' . $l['LISTING_PRICE'] . ')') ?>
                </option>
            <?php endforeach; ?>
        </select>

        <label>BUYER *</label>
        <select name="BUYER_ID" required>
            <option value="">-- Select Buyer --</option>
            <?php foreach ($buyers as $b): ?>
                <option value="<?= htmlspecialchars($b['USER_ID']) ?>">
                    <?= htmlspecialchars($b['FULL_NAME'] . ' (ID: ' . $b['USER_ID'] . ')') ?>
                </option>
            <?php endforeach; ?>
        </select>

        <label>SELLER *</label>
        <select name="SELLER_ID" id="sellerSelect" required>
            <option value="">-- Select Seller --</option>
            <?php foreach ($sellers as $s): ?>
                <option value="<?= htmlspecialchars($s['USER_ID']) ?>">
                    <?= htmlspecialchars($s['FULL_NAME'] . ' (ID: ' . $s['USER_ID'] . ')') ?>
                </option>
            <?php endforeach; ?>
        </select>

        <label>SALE_PRICE *</label>
        <input type="number" id="salePrice" name="SALE_PRICE" step="0.01" min="0" required>

        <label>SALE_DATE *</label>
        <input type="datetime-local" id="sale_date" name="SALE_DATE" step="1" required>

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

<script>
    // Pre-fill SALE_DATE with current local date and time
    const now = new Date();
    now.setMinutes(now.getMinutes() - now.getTimezoneOffset());
    document.getElementById('sale_date').value = now.toISOString().slice(0, 19);

    // Auto-fill SALE_PRICE and SELLER_ID when a listing is chosen
    document.getElementById('listingSelect').addEventListener('change', function() {
        const selected = this.options[this.selectedIndex];
        const price  = selected.getAttribute('data-price');
        const seller = selected.getAttribute('data-seller');

        if (price) {
            document.getElementById('salePrice').value = price;
        }
        if (seller) {
            document.getElementById('sellerSelect').value = seller;
        }
    });
</script>
</body>
</html>
