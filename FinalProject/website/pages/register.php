<?php

// ==========================================
// RWANDA AGROCONNECT - USER REGISTRATION
// ==========================================

require_once __DIR__ . '/../includes/session.php';
require_once __DIR__ . '/../config/database.php';


// ==========================================
// INITIALIZE VARIABLES
// ==========================================

$errors = [];

$fullName = '';
$email = '';
$phoneNumber = '';


// ==========================================
// GENERATE CSRF TOKEN
// ==========================================

if (empty($_SESSION['csrf_token'])) {
    $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
}


// ==========================================
// PROCESS REGISTRATION FORM
// ==========================================

if ($_SERVER['REQUEST_METHOD'] === 'POST') {

    // Retrieve form information

    $fullName = trim($_POST['full_name'] ?? '');
    $email = strtolower(trim($_POST['email'] ?? ''));
    $phoneNumber = trim($_POST['phone_number'] ?? '');

    $password = $_POST['password'] ?? '';
    $confirmPassword = $_POST['confirm_password'] ?? '';

    $csrfToken = $_POST['csrf_token'] ?? '';


    // ======================================
    // VALIDATE CSRF TOKEN
    // ======================================

    if (
        !is_string($csrfToken) ||
        !hash_equals($_SESSION['csrf_token'], $csrfToken)
    ) {
        $errors[] = 'Invalid form submission. Please refresh the page.';
    }


    // ======================================
    // VALIDATE FULL NAME
    // ======================================

    if ($fullName === '') {

        $errors[] = 'Full name is required.';

    } elseif (strlen($fullName) > 100) {

        $errors[] = 'Full name cannot exceed 100 characters.';

    }


    // ======================================
    // VALIDATE EMAIL
    // ======================================

    if ($email === '') {

        $errors[] = 'Email address is required.';

    } elseif (!filter_var($email, FILTER_VALIDATE_EMAIL)) {

        $errors[] = 'Please enter a valid email address.';

    } elseif (strlen($email) > 150) {

        $errors[] = 'Email address is too long.';

    }


    // ======================================
    // VALIDATE PHONE NUMBER
    // ======================================

    if (strlen($phoneNumber) > 20) {

        $errors[] = 'Phone number cannot exceed 20 characters.';

    }


    // ======================================
    // VALIDATE PASSWORD
    // ======================================

    if (strlen($password) < 8) {

        $errors[] = 'Password must contain at least 8 characters.';

    }

    if ($password !== $confirmPassword) {

        $errors[] = 'Passwords do not match.';

    }


    // ======================================
    // CREATE USER ACCOUNT
    // ======================================

    if (empty($errors)) {

        $passwordHash = password_hash(
            $password,
            PASSWORD_DEFAULT
        );

        if ($passwordHash === false) {

            $errors[] = 'Unable to secure your password. Please try again.';

        } else {

            try {

                // Start Oracle transaction

                $userId = null;

                $insertUser = "
                    INSERT INTO AGRO_USERS (
                        FULL_NAME,
                        EMAIL,
                        PHONE_NUMBER,
                        PASSWORD_HASH
                    )
                    VALUES (
                        :full_name,
                        :email,
                        :phone_number,
                        :password_hash
                    )
                    RETURNING USER_ID INTO :user_id
                ";

                $statement = oci_parse($conn, $insertUser);

                oci_bind_by_name(
                    $statement,
                    ':full_name',
                    $fullName
                );

                oci_bind_by_name(
                    $statement,
                    ':email',
                    $email
                );

                oci_bind_by_name(
                    $statement,
                    ':phone_number',
                    $phoneNumber
                );

                oci_bind_by_name(
                    $statement,
                    ':password_hash',
                    $passwordHash
                );

                oci_bind_by_name(
                    $statement,
                    ':user_id',
                    $userId,
                    -1,
                    SQLT_INT
                );


                // Insert user without committing yet

                if (!oci_execute($statement, OCI_NO_AUTO_COMMIT)) {

                    throw new Exception('User registration failed.');

                }

                oci_free_statement($statement);


                // ==================================
                // ASSIGN FARMER ROLE
                // ==================================

                $assignRole = "
                    INSERT INTO AGRO_USER_ROLES (
                        USER_ID,
                        ROLE_ID
                    )
                    SELECT
                        :user_id,
                        ROLE_ID
                    FROM AGRO_ROLES
                    WHERE ROLE_NAME = 'FARMER'
                ";

                $roleStatement = oci_parse($conn, $assignRole);

                oci_bind_by_name(
                    $roleStatement,
                    ':user_id',
                    $userId
                );


                if (!oci_execute($roleStatement, OCI_NO_AUTO_COMMIT)) {

                    throw new Exception('Unable to assign farmer role.');

                }


                if (oci_num_rows($roleStatement) !== 1) {

                    throw new Exception('Farmer role could not be found.');

                }

                oci_free_statement($roleStatement);


                // ==================================
                // COMMIT TRANSACTION
                // ==================================

                if (!oci_commit($conn)) {

                    throw new Exception('Unable to complete registration.');

                }


                // Clear CSRF token after successful registration

                unset($_SESSION['csrf_token']);


                // Redirect to login page

                header('Location: login.php?registered=1');

                exit;


            } catch (Throwable $e) {

                oci_rollback($conn);

                error_log(
                    'Registration error: ' . $e->getMessage()
                );

                $errors[] = 'Registration could not be completed. Please check your details and try again.';

            }

        }

    }

}

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Farmer Registration | Rwanda AgroConnect</title>

    <link rel="stylesheet" href="../assets/css/style.css">

