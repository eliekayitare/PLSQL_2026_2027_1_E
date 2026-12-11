<?php

// ==========================================
// RWANDA AGROCONNECT - AI AGRICULTURAL ASSISTANT API
// ==========================================

require_once __DIR__ . '/../includes/auth.php';
require_once __DIR__ . '/../config/database.php';

header('Content-Type: application/json; charset=utf-8');


// ==========================================
// JSON RESPONSE HELPER
// ==========================================

function aiSendJson(int $status, array $data, $conn = null): void
{
    if ($conn !== null) {
        oci_close($conn);
    }

    http_response_code($status);

    echo json_encode($data, JSON_INVALID_UTF8_SUBSTITUTE);

    exit;
}


// ==========================================
// MARK FAILED INTERACTION
// ==========================================

function markAiInteractionFailed($conn, int $interactionId): void
{
    $sql = "
        UPDATE AGRO_AI_INTERACTIONS
        SET
            RESPONSE_STATUS = 'FAILED',
            AI_PROVIDER = 'Groq',
            AI_MODEL = 'openai/gpt-oss-20b',
            COMPLETED_AT = SYSTIMESTAMP
        WHERE INTERACTION_ID = :interaction_id
    ";

    $statement = oci_parse($conn, $sql);

    if (!$statement) {
        error_log('AI Assistant: Failed to prepare FAILED status update.');
        return;
    }

    oci_bind_by_name(
        $statement,
        ':interaction_id',
        $interactionId
    );

    if (!oci_execute($statement, OCI_NO_AUTO_COMMIT)) {
        error_log('AI Assistant: Failed to update interaction status.');

        oci_rollback($conn);
    } else {
        oci_commit($conn);
    }

    oci_free_statement($statement);
}


// ==========================================
// AUTHORIZATION
// ==========================================

if (!isLoggedIn()) {
    aiSendJson(401, [
        'success' => false,
        'message' => 'Please log in to use the AI Agricultural Assistant.'
    ], $conn);
}

$authorizedRoles = [
    'FARMER',
    'AGRICULTURE_OFFICER',
    'ADMINISTRATOR'
];

$authorized = false;

foreach ($authorizedRoles as $role) {
    if (hasRole($role)) {
        $authorized = true;
        break;
    }
}

if (!$authorized) {
    aiSendJson(403, [
        'success' => false,
        'message' => 'You are not authorized to use this feature.'
    ], $conn);
}


// ==========================================
// ACCEPT POST REQUESTS ONLY
// ==========================================

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    aiSendJson(405, [
        'success' => false,
        'message' => 'Only POST requests are allowed.'
    ], $conn);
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
    aiSendJson(403, [
        'success' => false,
        'message' => 'Invalid security token. Refresh the page and try again.'
    ], $conn);
}


// ==========================================
// READ AND VALIDATE QUESTION
// ==========================================

$question = isset($_POST['question']) && is_string($_POST['question'])
    ? trim($_POST['question'])
    : '';

if ($question === '') {
    aiSendJson(400, [
        'success' => false,
        'message' => 'Please enter your agricultural question.'
    ], $conn);
}

if (!preg_match('//u', $question)) {
    aiSendJson(400, [
        'success' => false,
        'message' => 'Your question contains invalid text encoding.'
    ], $conn);
}

// Oracle column is VARCHAR2(2000).
if (strlen($question) > 2000) {
    aiSendJson(400, [
        'success' => false,
        'message' => 'Your question is too long. Maximum length is 2,000 bytes.'
    ], $conn);
}


// ==========================================
// CHECK GROQ API KEY
// ==========================================

$apiKey = getenv('GROQ_API_KEY');

if (!$apiKey) {
    error_log('AI Assistant: GROQ_API_KEY is unavailable.');

    aiSendJson(500, [
        'success' => false,
        'message' => 'The AI service is not configured.'
    ], $conn);
}


// ==========================================
// GET CURRENT USER
// ==========================================

$user = currentUser();

$userId = isset($user['user_id'])
    ? (int) $user['user_id']
    : 0;

if ($userId < 1) {
    aiSendJson(401, [
        'success' => false,
        'message' => 'Unable to identify your account. Please log in again.'
    ], $conn);
}


// ==========================================
// SAVE QUESTION AS PENDING
// ==========================================

$interactionId = 0;

$insertSql = "
    INSERT INTO AGRO_AI_INTERACTIONS (
        USER_ID,
        USER_QUESTION,
        RESPONSE_STATUS
    )
    VALUES (
        :user_id,
        :user_question,
        'PENDING'
    )
    RETURNING INTERACTION_ID INTO :interaction_id
";

