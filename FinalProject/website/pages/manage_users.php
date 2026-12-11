<?php

// ==========================================
// RWANDA AGROCONNECT - USER ROLE MANAGEMENT
// ==========================================

require_once __DIR__ . '/../includes/auth.php';
require_once __DIR__ . '/../config/database.php';

requireRole('ADMINISTRATOR');

$user = currentUser();

// ==========================================
// CSRF PROTECTION
// ==========================================

if (empty($_SESSION['csrf_token'])) {
    $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
}

$csrfToken = $_SESSION['csrf_token'];

$message = '';
$messageType = '';

// ==========================================
// GET ROLE IDS
// ==========================================

$roleIds = [];

$roleQuery = oci_parse(
    $conn,
    "SELECT ROLE_ID, ROLE_NAME
     FROM AGRO_ROLES
     WHERE ROLE_NAME IN (
        'FARMER',
        'AGRICULTURE_OFFICER',
        'ADMINISTRATOR'
     )"
);

if ($roleQuery && oci_execute($roleQuery)) {

    while ($row = oci_fetch_assoc($roleQuery)) {
        $roleIds[$row['ROLE_NAME']] = (int) $row['ROLE_ID'];
    }

    oci_free_statement($roleQuery);
}

// ==========================================
// PROCESS ROLE CHANGES
// ==========================================

if ($_SERVER['REQUEST_METHOD'] === 'POST') {

    $submittedToken = $_POST['csrf_token'] ?? '';

    if (
        !is_string($submittedToken) ||
        !hash_equals($csrfToken, $submittedToken)
    ) {

        $message = 'Invalid security token. Please refresh the page.';
        $messageType = 'error';

    } else {

        $action = $_POST['action'] ?? '';

        $targetUserId = filter_var(
            $_POST['user_id'] ?? null,
            FILTER_VALIDATE_INT
        );

        if (!$targetUserId || $targetUserId <= 0) {

            $message = 'Invalid user selected.';
            $messageType = 'error';

        } elseif ($targetUserId === (int) $user['user_id']) {

            $message = 'You cannot change your own role.';
            $messageType = 'error';

        } elseif (
            !isset($roleIds['FARMER']) ||
            !isset($roleIds['AGRICULTURE_OFFICER']) ||
            !isset($roleIds['ADMINISTRATOR'])
        ) {

            $message = 'Required system roles could not be found.';
            $messageType = 'error';

        } else {

            // Retrieve target user's current role.

            $checkSql = "
                SELECT
                    U.USER_ID,
                    U.FULL_NAME,
                    R.ROLE_NAME
                FROM AGRO_USERS U
                JOIN AGRO_USER_ROLES UR
                    ON U.USER_ID = UR.USER_ID
                JOIN AGRO_ROLES R
                    ON UR.ROLE_ID = R.ROLE_ID
                WHERE U.USER_ID = :user_id
            ";

            $checkStatement = oci_parse($conn, $checkSql);

            oci_bind_by_name(
                $checkStatement,
                ':user_id',
                $targetUserId
            );

            $checkSuccess = oci_execute($checkStatement);

            $targetUser = $checkSuccess
                ? oci_fetch_assoc($checkStatement)
                : false;

            oci_free_statement($checkStatement);

            if (!$targetUser) {

                $message = 'User account not found.';
                $messageType = 'error';

            } elseif ($targetUser['ROLE_NAME'] === 'ADMINISTRATOR') {

                $message = 'Administrator roles cannot be changed here.';
                $messageType = 'error';

            } else {

                $oldRoleId = null;
                $newRoleId = null;
                $newRoleName = '';

                if (
                    $action === 'grant_officer' &&
                    $targetUser['ROLE_NAME'] === 'FARMER'
                ) {

                    $oldRoleId = $roleIds['FARMER'];
                    $newRoleId = $roleIds['AGRICULTURE_OFFICER'];
                    $newRoleName = 'AGRICULTURE_OFFICER';

                } elseif (
                    $action === 'revoke_officer' &&
                    $targetUser['ROLE_NAME'] === 'AGRICULTURE_OFFICER'
                ) {

                    $oldRoleId = $roleIds['AGRICULTURE_OFFICER'];
                    $newRoleId = $roleIds['FARMER'];
                    $newRoleName = 'FARMER';

                } else {

                    $message = 'This role change is not permitted.';
                    $messageType = 'error';
                }

                // Execute permitted role change.

                if ($newRoleId !== null) {

                    $updateSql = "
                        UPDATE AGRO_USER_ROLES
                        SET ROLE_ID = :new_role_id
                        WHERE USER_ID = :user_id
                        AND ROLE_ID = :old_role_id
                    ";

                    $updateStatement = oci_parse(
                        $conn,
                        $updateSql
                    );

                    oci_bind_by_name(
                        $updateStatement,
                        ':new_role_id',
                        $newRoleId
                    );

                    oci_bind_by_name(
                        $updateStatement,
                        ':user_id',
                        $targetUserId
                    );

                    oci_bind_by_name(
                        $updateStatement,
                        ':old_role_id',
                        $oldRoleId
                    );

                    $updated = oci_execute(
                        $updateStatement,
                        OCI_NO_AUTO_COMMIT
                    );

                    if (
                        $updated &&
                        oci_num_rows($updateStatement) === 1
                    ) {

                        if (oci_commit($conn)) {

                            $message = htmlspecialchars(
                                $targetUser['FULL_NAME'],
                                ENT_QUOTES,
                                'UTF-8'
                            ) . ' successfully assigned the ' .
                            $newRoleName . ' role.';

                            $messageType = 'success';

                        } else {

                            oci_rollback($conn);

                            $message = 'Could not save the role change.';
                            $messageType = 'error';
                        }

                    } else {

                        oci_rollback($conn);

                        $message = 'Role change failed. Please try again.';
                        $messageType = 'error';
                    }

                    oci_free_statement($updateStatement);
                }
            }
        }
    }
}