</head>

<body>

<section class="section">

    <div class="container">

        <h2 class="section-title">
            Create Your Farmer Account
        </h2>

        <p class="section-description">
            Join Rwanda AgroConnect and explore agricultural market information.
        </p>


        <!-- DISPLAY ERRORS -->

        <?php if (!empty($errors)): ?>

            <div class="form-errors">

                <?php foreach ($errors as $error): ?>

                    <p>
                        <?php echo htmlspecialchars($error, ENT_QUOTES, 'UTF-8'); ?>
                    </p>

                <?php endforeach; ?>

            </div>

        <?php endif; ?>


        <!-- REGISTRATION FORM -->

        <form method="POST" action="register.php">

            <input
                type="hidden"
                name="csrf_token"
                value="<?php echo htmlspecialchars($_SESSION['csrf_token'], ENT_QUOTES, 'UTF-8'); ?>"
            >


            <div class="form-group">

                <label for="full_name">
                    Full Name
                </label>

                <input
                    type="text"
                    id="full_name"
                    name="full_name"
                    maxlength="100"
                    value="<?php echo htmlspecialchars($fullName, ENT_QUOTES, 'UTF-8'); ?>"
                    required
                >

            </div>


            <div class="form-group">

                <label for="email">
                    Email Address
                </label>

                <input
                    type="email"
                    id="email"
                    name="email"
                    maxlength="150"
                    value="<?php echo htmlspecialchars($email, ENT_QUOTES, 'UTF-8'); ?>"
                    required
                >

            </div>


            <div class="form-group">

                <label for="phone_number">
                    Phone Number (Optional)
                </label>

                <input
                    type="tel"
                    id="phone_number"
                    name="phone_number"
                    maxlength="20"
                    value="<?php echo htmlspecialchars($phoneNumber, ENT_QUOTES, 'UTF-8'); ?>"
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
                    minlength="8"
                    required
                >

            </div>


            <div class="form-group">

                <label for="confirm_password">
                    Confirm Password
                </label>

                <input
                    type="password"
                    id="confirm_password"
                    name="confirm_password"
                    minlength="8"
                    required
                >

            </div>


            <button type="submit" class="btn btn-primary">
                Create Account
            </button>

        </form>


        <p>
            Already have an account?

            <a href="login.php">
                Login here
            </a>
        </p>

    </div>

</section>

</body>

</html>