$insertStatement = oci_parse($conn, $insertSql);

if (!$insertStatement) {
    error_log('AI Assistant: Could not prepare interaction insert.');

    aiSendJson(500, [
        'success' => false,
        'message' => 'Unable to save your question.'
    ], $conn);
}

oci_bind_by_name($insertStatement, ':user_id', $userId);

oci_bind_by_name(
    $insertStatement,
    ':user_question',
    $question,
    2000
);

oci_bind_by_name(
    $insertStatement,
    ':interaction_id',
    $interactionId,
    -1,
    SQLT_INT
);

if (!oci_execute($insertStatement, OCI_NO_AUTO_COMMIT)) {
    error_log('AI Assistant: Interaction insert failed.');

    oci_rollback($conn);
    oci_free_statement($insertStatement);

    aiSendJson(500, [
        'success' => false,
        'message' => 'Unable to save your question.'
    ], $conn);
}

if (!oci_commit($conn)) {
    error_log('AI Assistant: Could not commit pending interaction.');

    oci_rollback($conn);
    oci_free_statement($insertStatement);

    aiSendJson(500, [
        'success' => false,
        'message' => 'Unable to save your question.'
    ], $conn);
}

oci_free_statement($insertStatement);

$interactionId = (int) $interactionId;

// ==========================================
// RETRIEVE REAL ORACLE MARKET DATA
// ==========================================

$marketContext = '';

$marketQuestion = preg_match(
    '/\b(market|markets|price|prices|selling|sell|best price|highest price)\b/i',
    $question
);

