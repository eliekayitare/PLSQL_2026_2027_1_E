// =============================================================
// app.js - the small parts that run in the browser
//   1. the Ask box in the top bar (asks the chatbot, no reload)
//   2. the chat page
//   3. the "Filter..." boxes above some tables
// =============================================================

// Send a question to Django (/ask/answer/) and get the answer back
async function askServer(form, question) {
  const data = new FormData();
  data.append("question", question);
  const token = form.querySelector("[name=csrfmiddlewaretoken]").value;
  const reply = await fetch(form.dataset.url, {
    method: "POST", body: data, headers: { "X-CSRFToken": token },
  });
  const json = await reply.json();
  return json.answer;
}

// 1. Ask box: press Enter, the answer appears under the top bar
const askBox = document.getElementById("ask-box");
if (askBox) {
  askBox.addEventListener("submit", async (event) => {
    event.preventDefault();                       // do not reload the page
    const input = askBox.querySelector("input[name=question]");
    const panel = document.getElementById("ask-answer");
    if (!input.value.trim()) return;
    panel.hidden = false;
    panel.textContent = "Thinking...";
    panel.textContent = await askServer(askBox, input.value);
  });
}

// 2. Chat page: keep the conversation on the screen
const chatForm = document.getElementById("chat-form");
if (chatForm) {
  const log = document.getElementById("chat-log");
  const addBubble = (text, who) => {
    const bubble = document.createElement("div");
    bubble.className = "bubble " + who;
    bubble.textContent = text;                    // text only: safe
    log.appendChild(bubble);
    return bubble;
  };
  chatForm.addEventListener("submit", async (event) => {
    event.preventDefault();
    const input = chatForm.querySelector("input[name=question]");
    const question = input.value.trim();
    if (!question) return;
    addBubble(question, "you");
    input.value = "";
    const waiting = addBubble("...", "bot");
    waiting.textContent = await askServer(chatForm, question);
  });
  document.getElementById("new-chat").addEventListener("click", () => {
    log.innerHTML = "";
  });
}

// 3. Filter boxes: hide the table rows that do not contain the text
document.querySelectorAll(".table-search").forEach((box) => {
  box.addEventListener("input", () => {
    const text = box.value.toLowerCase();
    const rows = document.querySelectorAll("#" + box.dataset.table + " tbody tr");
    rows.forEach((row) => {
      row.hidden = !row.textContent.toLowerCase().includes(text);
    });
  });
});
