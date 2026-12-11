<?php

// ==========================================
// RWANDA AGROCONNECT - PRICE ANALYSIS API
// ==========================================

require_once __DIR__ . '/../includes/session.php';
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
        'message' => 'Please log in to access price analysis.'
    ]);
}

$allowedRoles = [
    'FARMER',
    'AGRICULTURE_OFFICER',
    'ADMINISTRATOR'
];

if (!in_array(currentUser()['role'] ?? '', $allowedRoles, true)) {
    sendJson(403, [
        'success' => false,
        'message' => 'You are not authorized to access price analysis.'
    ]);
}


// ==========================================
// POST REQUEST ONLY
// ==========================================

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    sendJson(405, [
        'success' => false,
        'message' => 'Only POST requests are allowed.'
    ]);
}


// ==========================================
// CSRF VALIDATION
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
// READ JSON REQUEST
// ==========================================

$input = json_decode(file_get_contents('php://input'), true);

if (!is_array($input)) {
    sendJson(400, [
        'success' => false,
        'message' => 'Invalid JSON request.'
    ]);
}

$productId = filter_var(
    $input['product_id'] ?? null,
    FILTER_VALIDATE_INT
);

$marketId = filter_var(
    $input['market_id'] ?? null,
    FILTER_VALIDATE_INT
);

$fromDate = isset($input['from_date']) && is_string($input['from_date'])
    ? trim($input['from_date'])
    : '';

$toDate = isset($input['to_date']) && is_string($input['to_date'])
    ? trim($input['to_date'])
    : '';


// ==========================================
// VALIDATE IDS
// ==========================================

if ($productId === false || $productId === null || $productId < 1) {
    sendJson(400, [
        'success' => false,
        'message' => 'Please select a valid product.'
    ]);
}

