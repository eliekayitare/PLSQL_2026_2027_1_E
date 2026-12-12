<?php
ob_start();
session_start();
if (!isset($_SESSION['user_id'])) {
    header("Location: login_form.php");
    exit();
}
require 'connection.php';

$error = "";

if ($_SERVER["REQUEST_METHOD"] === "POST") {
    $user_id       = (int)($_POST['USER_ID'] ?? 0);
    $role_id       = (int)($_POST['ROLE_ID'] ?? 0);
    $full_name     = trim($_POST['FULL_NAME'] ?? '');
    $username      = trim($_POST['USERNAME'] ?? '');
    $email         = trim($_POST['EMAIL'] ?? '');
    $phone         = trim($_POST['PHONE'] ?? '');
    $password_hash = trim($_POST['PASSWORD_HASH'] ?? '');
    $created_at    = trim($_POST['CREATED_AT'] ?? '');

    if ($user_id <= 0 || $role_id <= 0 || $full_name === '' || $username === '' || $email === '' || $password_hash === '' || $created_at === '') {
        $error = "Please, Hari Ibibura. Uzuza Neza.";
    } else {
        $sql = "
            INSERT INTO users (user_id, role_id, full_name, username, email, phone, password_hash, created_at)
            VALUES (:user_id, :role_id, :full_name, :username, :email, :phone, :password_hash, TO_TIMESTAMP(:created_at, 'YYYY-MM-DD\"T\"HH24:MI:SS'))
        ";

        $stmt = oci_parse($conn, $sql);
        oci_bind_by_name($stmt, ":user_id", $user_id);
        oci_bind_by_name($stmt, ":role_id", $role_id);
        oci_bind_by_name($stmt, ":full_name", $full_name);
        oci_bind_by_name($stmt, ":username", $username);
        oci_bind_by_name($stmt, ":email", $email);
        oci_bind_by_name($stmt, ":phone", $phone);
        oci_bind_by_name($stmt, ":password_hash", $password_hash);
        oci_bind_by_name($stmt, ":created_at", $created_at);

        if (@oci_execute($stmt)) {
            oci_commit($conn);
            oci_free_statement($stmt);
            oci_close($conn);

            header("Location: index.php");
            exit();
        } else {
            $e = oci_error($stmt);
            $error = "Registration failed: " . htmlentities($e['message']);
        }

        oci_free_statement($stmt);
    }
}

oci_close($conn);
?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Add New User - Moto Sales</title>
    <style>
        body {
            font-family: Arial, sans-serif;
            background-color: #f4f6f9;
            margin: 0;
            padding: 20px;
            color: #333;
        }
        .form-container {
            max-width: 550px;
            margin: 0 auto;
            background: #ffffff;
            padding: 25px 30px;
            border-radius: 8px;
            box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);
        }
        h2 {
            margin-top: 0;
            color: #1e293b;
            border-bottom: 2px solid #e2e8f0;
            padding-bottom: 10px;
        }
        .error-box {
            background-color: #fee2e2;
            color: #b91c1c;
            border: 1px solid #fecaca;
            padding: 10px 12px;
            border-radius: 5px;
            font-size: 13px;
            font-weight: bold;
            margin-bottom: 15px;
        }
        .form-group {
            margin-bottom: 15px;
        }
        label {
            display: block;
            font-weight: bold;
            margin-bottom: 6px;
            font-size: 14px;
            color: #1e293b;
        }
        input, select {
            width: 100%;
            padding: 10px;
            border: 1px solid #cbd5e1;
            border-radius: 5px;
            font-size: 14px;
            box-sizing: border-box;
        }
        input:focus, select:focus {
            outline: none;
            border-color: #0284c7;
            box-shadow: 0 0 0 2px rgba(2, 132, 199, 0.15);
        }
        .hint {
            font-size: 12px;
            color: #64748b;
            margin-top: 4px;
        }
        .btn-group {
            display: flex;
            gap: 10px;
            margin-top: 20px;
        }
        button, .btn-back {
            flex: 1;
            padding: 11px;
            border: none;
            border-radius: 5px;
            font-size: 15px;
            font-weight: bold;
            cursor: pointer;
            text-align: center;
            text-decoration: none;
            display: inline-block;
        }
        .btn-submit {
            background-color: #0284c7;
            color: #ffffff;
        }
        .btn-submit:hover {
            background-color: #0369a1;
        }
        .btn-reset {
            background-color: #e2e8f0;
            color: #334155;
        }
        .btn-reset:hover {
            background-color: #cbd5e1;
        }
        .btn-back {
            background-color: #000000;
            color: #ffffff;
        }
        .btn-back:hover {
            background-color: #646464;
        }
    </style>
</head>
<body>

<div class="form-container">
    <h2>Register New User</h2>

    <?php if ($error !== ""): ?>
        <div class="error-box"><?= $error ?></div>
    <?php endif; ?>

    <form action="" method="POST">
        
        <div class="form-group">
            <label for="user_id">USER_ID</label>
            <input type="number" id="user_id" name="USER_ID" placeholder="e.g., 101" min="1" required>
        </div>

        <div class="form-group">
            <label for="role_id">ROLE_ID</label>
            <select id="role_id" name="ROLE_ID" required>
                <option value="">-- Select Role --</option>
                <option value="1">1 - Admin</option>
                <option value="2">2 - Seller</option>
                <option value="3">3 - Buyer</option>
                <option value="4">4 - Verifier</option>
            </select>
        </div>

        <div class="form-group">
            <label for="full_name">FULL_NAME</label>
            <input type="text" id="full_name" name="FULL_NAME" placeholder="e.g., Manish Menon" required>
        </div>

        <div class="form-group">
            <label for="username">USERNAME</label>
            <input type="text" id="username" name="USERNAME" placeholder="e.g., manish.menon" required>
            <div class="hint">Format: lowercase firstname.secondname</div>
        </div>

        <div class="form-group">
            <label for="email">EMAIL</label>
            <input type="email" id="email" name="EMAIL" placeholder="e.g., manish.menon@outlook.com" required>
        </div>

        <div class="form-group">
            <label for="phone">PHONE</label>
            <input type="tel" id="phone" name="PHONE" placeholder="e.g., +918684775048">
        </div>

        <div class="form-group">
            <label for="password_hash">PASSWORD</label>
            <input type="password" id="password_hash" name="PASSWORD_HASH" placeholder="Enter password" required>
        </div>

        <div class="form-group">
            <label for="created_at">CREATED_AT</label>
            <input type="datetime-local" id="created_at" name="CREATED_AT" step="1" required>
        </div>

        <div class="btn-group">
            <button type="submit" class="btn-submit">Save User</button>
            <button type="reset" class="btn-reset">Clear</button>
            <a href="users_view.php" class="btn-back">Check List</a>
        </div>

    </form>
</div>

<script>
    const now = new Date();
    now.setMinutes(now.getMinutes() - now.getTimezoneOffset());
    document.getElementById('created_at').value = now.toISOString().slice(0, 19);
</script>

</body>
</html>