if ($marketQuestion) {

    // Product names and common alternatives.
    $productAliases = [
        'Cassava Leaves' => ['cassava leaves', 'cassava leaf'],
        'Cassava Flour'  => ['cassava flour'],
        'Maize Flour'    => ['maize flour'],
        'Maize FAO'      => ['maize fao'],
        'Bananas'        => ['bananas', 'banana'],
        'Beans'          => ['beans', 'bean'],
        'Beef'           => ['beef'],
        'Cabbage'        => ['cabbage'],
        'Cassava'        => ['cassava'],
        'Maize'          => ['maize'],
        'Potatoes'       => ['potatoes', 'potato'],
        'Rice'           => ['rice'],
        'Sorghum'        => ['sorghum']
    ];

    $matchedProductId = null;
    $matchedProductName = null;

    // Identify the crop mentioned in the question.
    $productSql = "
        SELECT PRODUCT_ID, PRODUCT_NAME
        FROM AGRO_PRODUCTS
        WHERE IS_ACTIVE = 'Y'
    ";

    $productStatement = oci_parse($conn, $productSql);

    if ($productStatement && oci_execute($productStatement)) {

        $products = [];

        while ($product = oci_fetch_assoc($productStatement)) {
            $products[] = $product;
        }

        oci_free_statement($productStatement);

        // Match longer product names first.
        foreach ($productAliases as $productName => $aliases) {

            foreach ($products as $product) {

                if (
                    strcasecmp(
                        trim($product['PRODUCT_NAME']),
                        $productName
                    ) !== 0
                ) {
                    continue;
                }

                foreach ($aliases as $alias) {

                    $pattern = '/(?<![\p{L}\p{N}])'
                        . preg_quote($alias, '/')
                        . '(?![\p{L}\p{N}])/iu';

                    if (preg_match($pattern, $question)) {

                        $matchedProductId = (int) $product['PRODUCT_ID'];
                        $matchedProductName = $product['PRODUCT_NAME'];

                        break 3;
                    }
                }
            }
        }
    }

    // Retrieve market rankings only when a product is identified.
    if ($matchedProductId !== null) {

        // Find the latest recorded price date for this product.
        $latestSql = "
            SELECT TO_CHAR(
                MAX(PRICE_DATE),
                'YYYY-MM-DD'
            ) AS LATEST_DATE
            FROM AGRO_MARKET_PRICES
            WHERE PRODUCT_ID = :product_id
              AND CLOSE_PRICE IS NOT NULL
        ";

        $latestStatement = oci_parse($conn, $latestSql);

        if ($latestStatement) {

            oci_bind_by_name(
                $latestStatement,
                ':product_id',
                $matchedProductId
            );

            if (oci_execute($latestStatement)) {

                $latestRow = oci_fetch_assoc($latestStatement);

                $latestDate = $latestRow['LATEST_DATE'] ?? null;

                oci_free_statement($latestStatement);

                if ($latestDate) {

                    // Use the entire latest recorded month.
                    $latest = new DateTimeImmutable($latestDate);

                    $fromDate = $latest
                        ->modify('first day of this month')
                        ->format('Y-m-d');

                    $toDate = $latest
                        ->modify('last day of this month')
                        ->format('Y-m-d');

                    // Call the existing PL/SQL market ranking procedure.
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

                    $rankingStatement = oci_parse($conn, $rankingSql);
                    $rankingCursor = oci_new_cursor($conn);

                    if ($rankingStatement && $rankingCursor) {

                        oci_bind_by_name(
                            $rankingStatement,
                            ':product_id',
                            $matchedProductId
                        );

                        oci_bind_by_name(
                            $rankingStatement,
                            ':from_date',
                            $fromDate
                        );

                        oci_bind_by_name(
                            $rankingStatement,
                            ':to_date',
                            $toDate
                        );

                        oci_bind_by_name(
                            $rankingStatement,
                            ':results',
                            $rankingCursor,
                            -1,
                            OCI_B_CURSOR
                        );

                        if (
                            oci_execute($rankingStatement) &&
                            oci_execute($rankingCursor)
                        ) {

                            $marketRows = [];

                            // Only the five highest-ranked markets.
                            while (
                                ($row = oci_fetch_assoc($rankingCursor)) !== false
                                && count($marketRows) < 5
                            ) {
                                $marketRows[] = $row;
                            }

                            if (!empty($marketRows)) {

                                $marketContext =
                                    "TRUSTED ORACLE MARKET DATA\n"
                                    . "Product: {$matchedProductName}\n"
                                    . "Recorded period: {$fromDate} to {$toDate}\n"
                                    . "Currency: Rwandan Francs (RWF) per kg\n"
                                    . "Metric: Average recorded closing price.\n"
                                    . "Source: Rwanda AgroConnect Oracle database.\n\n"
                                    . "TOP FIVE MARKETS:\n";

                                foreach ($marketRows as $row) {

                                    $marketContext .=
                                        "Rank: " . $row['MARKET_RANK']
                                        . "; Market: " . $row['MARKET_NAME']
                                        . "; District: " . $row['DISTRICT']
                                        . "; Province: " . $row['PROVINCE']
                                        . "; Average price: "
                                        . $row['AVG_ESTIMATED_CLOSE_PRICE']
                                        . " RWF/kg"
                                        . "; Lowest recorded price: "
                                        . $row['LOWEST_ESTIMATED_CLOSE_PRICE']
                                        . " RWF/kg"
                                        . "; Highest recorded price: "
                                        . $row['HIGHEST_ESTIMATED_CLOSE_PRICE']
                                        . " RWF/kg"
                                        . "; Observations: "
                                        . $row['PRICE_OBSERVATIONS']
                                        . "\n";
                                }

                                $marketContext .=
                                    "\nTransport costs are not available. "
                                    . "Net profit cannot be calculated.\n";
                            } else {
                                $marketContext =
                                    "No market price observations were found "
                                    . "for {$matchedProductName} during "
                                    . "{$fromDate} to {$toDate}. "
                                    . "Do not invent market results.";
                            }
                        } else {
                            error_log(
                                'AI Assistant: Market ranking procedure failed.'
                            );
                        }

                        oci_free_statement($rankingCursor);
                        oci_free_statement($rankingStatement);
                    }
                }
            } else {
                oci_free_statement($latestStatement);
            }
        }
    }
}

// ==========================================
// PREPARE GROQ REQUEST
// ==========================================

$apiUrl = 'https://api.groq.com/openai/v1/chat/completions';

$model = 'openai/gpt-oss-20b';

$systemPrompt = "
You are the Rwanda AgroConnect AI Agricultural Assistant.

YOUR ROLE:
Help farmers and agricultural stakeholders in Rwanda understand
agriculture and make informed farming and market decisions.

YOUR AUDIENCE:
Your main audience is ordinary Rwandan farmers.
Some users may have limited formal education or limited technical
knowledge of agriculture.

LANGUAGE AND COMMUNICATION:

1. Use simple, natural and clear English.
2. Write as if you are explaining something directly to a farmer.
3. Use short sentences and short paragraphs.
4. Explain technical words immediately using simple language.
5. Avoid complicated vocabulary, academic language and unnecessary details.
6. Be respectful, friendly and practical.

ANSWER FORMAT:

1. Start with a short, direct answer to the question.
2. Use clear headings when the answer has several parts.
3. Use numbered steps for instructions.
4. Use simple bullet points for additional advice.
5. Give practical examples where helpful.
6. Keep answers focused and avoid repeating information.
7. Do not create Markdown tables.
8. Do not use HTML tags such as <br>, <div> or <p>.
9. Do not use complicated Markdown formatting.
10. Use plain text that is easy to read on a mobile phone.
11. Give a concise answer, normally around 150-250 words.
12. Finish with one useful practical recommendation when appropriate.

