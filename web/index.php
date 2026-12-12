<?php
session_start();
if (!isset($_SESSION['user_id'])) {
    header("Location: login_form.php");
    exit();
}
require 'connection.php';
?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Buy and Selle Moto System</title>
    <style>
        * {
            margin: 0;
            padding: 0;
            box-sizing: border-box;
        }

        body {
            font-family: Arial, Helvetica, sans-serif;
            color: #ffffff;
            background-color: #0d1117;
        }
        .navbar {
            display: flex;
            align-items: center;
            justify-content: space-between;
            height: 60px;
            background: linear-gradient(90deg, #0b2626 0%, #154343 50%, #0b2626 100%);
            padding-left: 15px;
            border-bottom: 1px solid rgba(255, 255, 255, 0.1);
        }

        .nav-left {
            display: flex;
            align-items: center;
            height: 100%;
        }

        .brand {
            display: flex;
            align-items: center;
            gap: 8px;
            text-decoration: none;
            font-size: 20px;
            font-weight: bold;
            color: #c6e600;
            margin-right: 25px;
        }

        .brand i {
            color: #ffffff;
            font-size: 18px;
        }

        .nav-links {
            display: flex;
            list-style: none;
            height: 100%;
        }

        .nav-links li {
            height: 100%;
        }

        .nav-links a {
            display: flex;
            align-items: center;
            height: 100%;
            padding: 0 18px;
            text-decoration: none;
            color: #ffffff;
            font-size: 13px;
            font-weight: 600;
            letter-spacing: 0.5px;
            transition: background-color 0.2s ease;
        }

        .nav-links a.active {
            background-color: #2ecc3b;
            color: #ffffff;
        }

        .nav-links a:hover:not(.active) {
            background-color: rgba(255, 255, 255, 0.1);
        }
.login-btn {
            display: flex;
            align-items: center;
            justify-content: center;
            gap: 8px;
            height: 100%;
            padding: 0 28px;
            background-color: #ff4500;
            color: #000000;
            text-decoration: none;
            font-size: 14px;
            font-weight: bold;
            letter-spacing: 0.5px;
            transition: background-color 0.2s ease;
        }

        .login-btn:hover {
            background-color: #e03d00;
        }

        /* Hero Section */
        .hero {
            position: relative;
            width: 100%;
            min-height: calc(100vh - 60px);
            background-image: linear-gradient(
                to right,
                rgba(0, 0, 0, 0.92) 0%,
                rgba(0, 0, 0, 0.72) 45%,
                rgba(0, 0, 0, 0.35) 100%
            ),
            url('moto.jpg');
            background-size: cover;
            background-position: center;
            display: flex;
            align-items: center;
            padding: 60px 40px;
        }

        .hero-content {
            max-width: 680px;
        }

        .hero-title {
            font-family: Georgia, 'Times New Roman', serif;
            font-size: 56px;
            font-weight: bold;
            line-height: 1.2;
            margin-bottom: 35px;
            color: #ffffff;
        }

        .hero-subtitle {
            font-size: 19px;
            line-height: 1.7;
            color: #f1f5f9;
            margin-bottom: 30px;
        }

        .highlight-brand {
            color: #c6e600;
            font-weight: 600;
        }

        .badge-100 {
            display: inline-block;
            background-color: #2ecc3b;
            color: #ffffff;
            font-size: 28px;
            font-weight: 500;
            padding: 8px 18px;
            border-radius: 5px;
            margin-top: 10px;
        }
        @media (max-width: 768px) {
            .nav-links {
                display: none;
            }
            .hero-title {
                font-size: 38px;
            }
            .hero-subtitle {
                font-size: 16px;
            }
        }
        .search-box {
    display: flex;
    gap: 8px;
    margin-top: 25px;
    max-width: 500px;
}

.search-box input {
    flex: 1;
    padding: 12px 15px;
    border: none;
    border-radius: 5px;
    font-size: 14px;
    outline: none;
    
}

.search-box button {
    padding: 12px 22px;
    background-color: #14333ac2;
    color: #ffffff;
    border: none;
    border-radius: 5px;
    font-weight: bold;
    cursor: pointer;
}

.search-box button:hover {
    background-color: #70b876;
}

    </style>
</head>
<body>
    <nav class="navbar">
        <div class="nav-left">
            <a href="index.html" class="brand">
                <i class="fa-solid fa-warehouse"></i>
                <span>Buy Sell Admin</span>
            </a>
            <ul class="nav-links">
                <li><a href="index.php" class="active">HOME</a></li>
                <li><a href="signup.php">USERS</a></li>
                <li><a href="moto_view2.php">MOTORCYCLES</a></li>
                <li><a href="sales_view2.php">SALES</a></li>
                <li><a href="payments_form.php">PAYMENTS</a></li>
                <li><a href="auditings_veiw.php">LOGS CHECK</a></li>
                <li><a href="analytics.php">ANALYTICALS</a></li>
            </ul>
        </div>
        <a href="logout.php" class="login-btn">
            <i class="fa-solid fa-user-plus"></i>
            <span>LOGOUT</span>
        </a>
    </nav>
    <header class="hero"><div class="hero-content">
<!-- <form action="bike_veiw.php" method="GET" class="search-box">
    <input type="text" name="q" placeholder="Search brand, model, year, fuel type, price..."  maxlength="100">
    <button type="submit">SEARCH</button>
</form> -->
            <h1 class="hero-title">Buy and Sell Used Motorcycles Our Service!!</h1>
            <div class="hero-subtitle">
                <p>You can Buy and Sell moto with <span class="highlight-brand">With Us</span> .</p>
                <p>Best way to have your own moto or money</p>
            </div>
            <div class="badge-100">100%</div>
        </div>
    </header>

</body>
</html>
