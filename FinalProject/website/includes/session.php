<?php

// ==========================================
// RWANDA AGROCONNECT - SESSION MANAGEMENT
// ==========================================

// Configure secure session settings

ini_set('session.use_only_cookies', 1);
ini_set('session.use_strict_mode', 1);

session_set_cookie_params([
    'lifetime' => 0,
    'path' => '/',
    'domain' => '',
    'secure' => false,
    'httponly' => true,
    'samesite' => 'Lax'
]);

// Start session if one is not already active

if (session_status() === PHP_SESSION_NONE) {
    session_start();
}

?>