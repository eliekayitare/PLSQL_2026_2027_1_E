
<?php
$username = "MOTO_SALES";
$password = "MOTO1212";
$connection_string = "localhost:1521/XEPDB1";

$conn = oci_connect(
    $username,
    $password,
    $connection_string,
    "AL32UTF8"
);

if (!$conn) {
    $error = oci_error();
    die("Connection failed: " . $error['message']);
}

?>