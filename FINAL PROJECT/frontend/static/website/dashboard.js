// Highlight the sidebar link for the current section.
const navLinks = document.querySelectorAll(".nav-link");

navLinks.forEach((link) => {
    link.addEventListener("click", () => {
        navLinks.forEach((item) => item.classList.remove("active"));
        link.classList.add("active");
    });
});

// Use the signed-in name provided by the dashboard template.
const loggedInName = document.body.dataset.loggedInName || "FindBack User";
document.getElementById("user-name").textContent = loggedInName;

const initials = loggedInName
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map(part => part[0].toUpperCase())
    .join("");

document.getElementById("avatar").textContent = initials || "FB";