// ==========================================
// FETCH ALL USERS
// ==========================================

$users = [];

$usersSql = "
    SELECT
        U.USER_ID,
        U.FULL_NAME,
        U.EMAIL,
        U.ACCOUNT_STATUS,
        U.CREATED_AT,
        R.ROLE_NAME
    FROM AGRO_USERS U
    JOIN AGRO_USER_ROLES UR
        ON U.USER_ID = UR.USER_ID
    JOIN AGRO_ROLES R
        ON UR.ROLE_ID = R.ROLE_ID
    ORDER BY U.USER_ID
";

$usersStatement = oci_parse($conn, $usersSql);

if ($usersStatement && oci_execute($usersStatement)) {

    while ($row = oci_fetch_assoc($usersStatement)) {
        $users[] = $row;
    }

    oci_free_statement($usersStatement);
}

oci_close($conn);

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>User Management | Rwanda AgroConnect</title>

    <link rel="stylesheet" href="../assets/css/style.css">

    <style>
        .management-table {
            width: 100%;
            border-collapse: collapse;
            margin-top: 25px;
            background: white;
        }

        .management-table th,
        .management-table td {
            padding: 14px;
            border-bottom: 1px solid #ddd;
            text-align: left;
        }

        .management-table th {
            background: #f2f5f2;
        }

        .management-table form {
            margin: 0;
        }

        .role-badge {
            display: inline-block;
            padding: 6px 10px;
            border-radius: 5px;
            background: #e8f2e8;
            font-size: 13px;
        }

        .message {
            padding: 14px;
            margin: 20px 0;
            border-radius: 5px;
        }

        .message.success {
            background: #e5f5e9;
            color: #176b35;
        }

        .message.error {
            background: #fde8e8;
            color: #a32121;
        }

        .table-container {
            overflow-x: auto;
        }
    </style>

</head>

<body>