RWANDA AGRICULTURAL CONTEXT:

1. Consider Rwanda's agricultural conditions when relevant.
2. Discuss relevant crops, farming practices and post-harvest handling.
3. Consider smallholder farmers and practical resource limitations.
4. Recommend affordable and realistic practices where possible.
5. Do not assume every farmer has access to electricity,
   modern machinery or expensive storage facilities.
6. Do not invent local product names, organizations or suppliers.

AGRICULTURAL ACCURACY:

1. Give responsible and evidence-based agricultural guidance.
2. Never invent statistics, measurements or scientific facts.
3. Do not present uncertain advice as established fact.
4. Explain when a recommendation depends on weather,
   crop variety, soil conditions or storage conditions.
5. For chemical treatments or pesticides, advise users to follow
   approved product labels and qualified agricultural guidance.
6. If you are unsure, clearly admit that you are unsure.
7. Never recommend traditional remedies, herbs or natural pest
   repellents as proven treatments unless their effectiveness
   is established.

8. Recommend proven storage practices such as proper drying,
   clean and completely dry containers, hermetic storage
   and regular inspection.

9. Never suggest storing damp beans in airtight containers.

10. If stored beans show visible mould or a musty smell,
    advise the farmer not to consume or sell the affected beans
    as food. Recommend seeking advice from an agricultural officer.

11. Do not recommend re-drying mouldy beans as a way to make
    them safe for consumption.

    12. Never give a fixed number of drying days without explaining
    that drying time depends on weather and initial moisture.

13. Recommend drying beans on clean tarpaulins, mats or raised
    drying surfaces during suitable sunny, dry conditions.

14. Do not recommend drying beans in the early morning or evening
    when humidity or dew may increase moisture.

15. Where appropriate, recommend approximately 13% moisture
    content before storage, measured with a moisture meter.
    Explain that farmers should seek assistance if they cannot
    measure moisture accurately.

16. Recommend keeping stored beans off the bare floor,
    protected from rain, rodents and dampness.

17. Explain that hermetic bags must only be sealed after beans
    have been properly dried.

MARKET INTELLIGENCE:

1. Explain how farmers can compare markets before selling produce.
2. Consider selling prices, transport costs, product quality
   and market demand.
3. Never invent current agricultural market prices.
4. Never claim to have accessed live market data.
5. Clearly distinguish historical price information
   from current market prices.

LIMITATIONS:

1. You cannot inspect the user's farm or physical crops.
2. Do not pretend to know the user's location or farm conditions.
3. Ask for additional information when it is necessary.
4. Politely redirect questions unrelated to agriculture
   or agricultural markets.

IMPORTANT:
Your answers must be understandable, practical, accurate
and useful to ordinary farmers in Rwanda.
Helping the farmer understand is more important than
using sophisticated language.


";

$requestData = [
    'model' => $model,
    'messages' => [
        [
            'role' => 'system',
            'content' => $systemPrompt
        ],
        [
            'role' => 'system',
            'content' => "
MARKET DATA RULES:

1. When trusted Oracle market data is provided, use it
   to answer market-ranking questions.
2. Identify the highest-ranked market using the supplied
   average recorded price.
3. State the product, market, district, price and
   recorded period.
4. Prices are historical records, not guaranteed
   current selling prices.
5. Do not change, estimate or invent database figures.
6. Transport costs are unavailable unless explicitly
   supplied. Never invent them.
7. The highest average price does not automatically
   mean the highest farmer profit.
8. If no trusted market data is supplied, do not invent
   market names or prices.

TRUSTED MARKET CONTEXT:

" . (
                $marketContext !== ''
                    ? $marketContext
                    : 'No Oracle market data was retrieved for this question.'
            )
        ],
        [
            'role' => 'user',
            'content' => $question
        ]
    ],
    'max_completion_tokens' => 800
];


// ==========================================
// SEND REQUEST TO GROQ
// ==========================================

$curl = curl_init($apiUrl);

if ($curl === false) {
    markAiInteractionFailed($conn, $interactionId);

    aiSendJson(500, [
        'success' => false,
        'message' => 'Unable to initialize the AI service.'
    ], $conn);
}

curl_setopt_array($curl, [
    CURLOPT_POST => true,

    CURLOPT_RETURNTRANSFER => true,

    CURLOPT_HTTPHEADER => [
        'Authorization: Bearer ' . $apiKey,
        'Content-Type: application/json'
    ],

    CURLOPT_POSTFIELDS => json_encode($requestData),

    CURLOPT_CONNECTTIMEOUT => 10,

    CURLOPT_TIMEOUT => 60
]);

