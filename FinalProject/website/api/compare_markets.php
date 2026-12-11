<?php

// ==========================================
// RWANDA AGROCONNECT - MARKET COMPARISON API
// ==========================================

require_once __DIR__ . '/../includes/auth.php';

header('Content-Type: application/json; charset=utf-8');


// ==========================================
// JSON RESPONSE HELPER
// ==========================================

function sendJson(int $status, array $data, $conn = null): void
{
    if ($conn !== null) {
        oci_close($conn);
    }

    http_response_code($status);

    echo json_encode($data, JSON_INVALID_UTF8_SUBSTITUTE);

    exit;
}


// ==========================================
// AUTHORIZATION
// ==========================================

if (!isLoggedIn()) {
    sendJson(401, [
        'success' => false,
        'message' => 'Please log in to access market intelligence.'
    ]);
}

if (!hasRole('FARMER')) {
    sendJson(403, [
        'success' => false,
        'message' => 'You are not authorized to access this feature.'
    ]);
}


// ==========================================
// ACCEPT POST REQUESTS ONLY
// ==========================================

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    sendJson(405, [
        'success' => false,
        'message' => 'Only POST requests are allowed.'
    ]);
}


// ==========================================
// VALIDATE CSRF TOKEN
// ==========================================


$csrfToken = $_SERVER['HTTP_X_CSRF_TOKEN'] ?? '';

if (
    !is_string($csrfToken) ||
    empty($_SESSION['csrf_token']) ||
    !hash_equals($_SESSION['csrf_token'], $csrfToken)
) {
    sendJson(403, [
        'success' => false,
        'message' => 'Invalid security token. Refresh the page and try again.'
    ]);
}


// ==========================================
// READ INPUT PARAMETERS
// ==========================================

$productId = filter_input(INPUT_POST, 'product_id', FILTER_VALIDATE_INT);

$originDistrict = isset($_POST['origin_district']) && is_string($_POST['origin_district'])
    ? trim($_POST['origin_district'])
    : '';

$fromDate = isset($_POST['from_date']) && is_string($_POST['from_date'])
    ? trim($_POST['from_date'])
    : '';

$toDate = isset($_POST['to_date']) && is_string($_POST['to_date'])
    ? trim($_POST['to_date'])
    : '';

$asOfDate = isset($_POST['as_of_date']) && is_string($_POST['as_of_date'])
    ? trim($_POST['as_of_date'])
    : '';


// ==========================================
// VALIDATE BASIC INPUTS
// ==========================================

if ($productId === false || $productId === null || $productId < 1) {
    sendJson(400, [
        'success' => false,
        'message' => 'Please select a valid agricultural product.'
    ]);
}

if ($originDistrict === '' || strlen($originDistrict) > 100) {
    sendJson(400, [
        'success' => false,
        'message' => 'Please select a valid origin district.'
    ]);
}


// ==========================================
// VALIDATE DATE FORMAT
// ==========================================

$validDate = function (string $date): bool {

    $parsedDate = DateTime::createFromFormat('!Y-m-d', $date);

    if (!$parsedDate) {
        return false;
    }

    $errors = DateTime::getLastErrors();

    if (
        $errors !== false &&
        ($errors['warning_count'] > 0 || $errors['error_count'] > 0)
    ) {
        return false;
    }

    return $parsedDate->format('Y-m-d') === $date;
};


if (
    !$validDate($fromDate) ||
    !$validDate($toDate) ||
    !$validDate($asOfDate)
) {
    sendJson(400, [
        'success' => false,
        'message' => 'Please provide valid dates.'
    ]);
}

if ($fromDate > $toDate) {
    sendJson(400, [
        'success' => false,
        'message' => 'Start date cannot be after end date.'
    ]);
}

$today = date('Y-m-d');

if (
    $fromDate > $today ||
    $toDate > $today ||
    $asOfDate > $today
) {
    sendJson(400, [
        'success' => false,
        'message' => 'Future dates are not allowed.'
    ]);
}


// ==========================================
// DATABASE CONNECTION
// ==========================================

require_once __DIR__ . '/../config/database.php';


// ==========================================
// VERIFY PRODUCT, DISTRICT AND DATASET DATES
// ==========================================

$validationSql = "
    SELECT
        (
            SELECT COUNT(*)
            FROM AGRO_PRODUCTS
            WHERE PRODUCT_ID = :product_id
        ) AS PRODUCT_EXISTS,

        (
            SELECT COUNT(*)
            FROM AGRO_MARKETS
            WHERE UPPER(TRIM(DISTRICT)) = UPPER(:origin_district)
              AND IS_NATIONAL_AGGREGATE = 'N'
        ) AS DISTRICT_EXISTS,

        (
            SELECT TO_CHAR(MIN(PRICE_DATE), 'YYYY-MM-DD')
            FROM AGRO_MARKET_PRICES
        ) AS MIN_PRICE_DATE,

        (
            SELECT TO_CHAR(MAX(PRICE_DATE), 'YYYY-MM-DD')
            FROM AGRO_MARKET_PRICES
        ) AS MAX_PRICE_DATE

    FROM DUAL