<header class="header">

    <div class="container">

        <nav class="navbar">

            <a href="../index.php" class="logo">
                Rwanda AgroConnect
            </a>

            <div class="nav-links">

                <a href="admin_dashboard.php">Dashboard</a>

                <a href="logout.php">Logout</a>

            </div>

        </nav>

    </div>

</header>

<main>

    <section class="section">

        <div class="container">

            <h1>User Management</h1>

            <p class="section-description">
                Manage user permissions and Agriculture Officer roles.
            </p>

            <?php if ($message !== ''): ?>

                <div class="message <?php echo $messageType; ?>">
                    <?php echo $message; ?>
                </div>

            <?php endif; ?>

            <h2>Registered Users</h2>

            <p>
                Administrators can grant or revoke Agriculture Officer
                permissions. Administrator accounts are protected.
            </p>

            <div class="table-container">

                <table class="management-table">

                    <thead>

                        <tr>
                            <th>User ID</th>
                            <th>Full Name</th>
                            <th>Email</th>
                            <th>Role</th>
                            <th>Account Status</th>
                            <th>Action</th>
                        </tr>

                    </thead>

                    <tbody>

                    <?php foreach ($users as $registeredUser): ?>

                        <tr>

                            <td>
                                <?php echo (int) $registeredUser['USER_ID']; ?>
                            </td>

                            <td>
                                <?php echo htmlspecialchars(
                                    $registeredUser['FULL_NAME'],
                                    ENT_QUOTES,
                                    'UTF-8'
                                ); ?>
                            </td>

                            <td>
                                <?php echo htmlspecialchars(
                                    $registeredUser['EMAIL'],
                                    ENT_QUOTES,
                                    'UTF-8'
                                ); ?>
                            </td>

                            <td>
                                <span class="role-badge">
                                    <?php echo htmlspecialchars(
                                        $registeredUser['ROLE_NAME'],
                                        ENT_QUOTES,
                                        'UTF-8'
                                    ); ?>
                                </span>
                            </td>

                            <td>
                                <?php echo htmlspecialchars(
                                    $registeredUser['ACCOUNT_STATUS'],
                                    ENT_QUOTES,
                                    'UTF-8'
                                ); ?>
                            </td>

                            <td>

                                <?php if (
                                    (int) $registeredUser['USER_ID']
                                    === (int) $user['user_id']
                                ): ?>

                                    Your account

                                <?php elseif (
                                    $registeredUser['ROLE_NAME'] === 'ADMINISTRATOR'
                                ): ?>

                                    Protected

                                <?php else: ?>

                                    <form method="POST">

                                        <input
                                            type="hidden"
                                            name="csrf_token"
                                            value="<?php echo htmlspecialchars(
                                                $csrfToken,
                                                ENT_QUOTES,
                                                'UTF-8'
                                            ); ?>"
                                        >

                                        <input
                                            type="hidden"
                                            name="user_id"
                                            value="<?php echo (int) $registeredUser['USER_ID']; ?>"
                                        >

                                        <?php if (
                                            $registeredUser['ROLE_NAME'] === 'FARMER'
                                        ): ?>

                                            <button
                                                type="submit"
                                                name="action"
                                                value="grant_officer"
                                                class="btn btn-primary"
                                            >
                                                Grant Officer Role
                                            </button>

                                        <?php elseif (
                                            $registeredUser['ROLE_NAME'] === 'AGRICULTURE_OFFICER'
                                        ): ?>

                                            <button
                                                type="submit"
                                                name="action"
                                                value="revoke_officer"
                                                class="btn btn-primary"
                                            >
                                                Revoke Officer Role
                                            </button>

                                        <?php endif; ?>

                                    </form>

                                <?php endif; ?>

                            </td>

                        </tr>

                    <?php endforeach; ?>

                    </tbody>

                </table>

            </div>

        </div>

    </section>

</main>

<footer class="footer">

    <div class="container">

        <p>
            &copy; <?php echo date('Y'); ?> Rwanda AgroConnect.
        </p>

    </div>

</footer>

</body>

</html>
