<?php

// ==========================================
// RWANDA AGROCONNECT - AUTHENTICATION HELPERS
// ==========================================

require_once __DIR__ . '/session.php';


// ==========================================
// CHECK WHETHER USER IS LOGGED IN
// ==========================================

function isLoggedIn(): bool
{
    return isset($_SESSION['user_id']);
}


// ==========================================
// REQUIRE AUTHENTICATION
// ==========================================

function requireLogin(): void
{
    if (!isLoggedIn()) {
        header('Location: /pages/login.php');
        exit;
    }
}


// ==========================================
// CHECK USER ROLE
// ==========================================

function hasRole(string $role): bool
{
    if (!isLoggedIn()) {
        return false;
    }

    return isset($_SESSION['role'])
        && $_SESSION['role'] === strtoupper($role);
}


// ==========================================
// REQUIRE SPECIFIC ROLE
// ==========================================

function requireRole(string $role): void
{
    requireLogin();

    if (!hasRole($role)) {
        http_response_code(403);

        exit('Access denied. You are not authorized to access this page.');
    }
}


// ==========================================
// GET CURRENT USER INFORMATION
// ==========================================

function currentUser(): ?array
{
    if (!isLoggedIn()) {
        return null;
    }

    return [
        'user_id' => $_SESSION['user_id'],
        'full_name' => $_SESSION['full_name'] ?? null,
        'email' => $_SESSION['email'] ?? null,
        'role' => $_SESSION['role'] ?? null
    ];
}

?>