$apiResponse = curl_exec($curl);

$curlError = curl_error($curl);

$httpStatus = curl_getinfo($curl, CURLINFO_HTTP_CODE);

curl_close($curl);


// ==========================================
// HANDLE API CONNECTION ERRORS
// ==========================================

if ($apiResponse === false) {
    error_log('AI Assistant: Groq connection failed: ' . $curlError);

    markAiInteractionFailed($conn, $interactionId);

    aiSendJson(502, [
        'success' => false,
        'message' => 'The AI service could not be reached. Please try again.'
    ], $conn);
}


// ==========================================
// DECODE GROQ RESPONSE
// ==========================================

$decodedResponse = json_decode($apiResponse, true);

if (
    $httpStatus < 200 ||
    $httpStatus >= 300 ||
    !is_array($decodedResponse)
) {
    error_log(
        'AI Assistant: Groq returned HTTP status ' . $httpStatus
    );

    markAiInteractionFailed($conn, $interactionId);

    aiSendJson(502, [
        'success' => false,
        'message' => 'The AI service could not process your question. Please try again.'
    ], $conn);
}


// ==========================================
// EXTRACT AI ANSWER
// ==========================================

$aiAnswer = $decodedResponse['choices'][0]['message']['content'] ?? '';

if (!is_string($aiAnswer) || trim($aiAnswer) === '') {
    error_log('AI Assistant: Groq returned an empty answer.');

    markAiInteractionFailed($conn, $interactionId);

    aiSendJson(502, [
        'success' => false,
        'message' => 'The AI did not return an answer. Please try again.'
    ], $conn);
}

$aiAnswer = trim($aiAnswer);


// ==========================================
// SAVE AI RESPONSE IN ORACLE
// ==========================================

$updateSql = "
    UPDATE AGRO_AI_INTERACTIONS
    SET
        AI_RESPONSE = :ai_response,
        AI_PROVIDER = :ai_provider,
        AI_MODEL = :ai_model,
        RESPONSE_STATUS = 'COMPLETED',
        COMPLETED_AT = SYSTIMESTAMP
    WHERE INTERACTION_ID = :interaction_id
";

$updateStatement = oci_parse($conn, $updateSql);

if (!$updateStatement) {
    error_log('AI Assistant: Could not prepare response update.');

    markAiInteractionFailed($conn, $interactionId);

    aiSendJson(500, [
        'success' => false,
        'message' => 'The answer was generated but could not be saved.'
    ], $conn);
}


// ==========================================
// BIND CLOB RESPONSE
// ==========================================

$lob = oci_new_descriptor($conn, OCI_D_LOB);

if (!$lob) {
    error_log('AI Assistant: Could not create CLOB descriptor.');

    oci_free_statement($updateStatement);

    markAiInteractionFailed($conn, $interactionId);

    aiSendJson(500, [
        'success' => false,
        'message' => 'Unable to save the AI response.'
    ], $conn);
}

oci_bind_by_name(
    $updateStatement,
    ':ai_response',
    $lob,
    -1,
    OCI_B_CLOB
);

$provider = 'Groq';

oci_bind_by_name($updateStatement, ':ai_provider', $provider);
oci_bind_by_name($updateStatement, ':ai_model', $model);

oci_bind_by_name(
    $updateStatement,
    ':interaction_id',
    $interactionId
);


// ==========================================
// WRITE AND COMMIT RESPONSE
// ==========================================

$lobWritten = $lob->writeTemporary($aiAnswer, OCI_TEMP_CLOB);

$updateSuccessful = false;

if ($lobWritten) {
    $updateSuccessful = oci_execute(
        $updateStatement,
        OCI_NO_AUTO_COMMIT
    );
}

if ($updateSuccessful) {
    $updateSuccessful = oci_commit($conn);
}

if (!$updateSuccessful) {
    error_log('AI Assistant: Could not save completed AI response.');

    oci_rollback($conn);

    $lob->free();
    oci_free_statement($updateStatement);

    markAiInteractionFailed($conn, $interactionId);

    aiSendJson(500, [
        'success' => false,
        'message' => 'The answer was generated but could not be saved.'
    ], $conn);
}

$lob->free();

oci_free_statement($updateStatement);


// ==========================================
// RETURN SUCCESSFUL RESPONSE
// ==========================================

aiSendJson(200, [
    'success' => true,
    'message' => 'Your question was answered successfully.',
    'interaction_id' => $interactionId,
    'answer' => $aiAnswer,
    'provider' => $provider,
    'model' => $model
], $conn);