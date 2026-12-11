<?php

// ==========================================
// RWANDA AGROCONNECT - AI AGRICULTURAL ASSISTANT
// ==========================================

require_once __DIR__ . '/../includes/auth.php';

requireLogin();


// Allow all three authorized roles.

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
    http_response_code(403);
    exit('Access denied.');
}


// Generate CSRF token.

if (empty($_SESSION['csrf_token'])) {
    $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
}

$csrfToken = $_SESSION['csrf_token'];

$user = currentUser();

$userName = $user['full_name'] ?? 'User';

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>AI Agricultural Assistant | Rwanda AgroConnect</title>

    <link rel="stylesheet" href="../assets/css/style.css">

    <style>

        .assistant-container {
            max-width: 1000px;
            margin: 35px auto;
            padding: 20px;
        }

        .assistant-header {
            margin-bottom: 25px;
        }

        .assistant-header h1 {
            margin-bottom: 10px;
        }

        .assistant-description {
            color: #666;
            line-height: 1.6;
        }

        .assistant-card {
            background: #fff;
            border-radius: 12px;
            padding: 25px;
            box-shadow: 0 3px 15px rgba(0, 0, 0, 0.08);
        }

        .assistant-notice {
            background: #eef7ee;
            border-left: 4px solid #2e7d32;
            padding: 14px;
            border-radius: 6px;
            margin-bottom: 20px;
            color: #245b28;
            font-size: 14px;
        }

        .chat-messages {
            min-height: 300px;
            max-height: 500px;
            overflow-y: auto;
            padding: 15px;
            background: #f8faf8;
            border-radius: 8px;
            margin-bottom: 20px;
        }

        .welcome-message {
            text-align: center;
            padding: 65px 15px;
            color: #666;
        }

        .welcome-message h3 {
            color: #2e7d32;
            margin-bottom: 12px;
        }

        .chat-message {
            margin-bottom: 18px;
            display: flex;
            flex-direction: column;
        }

        .chat-message.user {
            align-items: flex-end;
        }

        .chat-message.assistant {
            align-items: flex-start;
        }

        .message-bubble {
            max-width: 85%;
            padding: 13px 16px;
            border-radius: 12px;
            line-height: 1.6;
            white-space: pre-wrap;
            overflow-wrap: anywhere;
        }

        .chat-message.user .message-bubble {
            background: #2e7d32;
            color: #fff;
            border-bottom-right-radius: 3px;
        }

        .chat-message.assistant .message-bubble {
            background: #fff;
            color: #333;
            border: 1px solid #e3e8e3;
            border-bottom-left-radius: 3px;
        }

        .message-label {
            font-size: 12px;
            color: #777;
            margin-bottom: 5px;
        }

        .chat-input-area {
            display: flex;
            gap: 12px;
            align-items: stretch;
        }

        .chat-input-area textarea {
            flex: 1;
            min-height: 75px;
            resize: vertical;
            padding: 13px;
            border: 1px solid #ccc;
            border-radius: 8px;
            font-family: inherit;
            font-size: 15px;
        }

        .chat-input-area textarea:focus {
            outline: none;
            border-color: #2e7d32;
        }

        .send-button {
            min-width: 110px;
            border: none;
            border-radius: 8px;
            background: #2e7d32;
            color: white;
            font-size: 15px;
            font-weight: bold;
            cursor: pointer;
            padding: 12px 18px;
        }

        .send-button:hover {
            background: #256629;
        }

        .send-button:disabled {
            background: #999;
            cursor: not-allowed;
        }

        .input-help {
            font-size: 12px;
            color: #777;
            margin-top: 8px;
        }

        .loading-message {
            color: #777;
            font-style: italic;
            padding: 10px;
        }

        .suggested-questions {
            margin-top: 25px;
        }

        .suggested-questions h3 {
            font-size: 16px;
            margin-bottom: 12px;
        }

        .suggestion-list {
            display: flex;
            flex-wrap: wrap;
            gap: 10px;
        }

        .suggestion-button {
            background: #f0f6f0;
            border: 1px solid #c9ddc9;
            color: #2e7d32;
            border-radius: 20px;
            padding: 9px 14px;
            cursor: pointer;
            font-size: 13px;
        }

        .suggestion-button:hover {
            background: #dceedd;
        }

        .assistant-footer {
            text-align: center;
            color: #777;
            font-size: 12px;
            margin-top: 20px;
        }

        @media (max-width: 600px) {

            .assistant-container {
                padding: 12px;
            }

            .assistant-card {
                padding: 15px;
            }

            .chat-input-area {
                flex-direction: column;
            }

            .send-button {
                min-height: 45px;
            }

            .message-bubble {
                max-width: 95%;
            }

        }

    </style>

</head>


<body>
<?php
$dashboardUrl = match ($_SESSION['role']) {
    'FARMER' => 'dashboard.php',
    'AGRICULTURE_OFFICER' => 'officer_dashboard.php',
    'ADMINISTRATOR' => 'admin_dashboard.php',
    default => 'login.php'
};
?>

