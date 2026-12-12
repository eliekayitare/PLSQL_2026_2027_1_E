const form = document.getElementById("question-form");
const input = document.getElementById("question");
const chat = document.getElementById("chat");
const send = document.getElementById("send");
const status = document.getElementById("status");

function addMessage(text, role) {
    if (!text || !text.trim()) return;

    const message = document.createElement("div");
    message.className = "message " + role;
    message.textContent = text;
    chat.appendChild(message);
    chat.scrollTop = chat.scrollHeight;
}

form.addEventListener("submit", async (event) => {
    event.preventDefault();

    const question = input.value.trim();
    if (!question) return;

    addMessage(question, "user");
    input.value = "";
    send.disabled = true;
    status.textContent = "FindBack is processing your question...";

    try {
        const response = await fetch("/ask", {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({ question })
        });

        const data = await response.json();
        if (!response.ok) {
            throw new Error(data.error || "The question could not be processed.");
        }

        addMessage(data.answer || "No answer was returned.", "assistant");
        status.textContent = "Ready for your next question.";
    } catch (error) {
        addMessage(error.message || "Could not contact the website server.", "assistant");
        status.textContent = "There was a problem processing your question.";
    } finally {
        send.disabled = false;
        input.focus();
    }
});