if ($marketId === false || $marketId === null || $marketId < 1) {
    sendJson(400, [
        'success' => false,
        'message' => 'Please select a valid market.'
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
        (
            $errors['warning_count'] > 0 ||
            $errors['error_count'] > 0
        )
    ) {
        return false;
    }

    return $parsedDate->format('Y-m-d') === $date;
};

if (!$validDate($fromDate) || !$validDate($toDate)) {
    sendJson(400, [
        'success' => false,
        'message' => 'Please provide valid dates.'
    ]);
}

if ($fromDate > $toDate) {
    sendJson(400, [
        'success' => false,
        'message' => 'The start date cannot be after the end date.'
    ]);
}

$today = date('Y-m-d');

if ($fromDate > $today || $toDate > $today) {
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
// VERIFY PRODUCT, MARKET AND AVAILABLE DATES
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
            WHERE MARKET_ID = :market_id
              AND IS_NATIONAL_AGGREGATE = 'N'
        ) AS MARKET_EXISTS,

        (
            SELECT TO_CHAR(MIN(PRICE_DATE), 'YYYY-MM-DD')
            FROM AGRO_MARKET_PRICES
            WHERE PRODUCT_ID = :product_id
        ) AS MIN_PRICE_DATE,

        (
            SELECT TO_CHAR(MAX(PRICE_DATE), 'YYYY-MM-DD')
            FROM AGRO_MARKET_PRICES
            WHERE PRODUCT_ID = :product_id
        ) AS MAX_PRICE_DATE

    FROM DUAL
";

$validationStatement = oci_parse($conn, $validationSql);

if (!$validationStatement) {
    error_log('Price analysis validation query parsing failed.');

    sendJson(500, [
        'success' => false,
        'message' => 'Unable to validate price analysis inputs.'
    ], $conn);
}

oci_bind_by_name($validationStatement, ':product_id', $productId);
oci_bind_by_name($validationStatement, ':market_id', $marketId);

if (!oci_execute($validationStatement)) {

    error_log('Price analysis validation query execution failed.');

    oci_free_statement($validationStatement);

    sendJson(500, [
        'success' => false,
        'message' => 'Unable to validate price analysis inputs.'
    ], $conn);
}

$validation = oci_fetch_assoc($validationStatement);

oci_free_statement($validationStatement);

if (!$validation) {
    sendJson(500, [
        'success' => false,
        'message' => 'Unable to verify price analysis inputs.'
    ], $conn);
}


// ==========================================
// CHECK PRODUCT
// ==========================================

if ((int) $validation['PRODUCT_EXISTS'] === 0) {
    sendJson(400, [
        'success' => false,
        'message' => 'The selected product does not exist.'
    ], $conn);
}


// ==========================================
// CHECK MARKET
// ==========================================

if ((int) $validation['MARKET_EXISTS'] === 0) {
    sendJson(400, [
        'success' => false,
        'message' => 'The selected market does not exist.'
    ], $conn);
}


// ==========================================
// CHECK AVAILABLE HISTORICAL DATES
// ==========================================

$earliestDate = $validation['MIN_PRICE_DATE'];
$latestDate = $validation['MAX_PRICE_DATE'];

if (!$earliestDate || !$latestDate) {
    sendJson(400, [
        'success' => false,
        'message' => 'No historical prices are available for this product.'
    ], $conn);
}

if ($fromDate > $latestDate || $toDate < $earliestDate) {
    sendJson(400, [
        'success' => false,
        'message' => 'The selected date range does not overlap available historical data.'
    ], $conn);
}


// ==========================================
// HELPER: EXECUTE ORACLE ANALYTICS CURSOR
// ==========================================

function fetchAnalytics(
    $conn,
    string $sql,
    array $bindings,
    string $operation
): array {

    $statement = oci_parse($conn, $sql);

    if (!$statement) {
        error_log($operation . ': Oracle statement parsing failed.');

        throw new RuntimeException(
            'Unable to prepare ' . $operation . '.'
        );
    }

    $cursor = oci_new_cursor($conn);

    if (!$cursor) {
        oci_free_statement($statement);

        throw new RuntimeException(
            'Unable to prepare ' . $operation . ' results.'
        );
    }

    foreach ($bindings as $name => &$value) {
        oci_bind_by_name($statement, $name, $value);
    }

    unset($value);

    oci_bind_by_name(
        $statement,
        ':results',
        $cursor,
        -1,
        OCI_B_CURSOR
    );

    if (!oci_execute($statement)) {

        error_log($operation . ': Oracle procedure execution failed.');

        oci_free_statement($cursor);
        oci_free_statement($statement);

        throw new RuntimeException(
            $operation . ' could not be completed.'
        );
    }

    if (!oci_execute($cursor)) {

        error_log($operation . ': Oracle cursor execution failed.');

        oci_free_statement($cursor);
        oci_free_statement($statement);

        throw new RuntimeException(
            'Unable to retrieve ' . $operation . ' results.'
        );
    }

    $rows = [];

    while ($row = oci_fetch_assoc($cursor)) {
        $rows[] = $row;
    }

    oci_free_statement($cursor);
    oci_free_statement($statement);

    return $rows;
}


// ==========================================
// CALL THREE PL/SQL ANALYTICS PROCEDURES
// ==========================================

try {

    // --------------------------------------
    // 1. MONTHLY PRICE TREND
    // --------------------------------------

    $monthlySql = "
        BEGIN
            PKG_AGRO_ANALYTICS.PR_MONTHLY_PRICE_TREND(
                :product_id,
                :market_id,
                TO_DATE(:from_date, 'YYYY-MM-DD'),
                TO_DATE(:to_date, 'YYYY-MM-DD'),
                :results
            );
        END;
    ";

    $monthlyRows = fetchAnalytics(
        $conn,
        $monthlySql,
        [
            ':product_id' => $productId,
            ':market_id' => $marketId,
            ':from_date' => $fromDate,
            ':to_date' => $toDate
        ],
        'Monthly price trend'
    );


    // --------------------------------------
    // 2. PROVINCE PRICE COMPARISON
    // --------------------------------------

    $provinceSql = "
        BEGIN
            PKG_AGRO_ANALYTICS.PR_PROVINCE_PRICE_COMPARISON(
                :product_id,
                TO_DATE(:from_date, 'YYYY-MM-DD'),
                TO_DATE(:to_date, 'YYYY-MM-DD'),
                :results
            );
        END;
    ";

    $provinceRows = fetchAnalytics(
        $conn,
        $provinceSql,
        [
            ':product_id' => $productId,
            ':from_date' => $fromDate,
            ':to_date' => $toDate
        ],
        'Province price comparison'
    );


    // --------------------------------------
    // 3. MARKET PRICE RANKING
    // --------------------------------------

    $rankingSql = "
        BEGIN
            PKG_AGRO_ANALYTICS.PR_MARKET_PRICE_RANKING(
                :product_id,
                TO_DATE(:from_date, 'YYYY-MM-DD'),
                TO_DATE(:to_date, 'YYYY-MM-DD'),
                :results
            );
        END;
    ";

    $rankingRows = fetchAnalytics(
        $conn,
        $rankingSql,
        [
            ':product_id' => $productId,
            ':from_date' => $fromDate,
            ':to_date' => $toDate
        ],
        'Market price ranking'
    );


    // ======================================
// FORMAT MONTHLY TREND
// ======================================

$monthlyTrend = [];

foreach ($monthlyRows as $row) {

    $monthlyTrend[] = [
        'PRICE_MONTH' => $row['PRICE_MONTH'],

        'AVG_ESTIMATED_CLOSE_PRICE' =>
            $row['AVG_ESTIMATED_CLOSE_PRICE'] !== null
                ? (float) $row['AVG_ESTIMATED_CLOSE_PRICE']
                : null,

        'MIN_ESTIMATED_CLOSE_PRICE' =>
            $row['MIN_ESTIMATED_CLOSE_PRICE'] !== null
                ? (float) $row['MIN_ESTIMATED_CLOSE_PRICE']
                : null,

        'MAX_ESTIMATED_CLOSE_PRICE' =>
            $row['MAX_ESTIMATED_CLOSE_PRICE'] !== null
                ? (float) $row['MAX_ESTIMATED_CLOSE_PRICE']
                : null,

        'PRICE_OBSERVATIONS' =>
            (int) $row['PRICE_OBSERVATIONS'],

        'PREVIOUS_MONTH_AVG_PRICE' =>
            $row['PREVIOUS_MONTH_AVG_PRICE'] !== null
                ? (float) $row['PREVIOUS_MONTH_AVG_PRICE']
                : null,

        'MONTHLY_CHANGE_PERCENT' =>
            $row['MONTHLY_CHANGE_PERCENT'] !== null
                ? (float) $row['MONTHLY_CHANGE_PERCENT']
                : null
    ];
}


// ======================================
// FORMAT PROVINCE COMPARISON
// ======================================

$provinceComparison = [];

foreach ($provinceRows as $row) {

    $provinceComparison[] = [
        'PROVINCE' => $row['PROVINCE'],

        'NUMBER_OF_MARKETS' =>
            (int) $row['NUMBER_OF_MARKETS'],

        'PRICE_OBSERVATIONS' =>
            (int) $row['PRICE_OBSERVATIONS'],

        'AVG_ESTIMATED_CLOSE_PRICE' =>
            $row['AVG_ESTIMATED_CLOSE_PRICE'] !== null
                ? (float) $row['AVG_ESTIMATED_CLOSE_PRICE']
                : null,

        'LOWEST_ESTIMATED_CLOSE_PRICE' =>
            $row['LOWEST_ESTIMATED_CLOSE_PRICE'] !== null
                ? (float) $row['LOWEST_ESTIMATED_CLOSE_PRICE']
                : null,

        'HIGHEST_ESTIMATED_CLOSE_PRICE' =>
            $row['HIGHEST_ESTIMATED_CLOSE_PRICE'] !== null
                ? (float) $row['HIGHEST_ESTIMATED_CLOSE_PRICE']
                : null
    ];
}


// ======================================
// FORMAT MARKET RANKING
// ======================================

$marketRanking = [];

foreach ($rankingRows as $row) {

    $marketRanking[] = [
        'MARKET_ID' => (int) $row['MARKET_ID'],

        'MARKET_NAME' => $row['MARKET_NAME'],

        'DISTRICT' => $row['DISTRICT'],

        'PROVINCE' => $row['PROVINCE'],

        'PRICE_OBSERVATIONS' =>
            (int) $row['PRICE_OBSERVATIONS'],

        'AVG_ESTIMATED_CLOSE_PRICE' =>
            $row['AVG_ESTIMATED_CLOSE_PRICE'] !== null
                ? (float) $row['AVG_ESTIMATED_CLOSE_PRICE']
                : null,

        'LOWEST_ESTIMATED_CLOSE_PRICE' =>
            $row['LOWEST_ESTIMATED_CLOSE_PRICE'] !== null
                ? (float) $row['LOWEST_ESTIMATED_CLOSE_PRICE']
                : null,

        'HIGHEST_ESTIMATED_CLOSE_PRICE' =>
            $row['HIGHEST_ESTIMATED_CLOSE_PRICE'] !== null
                ? (float) $row['HIGHEST_ESTIMATED_CLOSE_PRICE']
                : null,

        'MARKET_RANK' => (int) $row['MARKET_RANK']
    ];
}

    // ======================================
    // RELEASE DATABASE CONNECTION
    // ======================================

    oci_close($conn);

    // ======================================
    // RETURN JSON RESPONSE
    // ======================================

    echo json_encode([
        'success' => true,
        'data' => [
            'monthly_trend' => $monthlyTrend,
            'province_comparison' => $provinceComparison,
            'market_ranking' => $marketRanking
        ]
    ], JSON_INVALID_UTF8_SUBSTITUTE);

    exit;

} catch (Throwable $error) {

    error_log(
        'Price Analysis API Error: ' . $error->getMessage()
    );

    sendJson(500, [
        'success' => false,
        'message' => 'Price analysis could not be completed. Please try again.'
    ], $conn);
}