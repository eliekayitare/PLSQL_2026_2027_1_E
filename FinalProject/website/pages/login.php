<?php

// ==========================================
// RWANDA AGROCONNECT - USER LOGIN
// ==========================================

require_once __DIR__ . '/../includes/session.php';
require_once __DIR__ . '/../config/database.php';


// ==========================================
// INITIALIZE VARIABLES
// ==========================================

$errors = [];
$email = '';


// ==========================================
// CHECK REGISTRATION SUCCESS
// ==========================================

$registered = isset($_GET['registered'])
    && $_GET['registered'] === '1';


// ==========================================
// GENERATE CSRF TOKEN
// ==========================================

if (empty($_SESSION['csrf_token'])) {
    $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
}


// ==========================================
// PROCESS LOGIN FORM
// ==========================================

if ($_SERVER['REQUEST_METHOD'] === 'POST') {

    $email = strtolower(trim($_POST['email'] ?? ''));
    $password = $_POST['password'] ?? '';
    $csrfToken = $_POST['csrf_token'] ?? '';

    // Validate CSRF token

    if (
        !is_string($csrfToken) ||
        !hash_equals($_SESSION['csrf_token'], $csrfToken)
    ) {
        $errors[] = 'Invalid form submission. Please refresh the page.';
    }

    // Validate email

    if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
        $errors[] = 'Please enter a valid email address.';
    }

    if ($password === '') {
        $errors[] = 'Password is required.';
    }


    // ======================================
    // AUTHENTICATE USER
    // ======================================

    if (empty($errors)) {

        $sql = "
            SELECT
                U.USER_ID,
                U.FULL_NAME,
                U.EMAIL,
                U.PASSWORD_HASH,
                U.ACCOUNT_STATUS,
                R.ROLE_NAME
            FROM AGRO_USERS U
            JOIN AGRO_USER_ROLES UR
                ON U.USER_ID = UR.USER_ID
            JOIN AGRO_ROLES R
                ON UR.ROLE_ID = R.ROLE_ID
            WHERE LOWER(U.EMAIL) = :email
        ";

        $statement = oci_parse($conn, $sql);

        oci_bind_by_name($statement, ':email', $email);

        $result = oci_execute($statement);

        if ($result) {

            $user = oci_fetch_assoc($statement);

            if (
                $user &&
                $user['ACCOUNT_STATUS'] === 'ACTIVE' &&
                password_verify($password, $user['PASSWORD_HASH'])
            ) {

                // Regenerate session ID after authentication

                session_regenerate_id(true);

                // Store authenticated user information

                $_SESSION['user_id'] = $user['USER_ID'];
                $_SESSION['full_name'] = $user['FULL_NAME'];
                $_SESSION['email'] = $user['EMAIL'];
                $_SESSION['role'] = $user['ROLE_NAME'];

                // Generate a new CSRF token

                $_SESSION['csrf_token'] = bin2hex(random_bytes(32));

                // Release database resources

                oci_free_statement($statement);
                oci_close($conn);

                // Redirect according to user role

                switch ($_SESSION['role']) {

                    case 'FARMER':
                        header('Location: dashboard.php');
                        exit;

                    case 'AGRICULTURE_OFFICER':
                        header('Location: officer_dashboard.php');
                        exit;

                    case 'ADMINISTRATOR':
                        header('Location: admin_dashboard.php');
                        exit;

                    default:
                        $_SESSION = [];
                        session_destroy();

                        http_response_code(403);
                        exit('Access denied. Invalid user role.');

                }

            } else {

                $errors[] = 'Invalid email or password, or your account is inactive.';

            }

        } else {

            error_log('Login database query failed: ' . oci_error($statement)['message']);

            $errors[] = 'Unable to process your login. Please try again.';

        }

        oci_free_statement($statement);

    }

}

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Login | Rwanda AgroConnect</title>

    <link rel="stylesheet" href="../assets/css/style.css">

</head>

<body>

<section class="section">

    <div class="container">

        <h2 class="section-title">
            Welcome Back
        </h2>

        <p class="section-description">
            Login to access Rwanda AgroConnect.
        </p>


        <?php if ($registered): ?>

            <div class="form-success">
                Registration successful! You can now log in.
            </div>

        <?php endif; ?>


        <?php if (!empty($errors)): ?>

            <div class="form-errors">

                <?php foreach ($errors as $error): ?>

                    <p>
                        <?php echo htmlspecialchars($error, ENT_QUOTES, 'UTF-8'); ?>
                    </p>

                <?php endforeach; ?>

            </div>

        <?php endif; ?>


        <form method="POST" action="login.php">

            <input
                type="hidden"
                name="csrf_token"
                value="<?php echo htmlspecialchars($_SESSION['csrf_token'], ENT_QUOTES, 'UTF-8'); ?>"
            >

            <div class="form-group">

                <label for="email">
                    Email Address
                </label>

                <input
                    type="email"
                    id="email"
                    name="email"
                    value="<?php echo htmlspecialchars($email, ENT_QUOTES, 'UTF-8'); ?>"
                    required
                >

            </div>


            <div class="form-group">

                <label for="password">
                    Password
                </label>

                <input
                    type="password"
                    id="password"
                    name="password"
                    required
                >

            </div>


            <button type="submit" class="btn btn-primary">
                Login
            </button>

        </form>


        <p>
            Don't have an account?

            <a href="register.php">
                Register here
            </a>
        </p>

    </div>

</section>

</body>

</html>