";

$validationStatement = oci_parse($conn, $validationSql);

if (!$validationStatement) {
    error_log('Market comparison validation query parsing failed.');

    sendJson(500, [
        'success' => false,
        'message' => 'Unable to validate market comparison inputs.'
    ], $conn);
}

oci_bind_by_name($validationStatement, ':product_id', $productId);
oci_bind_by_name($validationStatement, ':origin_district', $originDistrict);

if (!oci_execute($validationStatement)) {
    error_log('Market comparison input validation query failed.');

    oci_free_statement($validationStatement);

    sendJson(500, [
        'success' => false,
        'message' => 'Unable to validate market comparison inputs.'
    ], $conn);
}

$validation = oci_fetch_assoc($validationStatement);

oci_free_statement($validationStatement);

if (!$validation) {
    sendJson(500, [
        'success' => false,
        'message' => 'Unable to verify market comparison inputs.'
    ], $conn);
}


// ==========================================
// CHECK PRODUCT EXISTS
// ==========================================

if ((int) $validation['PRODUCT_EXISTS'] === 0) {
    sendJson(400, [
        'success' => false,
        'message' => 'The selected agricultural product does not exist.'
    ], $conn);
}


// ==========================================
// CHECK DISTRICT EXISTS
// ==========================================

if ((int) $validation['DISTRICT_EXISTS'] === 0) {
    sendJson(400, [
        'success' => false,
        'message' => 'The selected origin district does not exist.'
    ], $conn);
}


// ==========================================
// CHECK HISTORICAL DATA AVAILABILITY
// ==========================================

$earliestDate = $validation['MIN_PRICE_DATE'];
$latestDate = $validation['MAX_PRICE_DATE'];

if (!$earliestDate || !$latestDate) {
    sendJson(500, [
        'success' => false,
        'message' => 'Historical market price data is unavailable.'
    ], $conn);
}

if ($fromDate > $latestDate || $toDate < $earliestDate) {
    sendJson(400, [
        'success' => false,
        'message' => 'The selected date range does not overlap available historical price data.'
    ], $conn);
}


// ==========================================
// CALL ORACLE PL/SQL PROCEDURE
// ==========================================

$sql = "
    BEGIN
        PKG_AGRO_MARKET_INTELLIGENCE.PR_COMPARE_MARKETS(
            :product_id,
            :origin_district,
            TO_DATE(:from_date, 'YYYY-MM-DD'),
            TO_DATE(:to_date, 'YYYY-MM-DD'),
            TO_DATE(:as_of_date, 'YYYY-MM-DD'),
            :results
        );
    END;
";

$statement = oci_parse($conn, $sql);

if (!$statement) {
    error_log('Market comparison procedure parsing failed.');

    sendJson(500, [
        'success' => false,
        'message' => 'Unable to prepare market comparison.'
    ], $conn);
}


// ==========================================
// BIND INPUT PARAMETERS
// ==========================================

$results = oci_new_cursor($conn);

oci_bind_by_name($statement, ':product_id', $productId);

oci_bind_by_name($statement, ':origin_district', $originDistrict);

oci_bind_by_name($statement, ':from_date', $fromDate);

oci_bind_by_name($statement, ':to_date', $toDate);

oci_bind_by_name($statement, ':as_of_date', $asOfDate);

oci_bind_by_name($statement, ':results', $results, -1, OCI_B_CURSOR);


// ==========================================
// EXECUTE PROCEDURE
// ==========================================

if (!oci_execute($statement)) {
    error_log('Market comparison procedure execution failed.');

    oci_free_statement($statement);

    sendJson(500, [
        'success' => false,
        'message' => 'Market comparison could not be completed.'
    ], $conn);
}

if (!oci_execute($results)) {
    error_log('Market comparison cursor execution failed.');

    oci_free_statement($results);
    oci_free_statement($statement);

    sendJson(500, [
        'success' => false,
        'message' => 'Unable to retrieve market comparison results.'
    ], $conn);
}


// ==========================================
// FETCH MARKET RESULTS
// ==========================================

$markets = [];

while ($row = oci_fetch_assoc($results)) {

    $markets[] = [

        'market_id' => (int) $row['MARKET_ID'],

        'market_name' => $row['MARKET_NAME'],

        'district' => $row['DISTRICT'],

        'province' => $row['PROVINCE'],

        'average_price' => $row['AVG_ESTIMATED_CLOSE_PRICE'] !== null
            ? (float) $row['AVG_ESTIMATED_CLOSE_PRICE']
            : null,

        'transport_cost_per_kg' => $row['TRANSPORT_COST_PER_KG'] !== null
            ? (float) $row['TRANSPORT_COST_PER_KG']
            : null

    ];
}


// ==========================================
// RELEASE DATABASE RESOURCES
// ==========================================

oci_free_statement($results);

oci_free_statement($statement);

oci_close($conn);


// ==========================================
// RETURN JSON RESPONSE
// ==========================================

echo json_encode([

    'success' => true,

    'total_markets' => count($markets),

    'markets' => $markets

], JSON_INVALID_UTF8_SUBSTITUTE);

?>