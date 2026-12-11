<?php
ob_start();
session_start();
require 'connection.php';

$error = "";

function redirectByRole($roleId) {
    switch ((int)$roleId) {
        case 1: // Admin
            header("Location: index.php");
            break;
        case 2: // Seller
            header("Location: index2.php");
            break;
        case 3: // Buyer
            header("Location: index3.php");
            break;
        case 4: // Verifier
            header("Location: index4.php");
            break;
        default:
            // Prevent infinite redirect loop if role_id is unknown
            session_unset();
            session_destroy();
            header("Location: login_form.php");
            break;
    }
    exit();
}

// If user already has an active session, send them to their role's page
if (isset($_SESSION['user_id']) && isset($_SESSION['role_id'])) {
    oci_close($conn);
    redirectByRole($_SESSION['role_id']);
}

if ($_SERVER["REQUEST_METHOD"] === "POST") {
    $username = trim($_POST['USERNAME'] ?? '');
    $role_id  = (int)($_POST['ROLE_ID'] ?? 0);
    $password = trim($_POST['PASSWORD'] ?? '');

    if ($username === '' || $role_id === 0 || $password === '') {
        $error = "Please enter your username, role, and password.";
    } else {
        $sql = "
            SELECT user_id, role_id, full_name, username, TRIM(password_hash) AS password_hash
            FROM users
            WHERE LOWER(TRIM(username)) = LOWER(:username)
              AND role_id = :role_id
        ";

        $stmt = oci_parse($conn, $sql);
        oci_bind_by_name($stmt, ":username", $username);
        oci_bind_by_name($stmt, ":role_id", $role_id);
        oci_execute($stmt);

        $user = oci_fetch_assoc($stmt);

        if ($user) {
            $stored_pass = trim($user['PASSWORD_HASH']);

            // Verify both plain-text passwords and bcrypt hashes
            if ($password === $stored_pass || password_verify($password, $stored_pass)) {
                session_regenerate_id(true);
                $_SESSION['user_id']   = $user['USER_ID'];
                $_SESSION['role_id']   = $user['ROLE_ID'];
                $_SESSION['full_name'] = $user['FULL_NAME'];
                $_SESSION['username']  = $user['USERNAME'];

                oci_free_statement($stmt);
                oci_close($conn);

                // Redirect according to role
                redirectByRole($user['ROLE_ID']);
            } else {
                $error = "Subiramo.";
            }
        } else {
            $error = "Invalid username or selected role.";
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
    <title>Login</title>
    <link rel="stylesheet" href="https://cloudflare.com">
    <style>
        * {
            margin: 0;
            padding: 0;
            box-sizing: border-box;
        }
        body {
            font-family: Arial, Helvetica, sans-serif;
            background: linear-gradient(135deg, #0b2626 0%, #154343 50%, #0d1117 100%);
            min-height: 100vh;
            display: flex;
            align-items: center;
            justify-content: center;
            padding: 20px;
        }
        .login-card {
            width: 100%;
            max-width: 420px;
            background: #ffffff;
            padding: 32px 30px;
            border-radius: 10px;
            box-shadow: 0 10px 25px rgba(0, 0, 0, 0.45);
        }
        .brand-header {
            text-align: center;
            margin-bottom: 22px;
        }
        .brand-header i {
            font-size: 28px;
            color: #0b2626;
        }
        .brand-header h2 {
            color: #0b2626;
            margin-top: 6px;
            font-size: 24px;
        }
        .brand-header span {
            color: #2ecc3b;
        }
        .error-box {
            background-color: #fee2e2;
            color: #b91c1c;
            border: 1px solid #fecaca;
            padding: 10px 12px;
            border-radius: 5px;
            font-size: 13px;
            font-weight: bold;
            margin-bottom: 16px;
            text-align: center;
        }
        .form-group {
            margin-bottom: 16px;
        }
        label {
            display: block;
            font-weight: bold;
            font-size: 13px;
            color: #1e293b;
            margin-bottom: 6px;
        }
        input, select {
            width: 100%;
            padding: 11px 12px;
            border: 1px solid #cbd5e1;
            border-radius: 5px;
            font-size: 14px;
            outline: none;
        }
        input:focus, select:focus {
            border-color: #2ecc3b;
            box-shadow: 0 0 0 2px rgba(46, 204, 59, 0.2);
        }
        .btn-login {
            width: 100%;
            padding: 12px;
            background-color: #ff4500;
            color: #ffffff;
            border: none;
            border-radius: 5px;
            font-size: 15px;
            font-weight: bold;
            cursor: pointer;
            margin-top: 8px;
            transition: background-color 0.2s ease;
        }
        .btn-login:hover {
            background-color: #e03d00;
        }
        .footer-links {
            text-align: center;
            margin-top: 18px;
            font-size: 13px;
        }
        .footer-links a {
            color: #0b2626;
            text-decoration: none;
            font-weight: bold;
        }
        .footer-links a:hover {
            text-decoration: underline;
        }
    </style>
</head>
<body>

<div class="login-card">
    <div class="brand-header">
        <i class="fa-solid fa-warehouse"></i>
        <h2>BUY<span> AND</span> SELL</h2>
    </div>

    <?php if ($error !== ""): ?>
        <div class="error-box"><?= htmlspecialchars($error) ?></div>
    <?php endif; ?>

    <form method="POST" action="">
        <div class="form-group">
            <label for="username">USERNAME</label>
            <input type="text" id="username" name="USERNAME" placeholder="e.g, fred" required>
        </div>

        <div class="form-group">
            <label for="role_id">ROLE</label>
            <select id="role_id" name="ROLE_ID" required>
                <option value="">Select Your Role</option>
                <option value="1">1 - Admin</option>
                <option value="2">2 - Seller</option>
                <option value="3">3 - Buyer</option>
                <option value="4">4 - Verifier</option>
            </select>
        </div>

        <div class="form-group">
            <label for="password">PASSWORD</label>
            <input type="password" id="password" name="PASSWORD" placeholder="Enter your password" required>
        </div>

        <button type="submit" class="btn-login">
            <i class="fa-solid fa-right-to-bracket"></i> LOGIN
        </button>
    </form>

    <div class="footer-links">
        <a href="signup.php">Signup</a>
    </div>
</div>

</body>
</html>