<a href="<?= htmlspecialchars($dashboardUrl) ?>">← Back to Dashboard</a>
<div class="assistant-container">

    <div class="assistant-header">

        <h1>AI Agricultural Assistant</h1>

        <p class="assistant-description">

            Ask agricultural questions and receive practical guidance
            about farming, post-harvest handling, storage and
            agricultural markets in Rwanda.

        </p>

    </div>


    <div class="assistant-card">


        <div class="assistant-notice">

            <strong>AI-powered agricultural guidance</strong><br>

            Responses are generated by an AI model. Always consider
            local farming conditions and verify important decisions.

        </div>


        <div
            id="chatMessages"
            class="chat-messages"
            aria-live="polite"
        >

            <div class="welcome-message">

                <h3>Hello, <?php echo htmlspecialchars(
                    $userName,
                    ENT_QUOTES,
                    'UTF-8'
                ); ?>!</h3>

                <p>

                    I'm your Rwanda AgroConnect Agricultural Assistant.

                </p>

                <p>

                    Ask me anything about agricultural practices,
                    crop management, storage or market decisions.

                </p>

            </div>

        </div>


        <form id="chatForm">

            <div class="chat-input-area">

                <textarea
                    id="questionInput"
                    name="question"
                    maxlength="2000"
                    placeholder="Ask your agricultural question here..."
                    required
                ></textarea>


                <button
                    type="submit"
                    id="sendButton"
                    class="send-button"
                >

                    Send

                </button>

            </div>

            <p class="input-help">

                Maximum 2,000 characters. Press Enter to send;
                Shift + Enter for a new line.

            </p>

        </form>


        <div class="suggested-questions">

            <h3>Suggested questions</h3>

            <div class="suggestion-list">

                <button
                    type="button"
                    class="suggestion-button"
                    data-question="What are the best practices for storing beans after harvesting in Rwanda?"
                >
                    How should I store beans?
                </button>


                <button
                    type="button"
                    class="suggestion-button"
                    data-question="What factors should a farmer consider when choosing an agricultural market?"
                >
                    How do I choose a market?
                </button>


                <button
                    type="button"
                    class="suggestion-button"
                    data-question="What are practical ways to reduce post-harvest losses for maize?"
                >
                    How can I reduce maize losses?
                </button>


                <button
                    type="button"
                    class="suggestion-button"
                    data-question="What should farmers consider before selling their agricultural produce?"
                >
                    When should I sell my produce?
                </button>

            </div>

        </div>


        <div class="assistant-footer">

            Powered by Groq AI | Rwanda AgroConnect

        </div>


    </div>

</div>


<script>

const csrfToken = <?php echo json_encode($csrfToken); ?>;

const chatForm = document.getElementById('chatForm');

const questionInput = document.getElementById('questionInput');

const sendButton = document.getElementById('sendButton');

const chatMessages = document.getElementById('chatMessages');


// ==========================================
// DISPLAY CHAT MESSAGE
// ==========================================

function addMessage(sender, message) {

    const welcome = chatMessages.querySelector('.welcome-message');

    if (welcome) {
        welcome.remove();
    }

    const wrapper = document.createElement('div');

    wrapper.className = 'chat-message ' + sender;


    const label = document.createElement('div');

    label.className = 'message-label';

    label.textContent = sender === 'user'
        ? 'You'
        : 'AgroConnect AI';


    const bubble = document.createElement('div');

    bubble.className = 'message-bubble';

    // Use textContent to prevent HTML injection.

    bubble.textContent = message;


    wrapper.appendChild(label);

    wrapper.appendChild(bubble);

    chatMessages.appendChild(wrapper);

    chatMessages.scrollTop = chatMessages.scrollHeight;

    return wrapper;

}


// ==========================================
// SEND QUESTION TO API
// ==========================================

async function sendQuestion(question) {

    question = question.trim();

    if (!question) {
        return;
    }

    if (question.length > 2000) {
        alert('Your question cannot exceed 2,000 characters.');
        return;
    }

    sendButton.disabled = true;

    questionInput.disabled = true;

    sendButton.textContent = 'Thinking...';


    addMessage('user', question);


    const loadingMessage = document.createElement('div');

    loadingMessage.className = 'loading-message';

    loadingMessage.textContent = 'AgroConnect AI is preparing your answer...';

    chatMessages.appendChild(loadingMessage);

    chatMessages.scrollTop = chatMessages.scrollHeight;


    const formData = new FormData();

    formData.append('question', question);


    try {

        const response = await fetch('../api/ai_assistant.php', {

            method: 'POST',

            headers: {
                'X-CSRF-TOKEN': csrfToken
            },

            body: formData

        });


        const result = await response.json();

        loadingMessage.remove();


        if (!response.ok || !result.success) {

            throw new Error(
                result.message || 'The AI service could not answer your question.'
            );

        }


        addMessage('assistant', result.answer);


    } catch (error) {

        loadingMessage.remove();

        addMessage(
            'assistant',
            'Sorry, I could not process your question. ' + error.message
        );

    } finally {

        sendButton.disabled = false;

        questionInput.disabled = false;

        sendButton.textContent = 'Send';

        questionInput.focus();

    }

}


// ==========================================
// FORM SUBMISSION
// ==========================================

chatForm.addEventListener('submit', function(event) {

    event.preventDefault();

    const question = questionInput.value.trim();

    if (!question) {
        return;
    }

    questionInput.value = '';

    sendQuestion(question);

});


// ==========================================
// ENTER TO SEND
// ==========================================

questionInput.addEventListener('keydown', function(event) {

    if (
        event.key === 'Enter' &&
        !event.shiftKey
    ) {

        event.preventDefault();

        chatForm.requestSubmit();

    }

});


// ==========================================
// SUGGESTED QUESTIONS
// ==========================================

document.querySelectorAll('.suggestion-button').forEach(button => {

    button.addEventListener('click', function() {

        const question = this.dataset.question;

        questionInput.value = question;

        sendQuestion(question);

    });

});

</script>


</body>

</html>